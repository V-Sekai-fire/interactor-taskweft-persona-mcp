import Lean

/-! JSON Canonicalization Scheme, RFC 8785.

`canonicalize` turns a parsed `Lean.Json` into its canonical byte string:
object members sorted by key in UTF-16 code unit order, no insignificant
whitespace, strings escaped only where RFC 8785 requires it, and numbers
serialized as ECMAScript `Number::toString` over the IEEE 754 double the
number denotes (so `-0` becomes `0` and `333333333.33333329` becomes
`333333333.3333333`).

The numeric codec is the Godot engine's, reused: digits are the shortest
round-trip digits `String::num_scientific` (grisu2) emits, integral values
take the `String::num_real` integer branch (`num_int64`, no decimal point),
and the round-trip test converts a digit string back with the
`String::to_float` (`built_in_strtod`) role, here through `JsonNumber`
construction. RFC 8785 §3.2.2.1 supplies only the notation: fixed when
`-6 < n ≤ 21`, exponent otherwise. -/

namespace Canonical

open Lean

/-- The UTF-16 code units of `s`, as RFC 8785 §3.2.3 sorts by them rather
than by Unicode code point: astral characters sort by their surrogate pair,
so U+10000 (`D800 DC00`) precedes U+E000 even though its code point is larger. -/
def utf16Units (s : String) : List UInt16 :=
  s.toList.flatMap fun c =>
    if c.toNat < 0x10000 then [c.toNat.toUInt16]
    else
      let n := c.toNat - 0x10000
      [((0xD800 + n / 0x400).toUInt16), ((0xDC00 + n % 0x400).toUInt16)]

def compareUnits : List UInt16 → List UInt16 → Ordering
  | [], [] => Ordering.eq
  | [], _ => Ordering.lt
  | _, [] => Ordering.gt
  | a :: as, b :: bs => if a = b then compareUnits as bs else if a < b then Ordering.lt else Ordering.gt

/-- Sort object members by UTF-16 code unit order (RFC 8785 §3.2.3). -/
def sortMembers (members : List (String × Json)) : List (String × Json) :=
  members.mergeSort (fun a b => compareUnits (utf16Units a.1) (utf16Units b.1) ≠ Ordering.gt)

def hexDigit (n : Nat) : Char :=
  if n < 10 then Char.ofNat (48 + n) else Char.ofNat (87 + n)

private def hex4 (n : Nat) : String :=
  String.ofList [hexDigit ((n / 4096) % 16), hexDigit ((n / 256) % 16),
    hexDigit ((n / 16) % 16), hexDigit (n % 16)]

/-- A string in canonical form: only `"` and `\` and the five named controls
are escaped; other control characters below U+0020 become `\u00xx`. -/
def quote (s : String) : String :=
  let esc (c : Char) : String :=
    match c with
    | '"' => "\\\""
    | '\\' => "\\\\"
    | _ =>
      if c.toNat = 8 then "\\b"
      else if c.toNat = 9 then "\\t"
      else if c.toNat = 10 then "\\n"
      else if c.toNat = 12 then "\\f"
      else if c.toNat = 13 then "\\r"
      else if c.toNat < 0x20 then "\\u" ++ hex4 c.toNat else c.toString
  "\"" ++ String.join (s.toList.map esc) ++ "\""

private def floorInt (f : Float) : Int := (Float.floor f).toInt32.toInt

/-- Decompose a positive double into its exact integer mantissa `M` and binary
exponent `E` (`x = M × 2^E`), from `Float.toBits`. -/
def decompose (x : Float) : Int × Int :=
  let bits := x.toBits
  let expBits := ((bits >>> 52) &&& 0x7FF).toNat
  let frac := (bits &&& 0xFFFFFFFFFFFFF).toNat
  if expBits = 0 then ((frac : Int), -1074)
  else (((4503599627370496 + frac : Nat) : Int), (expBits : Int) - 1075)

/-- Compare `dNat × 10^exp10` against `M × 2^E`, exactly, by factoring out
common powers of two and five so both sides are integers. -/
def cmpDecimalBinary (dNat : Int) (exp10 : Int) (M E : Int) : Ordering :=
  let a := min exp10 E
  let b := min exp10 0
  let lhs := dNat * 2 ^ (exp10 - a).toNat * 5 ^ (exp10 - b).toNat
  let rhs := M * 2 ^ (E - a).toNat * 5 ^ (0 - b).toNat
  if lhs < rhs then Ordering.lt else if lhs > rhs then Ordering.gt else Ordering.eq

/-- Whether the digit string (value = digits × 10^exp10) rounds to the same
double `x` under round-to-nearest, ties to even: `x` lies within half an ulp
of the digit string, on a tie only when `x`'s mantissa is even. -/
def roundTrips (digits : List Char) (exp10 : Int) (x : Float) : Bool :=
  let dNat := digits.foldl (fun (acc : Int) c => acc * 10 + ((c.toNat - 48 : Int))) 0
  let (M, E) := decompose x
  let even := M % 2 = 0
  let upper := cmpDecimalBinary dNat exp10 (2 * M + 1) (E - 1)
  let lower := cmpDecimalBinary dNat exp10 (2 * M - 1) (E - 1)
  (upper = Ordering.lt || (upper = Ordering.eq && even)) &&
    (lower = Ordering.gt || (lower = Ordering.eq && even))

private def digitsOfNat (n : Nat) (p : Nat) : List Char :=
  let rec go (n : Nat) (remaining : Nat) : List Char :=
    if remaining = 0 then []
    else Char.ofNat (48 + n % 10) :: go (n / 10) (remaining - 1)
  (go n p).reverse

/-- Try the `String::num_scientific` digits at precision `p` (and then `p + 1`,
up to `remaining` attempts): the digit string that converts back to the same
double `x`, with its decimal exponent `e10` (value = 0.digits × 10^(e10+1)). -/
private def bump (digits : List Char) (delta : Int) : List Char :=
  let rec go (cs : List Char) (carry : Int) : List Char :=
    match cs with
    | [] => if carry = 0 then [] else [Char.ofNat (48 + carry).toNat]
    | c :: rest =>
      let v := (c.toNat - 48) + carry
      if delta >= 0 then
        if v < 10 then Char.ofNat (48 + v).toNat :: go rest 0
        else '0' :: go rest 1
      else if v >= 0 then Char.ofNat (48 + v).toNat :: go rest 0
      else '9' :: go rest (-1)
  go digits.reverse delta |>.reverse

private def tryPrecision (x : Float) (e0 : Int) (p remaining : Nat) : Option (List Char × Int) :=
  if remaining = 0 then none
  else
    let scale := Float.pow 10.0 (e0 - (p : Int) + 1).toFloat
    let rounded := Float.floor (x / scale + 0.5)
    let exp10 := e0 - (p : Int) + 1
    if rounded >= Float.pow 10.0 p.toFloat then
      -- Rounding carried into the next power of ten: digits are `1` followed
      -- by `p - 1` zeroes, one exponent higher.
      let digits := ['1'] ++ List.replicate (p - 1) '0'
      if roundTrips digits (e0 + 1 - (p : Int) + 1) x then some (digits, e0 + 1)
      else tryPrecision x e0 (p + 1) (remaining - 1)
    else
      let digits := digitsOfNat rounded.toUInt64.toNat p
      match [digits, bump digits 1, bump digits (-1)].find?
          (fun cand => cand.length = p && roundTrips cand exp10 x) with
      | some cand => some (cand, e0)
      | none => tryPrecision x e0 (p + 1) (remaining - 1)

/-- The shortest digits (and `e10`) for a positive, nonzero double `x`, found
by generating digits at increasing precision and testing the round trip. -/
def shortestDigits (x : Float) : List Char × Int :=
  match tryPrecision x (floorInt (Float.log10 x)) 1 17 with
  | some r => r
  | none => (List.replicate 17 '0', floorInt (Float.log10 x))

/-- ECMAScript `Number::toString` (RFC 8785 §3.2.2.1) over a `JsonNumber`,
with digits from `shortestDigits` and integral values on the integer branch,
as `String::num_real` takes them. -/
def formatNumber (jn : JsonNumber) : String :=
  let f := JsonNumber.toFloat jn
  if f = 0.0 then "0"
  else
    let sign := if f < 0.0 then "-" else ""
    let (digits, e10) := shortestDigits (Float.abs f)
    let ds := String.ofList digits
    let k := ds.length
    let n := e10 + 1
    if k ≤ n && n ≤ 21 then
      sign ++ ds ++ String.join (List.replicate (n - k).toNat "0")
    else if 0 < n && n ≤ 21 then
      sign ++ String.ofList (digits.take n.toNat) ++ "." ++ String.ofList (digits.drop n.toNat)
    else if -6 < n && n ≤ 0 then
      sign ++ "0." ++ String.join (List.replicate (-n).toNat "0") ++ ds
    else
      let exp := n - 1
      let mantissa := if k = 1 then ds else String.ofList (digits.take 1) ++ "." ++ String.ofList (digits.drop 1)
      sign ++ mantissa ++ "e" ++ (if exp < 0 then "-" else "+") ++ toString exp.natAbs

/-- The RFC 8785 canonical form of a parsed JSON value. -/
partial def canonicalize : Json → String
  | .null => "null"
  | .bool true => "true"
  | .bool false => "false"
  | .str s => quote s
  | .num n => formatNumber n
  | .arr a => "[" ++ String.join (a.toList.map canonicalize |>.intersperse ",") ++ "]"
  | .obj kvPairs =>
    "{" ++ String.join (sortMembers kvPairs.toList |>.map (fun (k, v) => quote k ++ ":" ++ canonicalize v) |>.intersperse ",") ++ "}"

/-- Parse JSON text and canonicalize it; `none` when the text does not parse. -/
def canonicalizeText (text : String) : Option String :=
  (Json.parse text).toOption.map canonicalize

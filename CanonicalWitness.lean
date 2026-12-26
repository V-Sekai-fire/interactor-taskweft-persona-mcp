import Lean
import PersonaMcp.Canonical

/-! The RFC 8785 gate: positive vectors from RFC 8785 Appendix B and negative
controls that must refuse. Exit 0 and print `OK:` when every check holds. -/

open Lean

def checks : List (String × Option String) :=
  [ -- RFC 8785 Appendix B, example 1: numbers re-serialized as doubles,
    -- keys sorted, control characters escaped.
    ("{\"numbers\":[333333333.33333329,1,2,3,4,5,6,7,8,9,10,11,12,13],\"string\":\"€$\\u000f\\u000a\",\"literals\":[null,true,false]}",
     some "{\"literals\":[null,true,false],\"numbers\":[333333333.3333333,1,2,3,4,5,6,7,8,9,10,11,12,13],\"string\":\"€$\\u000f\\n\"}")
  , -- Appendix B, example 2: key order is by UTF-16 code unit, not numeric.
    ("{\"1\":1,\"2\":2,\"10\":10,\"100\":100}", some "{\"1\":1,\"10\":10,\"100\":100,\"2\":2}")
  , -- Number notation: exponent only outside `-6 < n ≤ 21`, `-0` becomes `0`.
    ("{\"a\":1e30,\"b\":1e-7,\"c\":0.000001,\"d\":-0,\"e\":123.456}",
     some "{\"a\":1e+30,\"b\":1e-7,\"c\":0.000001,\"d\":0,\"e\":123.456}")
  , -- String escaping: quote, backslash, newline and a raw control character.
    ("{\"s\":\"a\\\"b\\\\c\\nd\\u0001\"}", some "{\"s\":\"a\\\"b\\\\c\\nd\\u0001\"}")
  , -- Nested arrays and objects canonicalize recursively.
    ("{\"z\":[{\"b\":2,\"a\":1}],\"a\":null}", some "{\"a\":null,\"z\":[{\"a\":1,\"b\":2}]}")
  , -- Negative controls: malformed JSON refuses.
    ("{", none)
  , ("[1,2", none)
  ]

/-- Astral keys sort by surrogate pair: U+10000 precedes U+FFFF. Lean's Json
parser reads a surrogate pair as two chars, so this checks `sortMembers`
directly on the two code points. -/
def astralOrder : Bool :=
  let sorted := Canonical.sortMembers
    [("\uffff", Json.num 2), (String.ofList [Char.ofNat 0x10000, Char.ofNat 0xdc00], Json.num 1),
     ("a", Json.num 3)]
  sorted.map Prod.fst == ["a", String.ofList [Char.ofNat 0x10000, Char.ofNat 0xdc00], "\uffff"]

def main : IO UInt32 := do
  let failures := checks.filterMap fun (input, expected) =>
    if Canonical.canonicalizeText input == expected then none else some input
  if !astralOrder then
    IO.eprintln "FAIL: astral key order"
    pure 1
  else
    match failures with
    | [] => IO.println s!"OK: canonical witness ({checks.length + 1} checks)"; pure 0
    | fs => do
      fs.forM (fun input => IO.eprintln s!"FAIL: {input}")
      pure 1

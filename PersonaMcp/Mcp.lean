import Lean
import PersonaMcp.Canonical
import Persona.Jsonld
import Persona.Compose

/-! The MCP server: JSON-RPC over stdio, one request a line in, one response a
line out. Tools plan through `Persona.Jsonld.planOf` (composing several
domains through `Persona.Compose.merge`) and canonicalize every JSON value
they answer with through `Canonical` (RFC 8785). -/

namespace Mcp

open Lean

def field (j : Json) (k : String) : Json := j.getObjValD k

def strOf (j : Json) (k : String) : String :=
  (j.getObjVal? k).toOption.bind (fun v => v.getStr?.toOption) |>.getD ""

def strListOf (j : Json) (k : String) : List String :=
  ((j.getObjVal? k).toOption.bind (fun v => v.getArr?.toOption) |>.getD #[]).toList.filterMap
    (fun v => v.getStr?.toOption)

def domainsOf (args : Json) : List String :=
  match (args.getObjVal? "domains").toOption with
  | some (Json.str s) => [s]
  | some (Json.arr a) => a.toList.filterMap (fun v => v.getStr?.toOption)
  | _ => []

/-- Canonicalize JSON text when it parses (so the planner sees one form of
each document); pass unparseable text through so the planner refuses it by
name. -/
def canonicalOrRaw (text : String) : String :=
  Canonical.canonicalizeText text |>.getD text

def planJson (domains : List String) (problem : String) : Json :=
  match domains with
  | [one] =>
    match Json.parse (Persona.Jsonld.planOf (canonicalOrRaw one) (canonicalOrRaw problem)) with
    | .ok plan => plan
    | .error _ => Json.mkObj [("refused", Json.str "bad_plan")]
  | _ =>
    match Persona.Compose.merge (domains.map canonicalOrRaw) with
    | .error e => Json.mkObj [("error", Json.str e)]
    | .ok merged =>
      match Json.parse (Persona.Jsonld.planOf merged (canonicalOrRaw problem)) with
      | .ok plan => plan
      | .error _ => Json.mkObj [("refused", Json.str "bad_plan")]

def isPersonaRoot (p : System.FilePath) : IO Bool := do
  let a ← (p / "lakefile.lean").pathExists
  let b ← (p / "domains").pathExists
  pure (a && b)

partial def searchUpwards (dir : System.FilePath) : IO (Option System.FilePath) := do
  if ← isPersonaRoot dir then pure (some dir)
  else
    match dir.parent with
    | none => pure none
    | some parent => if parent = dir then pure none else searchUpwards parent


def findRoot : IO (Option System.FilePath) := do
  match ← IO.getEnv "PERSONA_ROOT" with
  | some p =>
    if ← isPersonaRoot (System.FilePath.mk p) then pure (some (System.FilePath.mk p)) else pure none
  | none => searchUpwards (← IO.currentDir)

def readDoc (root : System.FilePath) (rel : String) : IO (Option String) := do
  if ← (root / rel).pathExists then
    pure (some (← IO.FS.readFile (root / rel)))
  else pure none

def planFiles (domain problem : String) : IO Json := do
  match ← findRoot with
  | none => pure (Json.mkObj [("error", Json.str "persona_root_not_found"),
    ("detail", Json.str "set PERSONA_ROOT to a checkout of V-Sekai-fire/interactor-taskweft-persona")])
  | some root =>
    let d ← readDoc root domain
    let p ← readDoc root problem
    match d, p with
    | some d, some p => pure (planJson [d] p)
    | none, _ => pure (Json.mkObj [("error", Json.str "file_not_found"), ("path", Json.str domain)])
    | _, none => pure (Json.mkObj [("error", Json.str "file_not_found"), ("path", Json.str problem)])

def nextStep (args : Json) : IO Json := do
  let plan := planJson (domainsOf args) (strOf args "problem")
  let done := strListOf args "done"
  let steps := ((plan.getObjVal? "steps").toOption.bind (fun v => v.getArr?.toOption) |>.getD #[]).toList
  match steps.find? (fun s => !done.contains (strOf s "action")) with
  | some step =>
    pure (Json.mkObj [("next", Json.str (strOf step "action")), ("done", Json.bool false), ("plan", plan)])
  | none => pure (Json.mkObj [("next", Json.null), ("done", Json.bool true), ("plan", plan)])

def listDocuments : IO Json := do
  match ← findRoot with
  | none => pure (Json.mkObj [("error", Json.str "persona_root_not_found")])
  | some root => do
    let names := fun (kind : String) => do
      let entries ← (root / kind).readDir
      pure (entries.map (·.path) |>.filter (fun p => p.extension == some "jsonld") |>.filterMap (fun p => p.fileName) |>.qsort (· ≤ ·))
    pure (Json.mkObj [("domains", Json.arr ((← names "domains").map Json.str)),
      ("problems", Json.arr ((← names "problems").map Json.str))])


def callTool (name : String) (args : Json) : IO Json := do
  match name with
  | "plan_jsonld" => pure (planJson (domainsOf args) (strOf args "problem"))
  | "plan_file" => planFiles (strOf args "domain") (strOf args "problem")
  | "sample_plan" => planFiles "domains/campus-sample.jsonld" "problems/campus-sample.jsonld"
  | "atelier_character" => planFiles "domains/atelier-character.jsonld" "problems/atelier-character.jsonld"
  | "next_step" => nextStep args
  | "canonicalize" =>
    match Canonical.canonicalizeText (strOf args "text") with
    | some c => pure (Json.mkObj [("canonical", Json.str c)])
    | none => pure (Json.mkObj [("refused", Json.str "bad_json")])
  | "list_documents" => listDocuments
  | _ => pure (Json.mkObj [("error", Json.str s!"unknown tool {name}")])

def toolsJson : Json :=
  let schema := fun (props : List (String × Json)) (required : List String) =>
    Json.mkObj [("type", Json.str "object"), ("properties", Json.mkObj props),
      ("required", Json.arr (required.map Json.str).toArray)]
  let tool := fun (name desc : String) (props : List (String × Json)) (required : List String) =>
    Json.mkObj [("name", Json.str name), ("description", Json.str desc),
      ("inputSchema", schema props required)]
  let string := Json.mkObj [("type", Json.str "string")]
  let domains := Json.mkObj [("type", Json.str "array"), ("items", Json.mkObj [("type", Json.str "string")])]
  Json.arr ([
    tool "plan_jsonld" "Plan a problem (JSON-LD text) against one domain, or a list of domains composed in order. Returns the plan document, or a refusal by name (bad_domain, bad_problem, no_goal, undeclared_goal, unreachable)." [("domains", domains), ("problem", string)] ["domains", "problem"]
  , tool "plan_file" "Plan a problem file against a domain file in the persona checkout (paths relative to the checkout, or absolute). Returns the plan document, or a refusal by name." [("domain", string), ("problem", string)] ["domain", "problem"]
  , tool "sample_plan" "Plan the bundled campus sample (domains/campus-sample.jsonld, problems/campus-sample.jsonld) and return its plan document." [] []
  , tool "next_step" "Plan as plan_jsonld, then return the first step whose action is not in `done` (action names already settled). Returns {next, done, plan}." [("domains", domains), ("problem", string), ("done", Json.mkObj [("type", Json.str "array"), ("items", Json.mkObj [("type", Json.str "string")])])] ["domains", "problem"]
  , tool "atelier_character" "Plan the atelier character domain (domains/atelier-character.jsonld) for the petite starter construction: a finished exported character at the sheer exposure tier, uncensored. Returns the plan document, or a refusal by name." [] []
  , tool "canonicalize" "Canonicalize JSON text per RFC 8785 and return the canonical string. Numbers go through the Godot float codec (grisu2 shortest digits, num_real integer branch); keys sort by UTF-16 code unit." [("text", string)] ["text"]
  , tool "list_documents" "List the domain and problem JSON-LD files shipped in the persona checkout." [] []
  ].toArray)

def resultOf (mid : Json) (result : Json) : String :=
  Json.compress (Json.mkObj [("jsonrpc", Json.str "2.0"), ("id", mid), ("result", result)])

def errorOf (mid : Json) (code : Int) (message : String) : String :=
  Json.compress (Json.mkObj [("jsonrpc", Json.str "2.0"), ("id", mid),
    ("error", Json.mkObj [("code", Json.num (JsonNumber.fromInt code)), ("message", Json.str message)])])

def handle (msg : Json) : IO (Option String) := do
  let mid := (msg.getObjVal? "id").toOption.getD Json.null
  let method := strOf msg "method"
  match method with
  | "initialize" =>
    let params := (msg.getObjVal? "params").toOption.getD Json.null
    let protocolVersion := ((params.getObjVal? "protocolVersion").toOption.bind (fun v => v.getStr?.toOption)).getD "2024-11-05"
    pure (some (resultOf mid (Json.mkObj [
      ("protocolVersion", Json.str protocolVersion),
      ("capabilities", Json.mkObj [("tools", Json.mkObj ([] : List (String × Json)))]),
      ("serverInfo", Json.mkObj [("name", Json.str "interactor-taskweft-persona-mcp"),
        ("version", Json.str "0.1.0")])])))
  | "ping" => pure (some (resultOf mid (Json.mkObj ([] : List (String × Json)))))
  | "tools/list" => pure (some (resultOf mid (Json.mkObj [("tools", toolsJson)])))
  | "tools/call" =>
    let params := (msg.getObjVal? "params").toOption.getD Json.null
    let args := (params.getObjVal? "arguments").toOption.getD Json.null
    let result ← callTool (strOf params "name") args
    let text := Canonical.canonicalize result
    pure (some (resultOf mid (Json.mkObj [
      ("content", Json.arr #[Json.mkObj [("type", Json.str "text"), ("text", Json.str text)]]),
      ("structuredContent", result)])))
  | "notifications/initialized" | "notifications/cancelled" => pure none
  | _ => pure (some (errorOf mid (-32601) s!"method not found: {method}"))

partial def loop (stdin stdout : IO.FS.Stream) : IO Unit := do
  let line ← stdin.getLine
  if line.isEmpty then return
  let body := line.trimAscii.toString
  if !body.isEmpty then
    match Json.parse body with
    | .ok msg =>
      match ← handle msg with
      | some resp => stdout.putStrLn resp; stdout.flush
      | none => pure ()
    | .error _ =>
      stdout.putStrLn (errorOf Json.null (-32700) "parse error"); stdout.flush
  loop stdin stdout

def run : IO UInt32 := do
  loop (← IO.getStdin) (← IO.getStdout)
  pure 0

end Mcp

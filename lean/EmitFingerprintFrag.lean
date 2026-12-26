import PortraitGuesser.FingerprintFrag
import Lean

open LeanSlang

def main (args : List String) : IO Unit := do
  let outDir ← match args with
    | outDir :: _ => pure outDir
    | [] => pure "build"
  IO.FS.createDirAll outDir
  IO.FS.writeFile (outDir ++ "/fingerprint-frag.slang") (LeanSlang.emit PortraitGuesser.fingerprintFrag)
  IO.println s!"emitted {outDir}/fingerprint-frag.slang"

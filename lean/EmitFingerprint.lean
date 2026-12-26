import PortraitGuesser.Fingerprint
import Lean

open LeanSlang

/-- Emit `fingerprint.slang` into the directory named by the first argument
    (default `build`). -/
def main (args : List String) : IO UInt32 := do
  let dir := args.getD 0 "build"
  IO.FS.createDirAll dir
  IO.FS.writeFile (dir ++ "/fingerprint.slang") (emit PortraitGuesser.Fingerprint.shader)
  IO.println s!"emitted {dir}/fingerprint.slang"
  pure 0

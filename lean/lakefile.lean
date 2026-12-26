import Lake
open Lake DSL

package «portrait-guesser» where
  leanOptions := #[⟨`autoImplicit, false⟩]

require LeanSlang from "../../contract-lean-slang"

lean_lib «PortraitGuesser» where
  srcDir := "."

@[default_target] lean_exe «emit_fingerprint» where
  root := `EmitFingerprint

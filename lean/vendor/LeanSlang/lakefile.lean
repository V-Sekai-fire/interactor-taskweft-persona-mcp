import Lake
open Lake DSL

package LeanSlang where
  leanOptions := #[⟨`autoImplicit, false⟩]

@[default_target] lean_lib LeanSlang where

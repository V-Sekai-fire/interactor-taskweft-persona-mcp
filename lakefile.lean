import Lake
open Lake DSL

package «persona-mcp» where
  leanOptions := #[⟨`autoImplicit, false⟩]

-- The planner is a library, not a reference: the MCP plans through
-- `Persona.Jsonld.planOf` in this package, pinned at the persona's HEAD.
require persona from git "https://github.com/V-Sekai-fire/interactor-taskweft-persona" @ "c2e8975fc644e51c0f2763496bf75ed8408c144a"

lean_lib «PersonaMcp» where
  srcDir := "."

-- The MCP server: JSON-RPC over stdio.
@[default_target]
lean_exe «persona-mcp» where
  root := `PersonaMcp

-- The RFC 8785 gate: positive and negative controls, exit 0 and print `OK:`
-- when every check holds.
@[default_target]
lean_exe «canonical_witness» where
  root := `CanonicalWitness

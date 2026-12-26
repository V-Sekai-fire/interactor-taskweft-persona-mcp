# interactor-taskweft-persona-mcp

An MCP server, in Lean over stdio, for `V-Sekai-fire/interactor-taskweft-persona`: a domain and a problem go in, the plan document comes out, or a refusal by name.

## What it is for

The planner is a library here, not a reference: the server calls `Persona.Jsonld.planOf` directly, composing several domains through `Persona.Compose.merge`. Every JSON value it answers with is canonicalized per RFC 8785 (keys sorted by UTF-16 code unit, numbers through the Godot float codec — grisu2 shortest digits, `num_real` integer branch, `to_float` round-trip — and ES notation). A refusal (`bad_domain`, `bad_problem`, `no_goal`, `undeclared_goal`, `unreachable`) is an answer, returned as printed.

## Tools

- `plan_jsonld` — plan a problem (JSON-LD text) against one domain, or a list of domains composed in order.
- `plan_file` — plan a problem file against a domain file in the persona checkout.
- `sample_plan` — plan the bundled campus sample.
- `atelier_character` — plan the atelier character domain for the petite starter construction, uncensored.
- `next_step` — plan as `plan_jsonld`, then return the first step whose action is not in `done`.
- `canonicalize` — canonicalize JSON text per RFC 8785.
- `list_documents` — list the domain and problem JSON-LD files shipped in the persona checkout.

## Build and run

The toolchain comes from the flake's devShell: lean and lake are the
4.34.1 release binaries (the `lean-toolchain` pin), with git and python3.

```
nix develop --command lake build
nix develop --command lake exe canonical_witness   # RFC 8785 gate: Appendix B vectors, positive and negative controls
nix develop --command sh -c 'PERSONA_ROOT=<checkout of V-Sekai-fire/interactor-taskweft-persona> lake exe persona-mcp'
```

`PERSONA_ROOT` locates the checkout for the file tools (`plan_file`, `sample_plan`, `list_documents`); when unset, the checkout next to this repo is used, then any ancestor directory containing `lakefile.lean` and `domains/`. `plan_jsonld`, `next_step` and `canonicalize` need no checkout.

Register it with a client as a stdio server running `lake exe persona-mcp` (or the built binary in `.lake/build/bin/`).

## Licence

MIT. See [LICENSE](LICENSE).

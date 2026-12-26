#!/bin/sh
# MCP smoke: the sample plan must reach with the committed gold steps, and
# canonicalize must sort keys. PERSONA_ROOT points at the persona checkout.
set -eu
: "${PERSONA_ROOT:?set PERSONA_ROOT to a checkout of V-Sekai-fire/interactor-taskweft-persona}"
out=$(mktemp)
trap 'rm -f "$out"' EXIT
cat > "$out.requests" <<'EOF'
{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"sample_plan","arguments":{}}}
{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"canonicalize","arguments":{"text":"{\"b\":1,\"a\":2}"}}}
EOF
trap 'rm -f "$out" "$out.requests"' EXIT
./.lake/build/bin/persona-mcp < "$out.requests" > "$out"
python3 scripts/smoke.py < "$out"

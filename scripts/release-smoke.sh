#!/bin/sh
# Release smoke: run the built binary with the MCP requests and assert with
# scripts/smoke.py. For the Windows binary, run under GE-Proton on Linux:
#   PROTON=/path/to/proton sh scripts/release-smoke.sh ./persona-mcp-windows.exe
set -eu
bin=$1
requests=$(mktemp)
trap 'rm -f "$requests"' EXIT
cat > "$requests" <<'EOF'
{"jsonrpc":"2.0","id":1,"method":"tools/call","params":{"name":"sample_plan","arguments":{}}}
{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"canonicalize","arguments":{"text":"{\"b\":1,\"a\":2}"}}}
EOF
if [ -n "${PROTON:-}" ]; then
  : "${STEAM_COMPAT_DATA_PATH:?set STEAM_COMPAT_DATA_PATH for the proton prefix}"
  "$PROTON" run "./$bin" < "$requests" | python3 scripts/smoke.py
else
  "./$bin" < "$requests" | python3 scripts/smoke.py
fi

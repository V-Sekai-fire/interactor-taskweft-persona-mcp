#!/bin/sh
# Build the Windows 64 binary, natively, from the Lean Windows release.
set -e
export LANG=C.UTF-8 LC_ALL=C.UTF-8 PYTHONUTF8=1
. ./scripts/setup-lean.sh windows
./scripts/place-packages.sh
lake.exe build persona-mcp

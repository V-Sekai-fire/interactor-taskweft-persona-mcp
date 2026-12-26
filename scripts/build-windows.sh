#!/bin/sh
# Build the Windows 64 binary, natively, from the Lean Windows release.
set -e
. ./scripts/setup-lean.sh windows
./scripts/place-packages.sh
lake.exe build persona-mcp

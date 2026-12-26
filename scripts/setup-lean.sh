#!/bin/sh
# Source this to put the pinned Lean 4.34.1 release binaries on PATH.
# Usage: . ./scripts/setup-lean.sh windows|linux
set -e
case "$1" in
  windows) _system=windows ;;
  linux) _system=linux ;;
  *) echo "usage: . ./scripts/setup-lean.sh windows|linux" >&2; return 1 2>/dev/null || exit 1 ;;
esac
LEAN_DIST=$PWD/.lean-dist
if [ ! -x "$LEAN_DIST/bin/lake" ] && [ ! -x "$LEAN_DIST/bin/lake.exe" ]; then
  rm -rf "$LEAN_DIST"; mkdir -p "$LEAN_DIST"
  curl -sSfL -o /tmp/lean.tar.zst "https://github.com/leanprover/lean4/releases/download/v4.34.1/lean-4.34.1-$_system.tar.zst"
  if tar --zstd -xf /tmp/lean.tar.zst -C "$LEAN_DIST" 2>/dev/null; then :; else zstd -d -c /tmp/lean.tar.zst | tar -xf - -C "$LEAN_DIST"; fi
  rm -f /tmp/lean.tar.zst
  if [ -d "$LEAN_DIST/lean-4.34.1-$_system" ]; then
    cp -r "$LEAN_DIST/lean-4.34.1-$_system/." "$LEAN_DIST/"
    rm -rf "$LEAN_DIST/lean-4.34.1-$_system"
  fi
  chmod -R u+w "$LEAN_DIST"
fi
export PATH="$LEAN_DIST/bin:$PATH"
if [ "$_system" = windows ] && [ -d "$LEAN_DIST/mingw/bin" ]; then
  export PATH="$LEAN_DIST/mingw/bin:$PATH"
fi

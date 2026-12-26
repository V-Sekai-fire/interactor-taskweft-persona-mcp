{
  description = "interactor-taskweft-persona-mcp: the Lean stdio MCP shell";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    # The Lean releases in lean-toolchain, as plain tarballs: lean and lake
    # are the release binaries, not nixpkgs builds.
    lean-toolchain = {
      url = "https://github.com/leanprover/lean4/releases/download/v4.34.1/lean-4.34.1-linux.tar.zst";
      flake = false;
    };
    lean-toolchain-windows = {
      url = "https://github.com/leanprover/lean4/releases/download/v4.34.1/lean-4.34.1-windows.tar.zst";
      flake = false;
    };
    # The git packages of lake-manifest.json, at their revisions.
    persona = {
      url = "github:V-Sekai-fire/interactor-taskweft-persona/c2e8975fc644e51c0f2763496bf75ed8408c144a";
      flake = false;
    };
    plausible = {
      url = "github:leanprover-community/plausible/118aa17ee84656b8bd727fef7c458ee8c833385c";
      flake = false;
    };
    plausible-witness-dag = {
      url = "github:V-Sekai-fire/plausible-witness-dag/f18818941e8914b110f85ec330889a4785c01bf1";
      flake = false;
    };
  };

  outputs = { self, nixpkgs, ... }@inputs:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};

      lean-bin = { stdenv, autoPatchelfHook, zlib, srcUrl, ... }:
        stdenv.mkDerivation {
          pname = "lean-bin";
          version = "4.34.1";
          src = srcUrl;
          nativeBuildInputs = [ autoPatchelfHook ];
          buildInputs = [ stdenv.cc.cc.lib zlib ];
          dontConfigure = true;
          dontBuild = true;
          dontStrip = true;
          installPhase = ''
            mkdir -p $out
            cp -r . $out/
          '';
        };

      # Place the pinned git packages as path packages and build the server.
      placePackages = ''
mkdir -p .lake/packages
cp -r ${inputs.persona} .lake/packages/persona
cp -r ${inputs.plausible} .lake/packages/plausible
cp -r ${inputs.plausible-witness-dag} .lake/packages/plausible-witness-dag
chmod -R u+w .lake
python3 - <<'PY'
import json
m = json.load(open("lake-manifest.json"))
for p in m["packages"]:
    if p["type"] == "git":
        for k in ("url", "rev", "inputRev", "subDir"):
            p.pop(k, None)
        p["type"] = "path"
        p["dir"] = ".lake/packages/" + p["name"].strip("\u00ab\u00bb")
json.dump(m, open("lake-manifest.json", "w"), indent=1)
PY
'';

      persona-mcp = { lib, stdenv, python3, git, lean-bin }:
        stdenv.mkDerivation {
          pname = "persona-mcp";
          version = self.shortRev or "dirty";
          src = lib.cleanSourceWith {
            src = self;
            filter = path: _:
              !(builtins.elem (baseNameOf path) [ "flake.nix" "flake.lock" ".github" ]);
          };
          nativeBuildInputs = [ python3 git lean-bin pkgs.sccache ];
          buildPhase = ''
            set -x
            export HOME=$TMPDIR LANG=C.UTF-8
            export SCCACHE_CACHE_SIZE=10G
            mkdir -p sccache-wrap
            for _tool in cc c++; do
              _real=$(command -v "$_tool" || command -v "x86_64-w64-mingw32-$_tool" || true)
              printf '#!/bin/sh\nexec sccache %s "$@"\n' "$_real" > "sccache-wrap/$_tool"
              chmod +x "sccache-wrap/$_tool"
            done
            export PATH=$PWD/sccache-wrap:$PATH
            export LEAN_CC=cc
            export CC=cc
            export CXX=c++
            ${placePackages}
            lake build persona-mcp
          '';
          installPhase = ''
            mkdir -p $out/bin
            cp .lake/build/bin/persona-mcp $out/bin/
          '';
          dontStrip = true;
        };

      persona-mcp-windows = { lib, stdenv, python3, git, zstd, leanSrc }:
        stdenv.mkDerivation {
          pname = "persona-mcp";
          version = self.shortRev or "dirty";
          src = lib.cleanSourceWith {
            src = self;
            filter = path: _:
              !(builtins.elem (baseNameOf path) [ "flake.nix" "flake.lock" ".github" ]);
          };
          nativeBuildInputs = [ python3 git zstd pkgs.sccache ];
          buildPhase = ''
            set -x
            echo BUILD_PHASE_START
            export HOME=$TMPDIR LANG=C.UTF-8
            export SCCACHE_CACHE_SIZE=10G
            mkdir -p sccache-wrap
            for _tool in cc c++; do
              _real=$(command -v "$_tool" || command -v "x86_64-w64-mingw32-$_tool" || true)
              printf '#!/bin/sh\nexec sccache %s "$@"\n' "$_real" > "sccache-wrap/$_tool"
              chmod +x "sccache-wrap/$_tool"
            done
            export PATH=$PWD/sccache-wrap:$PATH
            export LEAN_CC=cc
            export CC=cc
            export CXX=c++
            mkdir -p lean-dist
            if [ -d "${leanSrc}" ]; then cp -r "${leanSrc}" lean-dist; else tar -I ${zstd}/bin/zstd -xf "${leanSrc}" -C lean-dist; fi
            chmod -R u+w lean-dist
            lean_bin_dir=$(find lean-dist -type d -name bin | head -n1)
            export PATH=$PWD/$lean_bin_dir:$PATH
            ${placePackages}
            lake.exe build persona-mcp
          '';
          installPhase = ''
            mkdir -p $out/bin
            cp .lake/build/bin/persona-mcp* $out/bin/
            cp $lean_bin_dir/*.dll $out/bin/ || true
          '';
          dontStrip = true;
        };
    in
    {
      devShells.${system}.default = pkgs.mkShell {
        buildInputs = [ (lean-bin (pkgs // { srcUrl = inputs.lean-toolchain; })) pkgs.git pkgs.python3 pkgs.sccache ];
        shellHook = ''
          export SCCACHE_CACHE_SIZE=''${SCCACHE_CACHE_SIZE:-10G}
          # leanc takes LEAN_CC as a single path, so sccache goes through a
          # `cc`/`c++` wrapper shim ahead of the real compiler on PATH.
          _sccache_wrap=$HOME/.cache/sccache-wrap
          mkdir -p "$_sccache_wrap"
          for _tool in cc c++; do
            _real=$(command -v "$_tool")
            printf '#!/bin/sh\nexec sccache %s "$@"\n' "$_real" > "$_sccache_wrap/$_tool"
            chmod +x "$_sccache_wrap/$_tool"
          done
          export PATH="$_sccache_wrap:$PATH"
          export LEAN_CC=cc
          export CC=cc
          export CXX=c++
        '';
      };
      packages.${system} = {
        persona-mcp-linux = pkgs.callPackage persona-mcp {
          lean-bin = lean-bin (pkgs // { srcUrl = inputs.lean-toolchain; });
        };
        persona-mcp-windows = pkgs.pkgsCross.mingwW64.callPackage persona-mcp-windows {
          leanSrc = inputs.lean-toolchain-windows;
        };
        default = pkgs.callPackage persona-mcp {
          lean-bin = lean-bin (pkgs // { srcUrl = inputs.lean-toolchain; });
        };
      };
    };
}

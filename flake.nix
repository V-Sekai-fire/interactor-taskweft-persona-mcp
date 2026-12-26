{
  description = "interactor-taskweft-persona-mcp: the Lean stdio MCP shell";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    # The Lean release in lean-toolchain, as a plain tarball: the shell's lean
    # and lake are the release binaries, not a nixpkgs build.
    lean-toolchain = {
      url = "https://github.com/leanprover/lean4/releases/download/v4.34.1/lean-4.34.1-linux.tar.zst";
      flake = false;
    };
  };

  outputs = { self, nixpkgs, ... }@inputs:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};

      lean-bin = { stdenv, autoPatchelfHook, zlib }:
        stdenv.mkDerivation {
          pname = "lean-bin";
          version = "4.34.1";
          src = inputs.lean-toolchain;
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
    in
    {
      devShells.${system}.default = pkgs.mkShell {
        buildInputs = [ (lean-bin pkgs) pkgs.git pkgs.python3 ];
      };
    };
}

{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";
  };
  outputs =
    inputs@{ flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } (
      { self, inputs, ... }:
      {
        systems = inputs.nixpkgs.lib.systems.flakeExposed;
        flake.templates.default = {
          path = ./.;
          description = "Template for creating latex projects";
          welcomeText = ''
            # Getting started
            - Run `nix develop` to start interactive editing
            - Run `nix build` to build project
          '';
        };
        perSystem =
          {
            lib,
            self',
            pkgs,
            ...
          }:
          {
            formatter = pkgs.nixfmt-tree;
            packages.default =
              pkgs.callPackage
                (
                  {
                    lib,
                    stdenvNoCC,
                    texlive-configured,
                    src,
                    options,
                    ...
                  }:
                  stdenvNoCC.mkDerivation {
                    name = "latex-project";
                    inherit src;

                    nativeBuildInputs = [ texlive-configured ];

                    phases = [ "buildPhase" ];
                    buildPhase = "latexmk -outdir=$out ${lib.concatStringsSep " " options} ${src}";
                  }
                )
                {
                  texlive-configured = pkgs.texlive.combine {
                    inherit (pkgs.texlive)
                      scheme-small
                      latexmk
                      luatex
                      biber
                      amsmath
                      graphics
                      koma-script
                      babel-german
                      hyperref
                      ;
                  };
                  src = "${self}/main.tex";
                  options = [
                    "-lualatex"
                    "-pdf"
                  ];
                };
            devShells.default = pkgs.mkShell {
              name = "latex-project-shell";
              inputsFrom = [ self'.packages.default ];
              packages = [
                (pkgs.writeShellScriptBin "acroread" ''
                  #!${pkgs.runtimeShell}
                  exec ${lib.getExe pkgs.evince} $@
                '')
              ];
              shellHook =
                let
                  continuousBuild =
                    (self'.packages.default.override (prev: {
                      options = prev.options ++ [
                        "-pvc"
                        "-silent"
                        "-outdir=$TMPDIR"
                        "-auxdir=$TMPDIR"
                      ];
                      src = lib.removePrefix "${self}/" prev.src;
                    })).buildPhase;
                in
                ''
                  set +m
                  TMPDIR=$(mktemp -d)
                  ${continuousBuild} >/dev/null 2>&1 &
                  CBPID=$!
                  cleanup() {
                    kill $CBPID
                    rm -rf $TMPDIR
                  }
                  trap cleanup EXIT
                '';
            };
          };
      }
    );
}

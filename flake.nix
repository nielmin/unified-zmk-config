{
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";
    zmk-nix = {
      url = "github:lilyinstarlight/zmk-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    inputs@{
      flake-parts,
      zmk-nix,
      ...
    }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [ "x86_64-linux" ];
      perSystem =
        {
          pkgs,
          system,
          ...
        }:
        let
          zmkPkgs = zmk-nix.legacyPackages.${system};
          zephyrDepsHash = "sha256-ssMsKOhGkOBHv68yiYi1B2nPc7A4Gl0XOhDHxhJ5S8M=";
          westRoot = "config";

          mkNamedFirmware =
            {
              name,
              board,
              shield,
              enableZmkStudio ? false,
              extraCmakeFlags ? [ ],
            }:
            let
              rawBuild =
                (zmkPkgs.buildKeyboard {
                  name = "zmk-${shield}";
                  src = ./.;
                  inherit
                    board
                    shield
                    enableZmkStudio
                    zephyrDepsHash
                    westRoot
                    extraCmakeFlags
                    ;
                }).overrideAttrs
                  (old: {
                    nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [
                      pkgs.protobuf
                      pkgs.python3Packages.protobuf
                    ];
                  });
            in
            pkgs.runCommand name { } ''
              mkdir -p $out
              cp ${rawBuild}/zmk.uf2 $out/${name}.uf2
            '';

          forager-left-xiao = mkNamedFirmware {
            name = "forager-left-xiao";
            board = "xiao_ble//zmk";
            shield = "forager_left rgbled_adapter";
          };
          forager-right-xiao = mkNamedFirmware {
            name = "forager-right-xiao";
            board = "xiao_ble//zmk";
            shield = "forager_right rgbled_adapter";
          };
          settings-reset-xiao = mkNamedFirmware {
            name = "settings-reset-xiao";
            board = "xiao_ble//zmk";
            shield = "settings_reset";
          };
          settings-reset-nano = mkNamedFirmware {
            name = "settings-reset-nano";
            board = "nice_nano//zmk";
            shield = "settings_reset";
          };
        in
        {
          packages = {
            inherit
              forager-left-xiao
              forager-right-xiao
              settings-reset-xiao
              settings-reset-nano
              ;

            all-forager-uf2 = pkgs.symlinkJoin {
              name = "forager-firmware-uf2s";
              paths = [
                forager-left-xiao
                forager-right-xiao
                settings-reset-xiao
                settings-reset-nano
              ];
            };
          };

          devShells.default = pkgs.mkShell {
            packages = with pkgs; [
              keymap-drawer
              protobuf
              (python3.withPackages (python-pkgs: [
                python-pkgs.keymap-drawer
              ]))
            ];
          };

          formatter = pkgs.nixfmt-rs;
        };
    };
}

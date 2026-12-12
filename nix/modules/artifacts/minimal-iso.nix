{
  inputs,
  prebuiltPackages,
  ...
} @args:
let
  inherit (args.config) flake;
  inherit (args.config.by) keys;
  inherit (inputs.nixpkgs) lib;

  mkIso = system: flake.lib.mkNixOS {
    inherit system;
    specialArgs = {
      pkgs = prebuiltPackages.${system};
    };
    modules = with flake.modules; [
      "${inputs.nixpkgs}/nixos/modules/installer/cd-dvd/installation-cd-minimal.nix"
      (with flake.tags; flake.lib.use [
        flake-default
        nixos-base
        nixos-host
      ])
      nixos.authorized-keys
      {
        by.presets.authorized-keys = {
          groups = [
            {
              users = [ "root" "nixos" ];
              keys = keys.ssh.groups.privileged.paths;
            }
          ];
        };
      }
    ];
  };
in
{
  flake.nixosConfigurations.nixos-minimal-x86_64  = mkIso "x86_64-linux";
  flake.nixosConfigurations.nixos-minimal-aarch64 = mkIso "aarch64-linux";
}

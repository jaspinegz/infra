{
  inputs,
  ...
} @args:
let
  inherit (args.config) flake;
in

{
  flake.modules.nixos.plymouth = flake.lib.v2.nixos.mkAspect {
    tags = with flake.tags; [ nixos-workstation ];
    module = 
      ({
        lib,
        pkgs,
        config,
        ...
      }:

      {
        boot.plymouth = {
          enable = true;
          theme = "mac-style";
          themePackages = [ inputs.mac-style-plymouth.packages.${pkgs.system}.default ];
        };
      });
  };
}

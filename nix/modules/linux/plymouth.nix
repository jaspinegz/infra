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
        boot = {
          plymouth = {
            enable = true;
            theme = "mac-style";
            themePackages = [
              inputs.mac-style-plymouth.packages.${pkgs.system}.default
            ];
            extraConfig = ''
              [Daemon]
              DeviceTimeout=8
            '';
          };
          # silent boot
          consoleLogLevel = 3;
          kernelParams = [
            "quiet"
            "rd.udev.log_level=3"
            "udev.log_level=3"
            "rd.systemd.show_status=0"
            "splash"
          ];
        };
      });
  };
}

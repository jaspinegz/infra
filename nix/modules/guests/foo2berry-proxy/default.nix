{
  inputs,
  lib,
  ...
} @args:
let
  inherit (args.config) flake;
  hostName = "foo2berry-vm-proxy";
in
{
  flake.modules.darwin.${hostName} = flake.lib.darwin.mkMicroVM rec {
    enable = true;
    inherit hostName;
    system = "aarch64-linux";
    extraModules = [ ];
    microvmConfig = {
      networking = {
        macAddress = "02:00:00:00:00:12";
      };
      tailscale = {
        enable = true;
        autologin = true;
      };
    };
    tags = with flake.tags; [ ];
  }

  ({
    config,
    pkgs,
    ...
  }:

  {
    microvm.vcpu = 1;
    microvm.mem = 1024 * 4;
  });
}

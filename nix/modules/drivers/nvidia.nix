{
  inputs,
  config,
  ...
}:

let
  inherit (config) flake;
in
{
  flake.modules.nixos.drivers-nvidia = flake.lib.nixos.mkAspect []
    ({
      lib,
      config,
      ...
    }:

    {
      hardware.graphics.enable = true;
      services.xserver.videoDrivers = [ "nvidia" ];
      hardware.nvidia = {
        modesetting.enable = true;
        powerManagement.enable = false;
        # This isn't the open-source driver. It's the open kernel modules, which
        # Nvidia recommends using on newer cards.
        open = lib.mkDefault true;
        nvidiaSettings = true;
        package = config.boot.kernelPackages.nvidiaPackages.latest;
      };
    });
}

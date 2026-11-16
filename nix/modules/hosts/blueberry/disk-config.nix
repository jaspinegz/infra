{
  inputs,
  ...
} @args:
let
  inherit (args.config) flake;
in
{
  flake.modules.nixos.blueberry-disk = flake.lib.nixos.mkAspect [ ]
    ({
      lib,
      ...
    }:

    let
      mkLabel = label: "/dev/disk/by-label/${label}";
    in
    {
      swapDevices = [
        {
          device = mkLabel "NIXOS_SWAP";
        }
      ];
      fileSystems = {
        "/boot" = {
          fsType = "vfat";
          device = mkLabel "BBY_BOOT";
        };
        "/" = {
          fsType = "ext4";
          device = mkLabel "NIXOS_ROOT";
        };
        "/mnt/shared" = {
          fsType = "ext4";
          device = mkLabel "BBY_SHARED";
        };
        "/home" = {
          depends = [ "/mnt/shared" ];
          fsType = "none";
          device = "/mnt/shared/nixos/home";
          options = [ "bind" ];
        };
        "/media" = {
          depends = [ "/mnt/shared" ];
          fsType = "none";
          device = "/mnt/shared/nixos/media";
          options = [ "bind" ];
        };
      };
    });
  }

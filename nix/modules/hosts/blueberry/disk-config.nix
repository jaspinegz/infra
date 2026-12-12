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
      # e2label, fatlabel, ntfslabel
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
          fsType = "ntfs";
          device = mkLabel "BBY_SHARED";
          options = [ "nofail" ];
        };
        "/media" = {
          depends = [ "/mnt/shared" ];
          fsType = "none";
          device = "/mnt/shared/nixos/media";
          options = [ "bind" "nofail" ];
        };
      };
    });
  }

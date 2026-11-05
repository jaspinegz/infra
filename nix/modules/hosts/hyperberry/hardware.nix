{
  inputs,
  ...
} @args:

let
  inherit (args.config) flake;
  hostName = "hyperberry";

  host-constants = {
    inherit hostName;
    hardware = {
      # Define ethernet interface.
      interfaces.ethernet = "eno1";
    
      pcie.nvidia_gpu = "0000:01:00.0";
      pcie.nvidia_audio = "0000:01:00.1";
    };
  };
in
{
  flake.modules.nixos.hyperberry-hardware = flake.lib.v2.nixos.mkAspect
    rec {
      exports = {
        inherit host-constants;
      };
      module = 
        {
          config,
          lib,
          pkgs,
          ...
        }:
        
        {
          boot.initrd.availableKernelModules = [ "nvme" "xhci_pci" "ahci" "usbhid" "usb_storage" "sd_mod" ];
          boot.initrd.kernelModules = [ ];
          boot.kernelModules = [ "kvm-amd" ];
          boot.extraModulePackages = [ ];
        
          fileSystems."/" =
            { device = "/dev/disk/by-label/NIXROOT";
              fsType = "ext4";
            };
        
          fileSystems."/boot" =
            { device = "/dev/disk/by-label/NIXBOOT";
              fsType = "vfat";
              options = [ "fmask=0022" "dmask=0022" ];
            };
        
          swapDevices =
            [ { device = "/dev/disk/by-label/NIXSWAP"; }
            ];
        
          # Enables DHCP on each ethernet and wireless interface. In case of scripted networking
          # (the default) this is the recommended approach. When using systemd-networkd it's
          # still possible to use this option, but it's recommended to use it in conjunction
          # with explicit per-interface declarations with `networking.interfaces.<interface>.useDHCP`.
          networking.useDHCP = lib.mkDefault true;
          # networking.interfaces.eno1.useDHCP = lib.mkDefault true;
          # networking.interfaces.eth0.useDHCP = lib.mkDefault true;
          # networking.interfaces.wlp8s0.useDHCP = lib.mkDefault true;
        
          nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
          hardware.cpu.amd.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
        
          # Enable OpenGL
          hardware.graphics = {
            enable = true;
          };
        
          # Load nvidia driver for Xorg and Wayland
          #services.xserver.videoDrivers = ["nvidia"];
        
          # Deprecated
          by = { inherit host-constants; };

          hardware.nvidia = {
            modesetting.enable = true;
            powerManagement.enable = false;
            powerManagement.finegrained = false;
            open = true;
            nvidiaSettings = true;
            package = null;
          };
        };
      };

  flake.modules.home-manager.hyperberry-hardware = flake.lib.home-manager.mkAspect []
    ({
      lib,
      config,
      ...
    }:

    {
      by.host-constants.hostName = hostName;
    });
}

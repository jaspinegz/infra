{
  inputs,
  ...
} @args:
let
  inherit (args.config) flake;
  hostName = "blueberry";

  host-constants = {
    inherit hostName;
    hardware = {
      interfaces.ethernet = "enp13s0";
    };
  };
in

{
  flake.modules.nixos.blueberry-hardware = flake.lib.nixos.mkAspect []
    ({
      lib,
      config,
      pkgs,
      ...
    }:

    let
      # Switch for bootstrapping
      secureBoot = true;
    in
    {
      boot.loader.systemd-boot.enable = lib.mkForce (! secureBoot);
      boot.loader.efi.canTouchEfiVariables = true;
      # blueberry is configured as follows:
      # two distinct 2 TB SSDs are installed, where both have their own ESP
      # partition, and a primary OS partition.
      # (1) NixOS, which has secure boot enabled via a signed UKI image.
      #   - this is managed by Limine (bootloader) specifically for NixOS to manage its generations.
      #   - custom keys are generated and installed into the bootloader via `sbctl`.
      # (2) Windows IoT LTSC edition, with the default ESP partition untouched.
      #   - secure boot works per `sbctl`'s option to install the microsoft platform keys.
      boot.loader.limine = {
        enable = secureBoot;
        maxGenerations = 5;
        secureBoot.enable = true;
        # this special entry tells limine to chainboot Windows 11.
        # Note, systemd doesn't support this feature. IIRC grub can do it, but
        # limine has special secure boot support for NixOS.
        extraEntries = ''
          /Windows 11
            protocol: efi
            path: boot():/EFI/Microsoft/Boot/bootmgfw.efi
        '';
        extraConfig = ''
          timeout: no
        '';
      };

      environment.systemPackages = with pkgs; [ sbctl ];

      boot.initrd.availableKernelModules = [ "nvme" "xhci_pci" "ahci" "uas" "usbhid" "sd_mod" ];
      boot.initrd.kernelModules = [ "nvidia" "nvidia_modeset" "nvidia_drm" "nvidia_uvm" ];
      boot.blacklistedKernelModules = [ "amdgpu" ];
      boot.kernelModules = [ "kvm-amd" ];
      boot.extraModulePackages = [ ];
      boot.kernelParams = [
        "nvidia-drm.fbdev=1"
      ];

      hardware.enableRedistributableFirmware = true;

      # Expose some constants for the main configuration.
      by = {
        inherit host-constants;
      };

      networking.useDHCP = lib.mkDefault true;

      nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
      hardware.cpu.amd.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
    });

  flake.modules.home-manager.blueberry-hardware = flake.lib.home-manager.mkAspect []
    ({
      lib,
      config,
      ...
    }:

    {
      config.by = {
        inherit host-constants;
      };
    });
}

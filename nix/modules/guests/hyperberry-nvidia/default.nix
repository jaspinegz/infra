{
  inputs,
  lib,
  globals,
  prebuiltPackages,
  prebuiltPackageBranches,
  ...
} @args:

let
  inherit (args.config) flake;
  inherit (args.config.by) keys;

  hostName = "vm-nvidia";
  dataDir = "/data/nvidia";
  internal_port = 8901;

  guestModules = [
    ## 3rd party modules
    inputs.agenix.nixosModules.default
    ## Extra SSH keys
    {
      by.presets.authorized-keys = {
        groups = [
          {
            keys = keys.ssh.friends.natter.paths;
            users = [ "root" ];
          }
        ];
      };
    }
    # Main module
    ({
      config,
      pkgs,
      ...
     }:

     let
       secrets = config.by.git-secrets;
       nvidia = config.boot.kernelPackages.nvidiaPackages.latest;
     in
     {
       microvm.vcpu = 4;
       microvm.mem = 1024 * 36 + 1;
       microvm.shares = [
         {
           source = "/etc/ssl/certs";
           mountPoint = "/etc/ssl/certs";
           tag = "host-certs";
           proto = "virtiofs";
           socket = "openwebui-certs.sock";
         }
         {
           source = dataDir;
           mountPoint = "/var/lib/nvidia";
           tag = "openwebui-data";
           proto = "virtiofs";
           socket = "openwebui-data.sock";
         }
       ];

       microvm.devices =
         let
           inherit (flake.modules.nixos.hyperberry-hardware.exports) host-constants;
         in
         [
           {
             bus = "pci";
             path = host-constants.hardware.pcie.nvidia_gpu;
           }
           {
             bus = "pci";
             path = host-constants.hardware.pcie.nvidia_audio;
           }
         ];

       boot = {
         kernelPackages = lib.mkForce pkgs.linuxPackages_latest;    

         kernelModules = [
           "nvidia"
           "nvidia_modeset"
           "nvidia_drm"
           "nvidia_uvm"
         ];

         kernelParams = [
           "nvidia-drm.modeset=1"
           "nvidia-drm.fbdev=1"
         ];
       };

       programs.nix-ld.enable = true;

       hardware.graphics.enable = true;
       services.xserver.videoDrivers = [ "nvidia" ];

       hardware.nvidia = {
         #forceFullCompositionPipeline = true;
         modesetting.enable = true;
         powerManagement.enable = true;
         open = true;
         nvidiaSettings = false;
         nvidiaPersistenced = true;
         package = nvidia;
       };

       nix.nixPath = ["nixpkgs=${inputs.nixpkgs}"];
       nix.channel.enable = false;

       systemd.services.nvidia-gpu-config = {
         description = "Configure NVIDIA GPU";
         wantedBy = [ "multi-user.target" ];
         path = [ nvidia.bin ];
         script = "nvidia-smi";
         serviceConfig.Type = "oneshot";
       };

       systemd.services.nvidia.serviceConfig = {
         DynamicUser = lib.mkForce false;
         User = "nvidia";
       };

       users.users.nvidia = {
         isSystemUser = true;
         group = "nvidia";
         extraGroups = [ "data" ];
       };
       users.groups.nvidia = {};

       environment.systemPackages = [ nvidia ];

       networking.firewall.allowedTCPPorts = [
         22
         80
         443
       ];
     })
   ];

   microvmConfig = {
     networking = {
       macAddress = "02:00:00:00:00:17";
       ipAddress = "10.0.0.27";
     };
     tailscale = {
       enable = true;
       autologin.enable = true;
     };
     writableNixStore = true;
   };

   microvmArgs = rec {
    enable = true;
    system = "x86_64-linux";
    pkgs = prebuiltPackageBranches.nixpkgs-nvidia.${system};
    tags = with flake.tags; [ ];
    extraModules = guestModules;
    inherit hostName microvmConfig;
   };
in
{
  ## This module has two definitions to allow rebuilding internal to the VM.
  # Host module
  flake.nixosConfigurations.${hostName} = flake.lib.mkNixOS rec {
    system = "x86_64-linux";
    specialArgs = {
      pkgs = prebuiltPackageBranches.nixpkgs-nvidia.${system};
    };
    modules = with flake.modules; guestModules ++ [
      # We need to apply MicroVM defaults for this explicit NixOS configuration.
      nixos.microvm-guest-defaults
      # We also need to set the MicroVM config for the guest module.
      {
        by.microvm = microvmArgs;
      }
    ];
  };

  # Guest module
  flake.modules.nixos.${hostName} = flake.lib.v2.nixos.mkMicroVM microvmArgs;
}

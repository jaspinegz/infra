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

  hostName = "vm-agent";
  dataDir = "/data/agent";

  guestModules = [
    (with flake.tags; flake.lib.use [
      nixos-workstation
    ])
    ## 3rd party modules
    inputs.agenix.nixosModules.default
    ## Extra SSH keys
    ({ pkgs, ... }: {
      by.presets.authorized-keys = {
        groups = [
          {
            keys = [
              (pkgs.writeText "id_ed25519_sk" "sk-ssh-ed25519@openssh.com AAAAGnNrLXNzaC1lZDI1NTE5QG9wZW5zc2guY29tAAAAIFQ4k/GIeNojESIY6vh++qBvAd0GU2ePkHI2op0PKk4wAAAABHNzaDo=")
              (pkgs.writeText "id_ed25519" "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICE7uxNd7/trL0IZoDfOSAsAk0IAQnDd5yNDewg2U0xk")
            ];
            users = [ "root" ];
          }
        ];
      };
    })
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
       microvm.vcpu = 10;
       microvm.mem = 1024 * 1 + 1;
       microvm.shares = [
         {
           proto = "virtiofs";
           tag = "srv-git";
           source = "${dataDir}/git";
           mountPoint = "/srv/git";
           cache = "never";
         }
         {
           proto = "virtiofs";
           tag = "srv-releases";
           source = "${dataDir}/releases";
           mountPoint = "/srv/releases";
           cache = "never";
         }
       ];

       programs.firejail.enable = true;

       environment.systemPackages = with pkgs; [
         by.bin'
         claude-code
         opencode
         dolt
         beads
       ];
     })
   ];

   microvmConfig = {
     networking = {
       macAddress = "02:00:00:00:00:18";
       ipAddress = "10.0.0.28";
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
    pkgs = prebuiltPackageBranches.nixpkgs-unstable.${system};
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
      pkgs = prebuiltPackageBranches.nixpkgs-unstable.${system};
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

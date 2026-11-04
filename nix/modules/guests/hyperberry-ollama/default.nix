{
  inputs,
  lib,
  globals,
  ...
} @args:

let
  inherit (args.config) flake;

  hostName = "vm-ollama";
  dataDir = "/data/ollama";
  internal_port = 8901;
in
{
  flake.modules.nixos.${hostName} = flake.lib.nixos.mkMicroVM
    rec {
      enable = true;
      inherit hostName;
      system = "x86_64-linux";
      extraModules = [
        ### aspects
        ### 3rd party modules
        inputs.agenix.nixosModules.default
      ];
      microvmConfig = {
        networking = {
          macAddress = "02:00:00:00:00:17";
          ipAddress = "10.0.0.27";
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

    let
      secrets = config.by.git-secrets;
      nvidia = config.boot.kernelPackages.nvidiaPackages.stable;
    in
    {
      microvm.vcpu = 4;
      microvm.mem = 1024 * 8 + 1;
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
          mountPoint = "/var/lib/ollama";
          tag = "openwebui-data";
          proto = "virtiofs";
          socket = "openwebui-data.sock";
        }
      ];

      microvm.devices =
        let
          inherit (config.by.host-constants) hardware;
        in
        [
          {
            bus = "pci";
            path = hardware.pcie.nvidia_gpu;
          }
          {
            bus = "pci";
            path = hardware.pcie.nvidia_audio;
          }
        ];

      boot = {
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

      hardware.graphics.enable = true;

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

      services.ollama = {
        enable = true;
        host = "0.0.0.0";
        port = internal_port;
      };

      systemd.services.nvidia-gpu-config = {
        description = "Configure NVIDIA GPU";
        wantedBy = [ "multi-user.target" ];
        path = [ nvidia.bin ];
        script = "nvidia-smi";
        serviceConfig.Type = "oneshot";
      };

      systemd.services.ollama.serviceConfig = {
        DynamicUser = lib.mkForce false;
        User = "ollama";
      };

      users.users.ollama = {
        isSystemUser = true;
        group = "ollama";
        extraGroups = [ "data" ];
      };
      users.groups.ollama = {};

      networking.firewall.allowedTCPPorts = [
        22
        80
        443
      ];
    });
}

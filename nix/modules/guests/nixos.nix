{
  inputs,
  lib,
  prebuiltPackages,
  ...
} @args:
let
  inherit (args.config) flake;
  inherit (args.config.by) keys;

  guestOptions = {
    enable = lib.mkEnableOption "Enable this MicroVM";
    hostName = lib.mkOption {
      type = lib.types.str;
    };
    system = lib.mkOption {
      type = lib.types.enum [
        "aarch64-linux"
        "aarch64-darwin"
        "x86_64-linux"
        "x86_64-darwin"
      ];
    };
    extraModules = lib.mkOption {
      #TODO
      type = lib.types.listOf lib.types.unspecified;
    };
    pkgs = lib.mkOption {
      type = lib.types.unspecified;
    };
    specialArgs = lib.mkOption {
      type = lib.types.attrs;
      default = { };
    };
    microvmConfig = {
      networking = {
        macAddress = lib.mkOption {
          type = lib.types.str;
        };
        ipAddress = lib.mkOption {
          type = lib.types.str;
        };
        ipSubnet = lib.mkOption {
          type = lib.types.str;
          default = "24";
        };
        gateway = lib.mkOption {
          type = lib.types.str;
          default = "10.0.0.1";
        };
      };
      tailscale = {
        enable = lib.mkEnableOption "Enable Tailscale for this MicroVM";
        autologin = {
          enable = lib.mkEnableOption "Login to Tailscale using a declarative secret.";
          keyPath = lib.mkOption {
            type = lib.types.path;
          };
        };
      };
      writableNixStore = lib.mkOption {
        type = lib.types.bool;
        default = false;
      };
    };
    tags = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
    };
    module = lib.mkOption {
      type = lib.types.deferredModule;
      default = null;
    };
  };
  guestDefaults = args: {
    microvmConfig.tailscale.autologin.keyPath = lib.mkDefault 
      "${inputs.agenix-secrets}/agenix/tailscale/guests/${args.hostName}.age";
    pkgs = lib.mkDefault prebuiltPackages.${args.system};
    module = lib.mkDefault (_args: { });
  };
in
{
  flake.lib.nixos.mkMicroVM = 
    {
      hostName,
      system,
      extraModules,
      pkgs ? null,
      specialArgs ? { }, 
      microvmConfig ? { },
      tags ? [ ],
      enable ? false,
    }: config':

    flake.lib.v2.nixos.mkMicroVM {
      inherit
        enable
        hostName
        system 
        extraModules
        specialArgs
        microvmConfig
        tags
      ;
      module = config';
    } // lib.optionalAttrs (pkgs != null) {
      inherit pkgs; 
    };

  flake.lib.v2.nixos.mkMicroVM = opts:
    let
      evaluated = lib.evalModules {
        modules = [
          {
            options = guestOptions;
          }
          (args: guestDefaults args.config)
          # User arguments
          opts
        ];
      };

      inherit (evaluated.config)
        enable
        hostName
        system
        extraModules
        specialArgs
        microvmConfig
        tags
        module
      ;

      defaultModules = with flake.modules; [
        nixos.microvm-guest-defaults
      ];

      flat = lib.lists.flatten (defaultModules ++ extraModules);
      flat' = lib.lists.flatten (builtins.map (m: flake.lib.mkModuleTree m [ ]) flat);
      aspects = builtins.filter (
        a: builtins.isAttrs a && 
        a ? "_type" &&
        (a._type == "v1__aspect" || a._type == "v2__aspect")) flat';

      nixosAspects = builtins.filter (a: a.class == "nixos") aspects;
      nixosModules = [ module ] ++ (lib.lists.subtractLists aspects flat');

      modules = lib.lists.unique
        (nixosModules ++ (builtins.map (aspect: aspect.module) (nixosAspects)));

      pkgs' = evaluated.config.pkgs;
    in
    {
      # Host-level tmpfiles configuration
      config.systemd.tmpfiles.rules = [
        "d /var/lib/microvms/${hostName}                0750 microvm kvm"
        "d /var/lib/microvms/${hostName}/journal        0750 root root"
        "d /var/lib/microvms/${hostName}/tailscale      0750 root root"
        "d /var/lib/microvms/${hostName}/ssh-host-keys  0755 root root"
        "d /var/lib/microvms/${hostName}/root-home      0755 root root"
      ];

      # Host-level SSH configuration
      config.programs.ssh.extraConfig = ''
        Host ${hostName}
          HostName ${microvmConfig.networking.ipAddress}
          User root
      '';

      config.microvm.vms.${hostName} = lib.mkIf (enable) {
        pkgs = pkgs';
        specialArgs = specialArgs // { inherit inputs; pkgs = pkgs'; };
        extraModules = modules;
        config = _: { by.microvm = evaluated.config; };
        # prevent restarting MicroVMs on every rebuild...just very prone to mistakes and annoyances
        restartIfChanged = lib.mkForce false;
      };
    };

  flake.modules.nixos.microvm-guest-defaults = flake.lib.v2.nixos.mkAspect {
    extraModules = with flake.modules; [
      (with flake.tags; flake.lib.use [
        flake-default
        nixos-base
      ])
      # 3rd party modules
      inputs.agenix.nixosModules.default
      inputs.microvm.nixosModules.microvm
      # Module definitions
      nixos.authorized-keys
      {
        by.presets.authorized-keys = {
          groups = [
            {
              keys = keys.ssh.hosts.hyperberry.paths ++ keys.ssh.groups.privileged.paths;
              users = [ "root" ];
            }
          ];
        };
      }
    ];
    module =
      # Main module
      ({
        config,
        lib,
        ...
      }:

      {
        options.by.microvm = guestOptions;

        config =
          let
            args = config.by.microvm;
            inherit (args) hostName system microvmConfig;
            pkgs' = args.pkgs;
          in
          {
            by.microvm = guestDefaults args;

            boot.loader.systemd-boot.enable = lib.mkForce false;

            microvm.hypervisor = lib.mkDefault "cloud-hypervisor";
            system.stateVersion = lib.mkDefault "26.05";

            nix.nixPath = [
              "nixpkgs=${pkgs'.path}"
            ];

            nix.optimise.automatic = lib.mkForce false;

            microvm.interfaces = lib.mkDefault [
              {
                type = "tap";
                id = lib.strings.substring 0 15 args.hostName;
                mac = microvmConfig.networking.macAddress;
              }
            ];

            microvm.systemSymlink = true;

            networking.useNetworkd = lib.mkDefault true;
            systemd.network.enable = lib.mkDefault true;

            networking.firewall = {
              enable = lib.mkDefault true;
              allowPing = lib.mkDefault true;
            };

            systemd.network.networks."20-lan" = {
              matchConfig.Type = "ether";
              networkConfig = {
                Address = "${microvmConfig.networking.ipAddress}/${microvmConfig.networking.ipSubnet}";
                Gateway = "${microvmConfig.networking.gateway}";
              };
            };

            microvm.shares = [
              {
                source = "/nix/store";
                mountPoint = "/nix/.ro-store";
                tag = "ro-store";
                proto = "virtiofs";
                #cache = lib.mkForce "never";
              }
              {
                source = "/var/lib/microvms/${hostName}/journal";
                mountPoint = "/var/log/journal";
                tag = "journal";
                proto = "virtiofs";
              }
              {
                source = "/var/lib/microvms/${hostName}/tailscale";
                mountPoint = "/var/lib/tailscale";
                tag = "tailscale";
                proto = "virtiofs";
              }
              {
                source = "/var/lib/microvms/${hostName}/ssh-host-keys";
                mountPoint = "/var/lib/ssh-host-keys";
                tag = "ssh-host-keys";
                proto = "virtiofs";
              }
              {
                source = "/var/lib/microvms/${hostName}/root-home";
                mountPoint = "/root";
                tag = "root-home";
                proto = "virtiofs";
              }
            ] ++ lib.optionals (microvmConfig.writableNixStore) [
              {
                source = "/var/lib/microvms/${hostName}/rw-store";
                mountPoint = "/nix/.rw-store";
                tag = "rw-store";
                proto = "virtiofs";
                cache = lib.mkForce "never";
              }
            ];

            microvm.writableStoreOverlay =
              lib.mkIf (microvmConfig.writableNixStore) "/nix/.rw-store";

            services.openssh = {
              enable = lib.mkDefault true;
              settings = {
                PasswordAuthentication = lib.mkDefault false;
                PermitRootLogin = lib.mkDefault "prohibit-password";
              };
              hostKeys = [
                {
                  path = "/var/lib/ssh-host-keys/ssh_host_ed25519_key";
                  type = "ed25519";
                }
                {
                  path = "/var/lib/ssh-host-keys/ssh_host_rsa_key";
                  type = "rsa";
                  bits = 4096;
                }
              ];
            };

            # This allows the Agenix module to decrypt secrets during early boot.
            fileSystems = {
              "/var/lib/ssh-host-keys" = {
                neededForBoot = true;
              };
            };

            age.secrets.tailscale-auth-key = lib.mkIf (microvmConfig.tailscale.enable && microvmConfig.tailscale.autologin.enable) {
              file = microvmConfig.tailscale.autologin.keyPath;
              mode = "0440"; 
            };

            services.tailscale = lib.mkIf (microvmConfig.tailscale.enable) {
              enable = true;
              authKeyFile = lib.mkIf (microvmConfig.tailscale.autologin.enable) config.age.secrets.tailscale-auth-key.path;
            };
          };
      });
  };
}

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
in
{
  flake.lib.darwin.mkMicroVM =
    {
      hostName,
      system, # must be aarch64-linux
      extraModules,
      microvmConfig ? { },
      tags ? [ ],
      enable ? false,
    } @args: config':

    let
      flat = lib.lists.flatten extraModules;
      aspects = builtins.filter (a: builtins.isAttrs a && a ? "_type" && a._type == "v1__aspect") flat;

      baseAspects = with flake.modules; lib.lists.flatten [
        (with flake.tags; flake.lib.use [
          flake-default
          nixos-base
        ])
        nixos.dns
      ];
      baseModules = [
        inputs.microvm.nixosModules.microvm
        # User config
        config'
      ];

      nixosAspects = builtins.filter (a: a.class == "nixos") (baseAspects ++ aspects);
      nixosModules = baseModules ++ (lib.lists.subtractLists aspects flat);

      # 10.0.3.1 - 10.0.3.254
      ipSubnet = "10.0.3.1";
      subnetMask = "255.255.255.0";

      microvmDefaults = {
        networking = {
          ipAddress = null;
          forwardPorts = [ ];
        };
        shares = [
        ];
      };
    in

    flake.lib.darwin.mkAspect tags
    ({
      config,
      pkgs,
      ...
    }:
    let
      pkgs' = if ("pkgs" ? args) then args.pkgs else prebuiltPackages.${system};
      specialArgs' = if ("specialArgs" ? args) then args.specialArgs else { };
      specialArgs = specialArgs' // { inherit inputs; };

      vm = lib.recursiveUpdate microvmDefaults microvmConfig;

      microvm-home = "/var/lib/microvms/${hostName}";
      microvm-host-key = "${microvm-home}/ssh-host-keys/ssh_host_ed25519_key";
      vfkit-sock = "/tmp/${hostName}-vfkit.sock";

      primaryModule = ({ config, ... }: {
        microvm = {
          hypervisor = lib.mkForce "vfkit";
          vmHostPackages = prebuiltPackageBranches.nixpkgs-darwin.aarch64-darwin;
          vfkit = {
            rosetta = {
              # requires manual install: $ softwareupdate --install-rosetta
              enable = true;
              install = false;
            };
            extraArgs = [
              "--device"
              "virtio-net,unixSocketPath=${vfkit-sock},mac=${vm.networking.macAddress}"
            ];
          };
          volumes = [ ];
          shares = [
            {
              source = "/nix/store";
              mountPoint = "/nix/.ro-store";
              tag = "ro-store";
              proto = "virtiofs";
              readOnly = true;
            }
            {
              source = "${microvm-home}/ssh-host-keys";
              mountPoint = "/var/lib/ssh-host-keys";
              tag = "ssh-host-keys";
              proto = "virtiofs";
            }
            {
              source = "${microvm-home}/journal";
              mountPoint = "/var/log/journal";
              tag = "journal";
              proto = "virtiofs";
            }
            {
              source = "/var/lib/microvms/${hostName}/root-home";
              mountPoint = "/root";
              tag = "root-home";
              proto = "virtiofs";
            }
            # For directories where user/group needs to be particular, we need
            # to bindfs mount due to Virtualization.framework Shared Directory
            # limitations.
            {
              source = "/var/lib/microvms/${hostName}/tailscale";
              mountPoint = "/shares/tailscale";
              tag = "tailscale";
              proto = "virtiofs";
            }
            # This is needed to prevent continuous registration of the same ACME account.
            {
              source = "/var/lib/microvms/${hostName}/acme";
              mountPoint = "/shares/acme";
              tag = "acme";
              proto = "virtiofs";
            }
          ];
          storeOnDisk = lib.mkForce false;
        };

        by.programs.bindfs = {
          enable = true;
          mounts =
            let
              policy = {
                chown = "ignore";
                chgrp = "ignore";
                chmod = "ignore";
                xattr = "none";
              };
            in
            {
              tailscale = {
                source = "/shares/tailscale";
                target = "/var/lib/tailscale";
                service.after = [ "shares-tailscale.mount" ];
                ownership = {
                  force-user  = "root";
                  force-group = "root";
                  perms       = "0700";
                };
                inherit policy;
              };
              acme = {
                source = "/shares/acme";
                target = "/var/lib/acme";
                service.after = [ "shares-acme.mount" ];
                ownership = {
                  force-user  = "acme";
                  force-group = "nginx";
                  perms       = "0750";
                };
                inherit policy;
              };
            };
          };

        networking = {
          inherit hostName;
          firewall = {
            enable = lib.mkDefault true;
            allowPing = lib.mkDefault true;
            allowedTCPPorts = [ 22 ];
            checkReversePath = "loose";
          };
          nftables.enable = true;
        };

        nix.nixPath = [
          "nixpkgs=${pkgs'.path}"
        ];

        nix.optimise.automatic = lib.mkForce false;

        services.openssh = {
          enable = lib.mkDefault true;
          settings = {
            PasswordAuthentication = lib.mkDefault false;
            PermitRootLogin = lib.mkDefault "prohibit-password";
          };
          # Due to permission issues we have to do this manually
          generateHostKeys = false;
          hostKeys = [
            {
              path = "/var/lib/ssh-host-keys/ssh_host_ed25519_key";
              type = "ed25519";
            }
          ];
        };

        system.activationScripts.postActivation.text = ''
          chown root:root /
          chmod 755 /
        '';

        # This allows the Agenix module to decrypt secrets during early boot.
        fileSystems."/nix/.ro-store".neededForBoot = true;
        fileSystems."/nix/store".neededForBoot = true;
        fileSystems."/var/lib/ssh-host-keys".neededForBoot = true;

        age.secrets.tailscale-auth-key = lib.mkIf (vm.tailscale.enable && vm.tailscale.autologin.enable) {
          file = "${inputs.agenix-secrets}/agenix/tailscale/guests/${hostName}.age";
          mode = "0440";
        };

        services.tailscale = lib.mkIf (vm.tailscale.enable) {
          enable = true;
          authKeyFile = lib.mkIf (vm.tailscale.autologin.enable) config.age.secrets.tailscale-auth-key.path;
        };

        system.stateVersion = lib.mkDefault "24.11";
      });

      modules =
        [ primaryModule ]
        ++ nixosModules
        ++ (builtins.map (aspect: aspect.module) (nixosAspects));

      microvm = inputs.nixpkgs.lib.nixosSystem {
        system = "aarch64-linux";
        pkgs = pkgs';
        inherit specialArgs modules;
      };
      microvm-runner = microvm.config.microvm.declaredRunner;
      service-script = pkgs.writeShellScript "${hostName}-runner" ''
        rm -rf ${vfkit-sock}

        ln -sfn ${microvm-runner} ${microvm-home}/current
        ${pkgs.vmnet-helper}/bin/vmnet-helper \
          --socket ${vfkit-sock} \
          --network microvm &
        HELPER_PID=$!
        trap 'kill $HELPER_PID' EXIT

        until [ -S ${vfkit-sock} ]; do sleep 1; done

        ${lib.getExe pkgs.unixtools.script} -q /tmp/${hostName}.log ${lib.getExe microvm-runner} &

        wait -n
      '';
      forward-ports-commands = (builtins.map (f: ''
        ssh -L 0.0.0.0:${toString f.sourcePort}:127.0.0.1:${toString f.targetPort} -N root@${vm.networking.ipAddress} &
      '') vm.networking.forwardPorts);
      forward-ports-script = pkgs.writeShellScript "${hostName}-forward-ports" ''
        trap terminate SIGINT
        terminate() {
          pkill -SIGINT -P $$
          exit
        }
        ${builtins.concatStringsSep "\n" forward-ports-commands}
        wait
      '';
    in
    {
      config.services.vmnet-broker = {
        enable = lib.mkDefault true;
        networks = lib.mkDefault [
          {
            name = "microvm";
            mode = "shared";
            subnetAddress = "10.0.3.1";
            subnetMask    = "255.255.255.0";
          }
        ];
      };

      config.launchd.daemons.${hostName} = {
        command = service-script;
        serviceConfig = {
          GroupName = "data";
          KeepAlive = true;
          RunAtLoad = true;
          WorkingDirectory = microvm-home;
          StandardOutPath = "/tmp/${hostName}.log";
          StandardErrorPath = "/tmp/${hostName}.log";
        };
      };

      config.launchd.daemons."${hostName}-forward-ports" = {
        command = forward-ports-script;
        serviceConfig = {
          KeepAlive = true;
          RunAtLoad = true;
          StandardOutPath = "/tmp/${hostName}-forward-ports.log";
          StandardErrorPath = "/tmp/${hostName}-forward-ports.log";
        };
      };

      config.system.activationScripts.postActivation.text = lib.mkAfter ''
        # TODO permissions
        mkdir -p "${microvm-home}"
        mkdir -p "${microvm-home}/ssh-host-keys"
        mkdir -p "${microvm-home}/journal"
        mkdir -p "${microvm-home}/tailscale"
        mkdir -p "${microvm-home}/root-home"
        mkdir -p "${microvm-home}/acme"
        mkdir -p /run/acme #??

        if [ ! -f "${microvm-host-key}" ]; then
          ssh-keygen -t ed25519 -f ${microvm-host-key} -N ""
        fi

        chown -R root ${microvm-home}
        chmod -R 700 ${microvm-home}
      '';
    });
}

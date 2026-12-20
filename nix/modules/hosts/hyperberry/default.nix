{
  inputs,
  lib,
  prebuiltPackages,
  ...
} @args:

let
  inherit (args.config) flake;
  inherit (args.config.by) keys;

  hostName = "hyperberry";

  system = "x86_64-linux";
  pkgs = prebuiltPackages.${system};
in
{
  flake.nixosConfigurations.hyperberry = flake.lib.mkNixOS rec {
    inherit system;
    specialArgs = {
      inherit pkgs;
    };
    modules = with flake.modules; [
      (with flake.tags; flake.lib.use [
        flake-default
        nixos-base
        nixos-host
        nixos-workstation
        nixos-privileged
      ])
      nixos.hyperberry
      nixos.hyperberry-hardware
      # Configure wg0 VPN and network bridges for MicroVMs
      nixos.hyperberry-network
      nixos.authorized-keys
      {
        by.presets.authorized-keys = {
          groups = [
            {
              users = [ "root" "jaspine" ];
              keys = keys.ssh.groups.privileged.paths;
            }
            {
              users = [ "builder" ];
              keys = keys.ssh.groups.privileged.paths ++ keys.ssh.groups.wg.paths;
            }
          ];
        };
      }
      nixos.avahi
      nixos.linux-builder
      # Declarative VMs
      nixos.vm-immich
      nixos.vm-jellyfin
      nixos.vm-trilium
      nixos.vx-jupiter
      nixos.vx-jupiter-forward
      nixos.vm-gos-update-server
      nixos.vm-nvidia
      nixos.vm-agent
      nixos.vm-mc-bmo
      # Services
      nixos.hyperberry-jenkins
      nixos.daily-discord-bio
      nixos.daily-discord-bio-jaspine
      # Packages
      nixos.packages-android
      # Robotnix impurity
      nixos.robotnix-host
      # Home-manager
      nixos.home-manager
      {
        by.presets.home-manager.user = "jaspine";
      }
      home-manager.hyperberry
      home-manager.hyperberry-hardware
      home-manager.fish
    ];
  };

  flake.modules.nixos.hyperberry = flake.lib.nixos.mkAspect (with flake.tags; [ hosts ])
    ({
      lib,
      config,
      pkgs,
      ...
    }:  

    let
      inherit (config.by) host-constants;
    in
    {
      boot.loader.systemd-boot = {
        enable = true;
        configurationLimit = 5;
      };
      boot.loader.efi.canTouchEfiVariables = true;

      time.timeZone = "Europe/London";

      i18n.defaultLocale = "en_GB.UTF-8";
      console = {
        font = "${pkgs.terminus_font}/share/consolefonts/ter-132n.psf.gz";
        packages = with pkgs; [ terminus_font ];
        keyMap = "uk";
      };

      nix.settings = {
        substituters = [
          "https://nix-community.cachix.org"
          "https://cache.nixos.org/"
        ];
        trusted-public-keys = [
          "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
        ];
        system-features = [
          "gccarch-armv7-a"
        ];
      };

      boot.binfmt.emulatedSystems = [
        "aarch64-linux"
        "armv7l-linux"
      ];

      security.sudo = {
        enable = true;
        wheelNeedsPassword = false;
      };

      services.openssh = {
        enable = true;
        settings.PasswordAuthentication = false;
      };
      programs.mosh.enable = true;

      services.fail2ban.enable = true;

      services.avahi = {
        enable = true;
        nssmdns4 = true;
        nssmdns6 = false;
        publish = {
          enable = true;
          addresses = true;
          workstation = true;
        };
      };

      services.resolved = {
        enable = true;
      };

      programs.command-not-found.enable = true;
      programs.fish.enable = true;

      age.secrets = {
        restic-password.file = "${inputs.agenix-secrets}/agenix/${hostName}/restic-password.age";
        restic-envvars.file = "${inputs.agenix-secrets}/agenix/${hostName}/restic-envvars.age";
      };

      services.restic =
        let
          defaults = {
            initialize = true;
            timerConfig = {
              OnCalendar = "*-*-* 06:00:00";
              Persistent = true;
            };
            repository = "s3:s3.eu-central-1.s4.mega.io/restic-hyperberry-data";
            passwordFile = config.age.secrets.restic-password.path;
            environmentFile = config.age.secrets.restic-envvars.path;
           progressFps = 0.5;
          };
          mkBackup = opts: defaults // opts;
        in
        {
          backups = {
            hyperberry-media-photos = mkBackup {
              paths = [ "/media/photos" ];
              repository = "s3:s3.eu-central-1.s4.mega.io/restic-hyperberry-media";
              pruneOpts = [
                "--path=/media/photos"
                "--keep-daily=8"
                "--keep-weekly=8"
                "--keep-monthly=6"
              ];
              timerConfig.OnCalendar = "*-*-* 06:00:00";
            };
            hyperberry-data-immich = mkBackup {
              paths = [
                "/data/immich"
                "/data/immich-db"
              ];
              pruneOpts = [
                "--path=/data/immich"
                "--path=/data/immich-db"
                "--keep-daily=8"
                "--keep-weekly=8"
                "--keep-monthly=6"
              ];
              timerConfig.OnCalendar = "*-*-* 06:15:00";
            };
            hyperberry-data-jellyfin = mkBackup {
              paths = [
                "/data/jellyfin-data"
              ];
              pruneOpts = [
                "--path=/data/jellyfin-data"
                "--keep-daily=3"
                "--keep-weekly=3"
              ];
              timerConfig.OnCalendar = "*-*-* 06:35:00";
            };
            hyperberry-data-openwebui = mkBackup {
              paths = [
                "/data/openwebui"
              ];
              pruneOpts = [
                "--path=/data/openwebui"
                "--keep-daily=3"
                "--keep-weekly=3"
              ];
              timerConfig.OnCalendar = "*-*-* 06:45:00";
            };
            hyperberry-data-mc-slime = mkBackup {
              paths = [
                "/data/minecraft-slime"
              ];
              pruneOpts = [
                "--path=/data/minecraft-slime"
                "--keep-weekly=3"
              ];
              timerConfig.OnCalendar = "*-*-* 07:00:00";
            };
            hyperberry-data-mc-wg-0 = mkBackup {
              paths = [
                "/data/minecraft-wg-0"
              ];
              pruneOpts = [
                "--path=/data/minecraft-wg-0"
                "--keep-weekly=3"
              ];
              timerConfig.OnCalendar = "*-*-* 07:14:00";
            };
            hyperberry-data-mc-leedlemon = mkBackup {
              paths = [
                "/data/minecraft-leedlemon"
              ];
              pruneOpts = [
                "--path=/data/minecraft-leedlemon"
                "--keep-weekly=3"
              ];
              timerConfig.OnCalendar = "*-*-* 07:16:00";
            };
            hyperberry-data-teamspeak = mkBackup {
              paths = [
                "/data/teamspeak"
              ];
              pruneOpts = [
                "--path=/data/teamspeak"
                "--keep-weekly=3"
              ];
              timerConfig.OnCalendar = "*-*-* 07:30:00";
            };
            hyperberry-data-trilium = mkBackup {
              paths = [
                "/data/trilium-data"
              ];
              pruneOpts = [
                "--path=/data/trilium-data"
                "--keep-weekly=3"
              ];
              timerConfig.OnCalendar = "*-*-* 07:35:00";
            };
            # Backup to foo2berry
            hyperberry-data-foo2berry =
              let
                tag = "hyperberry-data-foo2berry";
              in
              mkBackup {
                paths = [
                  "/data"
                ];
                repository = "sftp:foo2berry:/data/hyperberry-backups/hyperberry-data";
                extraBackupArgs = [
                  # Decorate with tag for pruning
                  "--tag=${tag}"
                ];
                pruneOpts = [
                  # Limit ForgetGroup to this backup
                  "--tag=${tag}"
                  # Set keep parameters
                  "--keep-daily=8"
                  "--keep-weekly=8"
                  "--keep-monthly=6"
                ];
                timerConfig.OnCalendar = "*-*-* 04:00:00";
              };
            hyperberry-photos-foo2berry =
              let
                tag = "hyperberry-photos-foo2berry";
              in
              mkBackup {
                paths = [
                  "/media/photos"
                ];
                repository = "sftp:foo2berry:/data/hyperberry-backups/hyperberry-photos";
                extraBackupArgs = [
                  # Decorate with tag for pruning
                  "--tag=${tag}"
                ];
                pruneOpts = [
                  # Limit ForgetGroup to this backup
                  "--tag=${tag}"
                  # Set keep parameters
                  "--keep-daily=8"
                  "--keep-weekly=8"
                  "--keep-monthly=6"
                ];
                timerConfig.OnCalendar = "*-*-* 06:00:00";
              };
            hyperberry-data-vm-mc-bmo =
              let
                tag = "hyperberry-data-vm-mc-bmo";
              in
              mkBackup {
                paths = [
                  "/data/minecraft_2026-bmo"
                ];
                extraBackupArgs = [
                  # Decorate with tag for pruning
                  "--tag=${tag}"
                ];
                pruneOpts = [
                  # Limit ForgetGroup to this backup
                  "--tag=${tag}"
                  # Set keep parameters
                  "--keep-daily=8"
                  "--keep-weekly=8"
                  "--keep-monthly=6"
                ];
                timerConfig.OnCalendar = "*-*-* 08:00:00";
              };
          };
        };

      users.users.jaspine = {
        isNormalUser = true;
        shell = pkgs.fish;
        group = "jaspine";
        extraGroups = [
          "wheel"
          "docker"
          "media"
          "data"
        ];
        home = "/home/jaspine";
      };
      users.groups.jaspine = { };
      nix.settings.trusted-users = [ "jaspine" ];

      systemd.tmpfiles.rules = [
        # Ensure home directories are correctly configured.
        "Z /home/jaspine 700 jaspine jaspine"
        "Z /root        700 root   root"
        # Set custom / directories to the correct groups.
        "Z /media       770 root   media" 
        "Z /data        770 root   data" 
      ];

      age.secrets.tailscale-auth-key.file = "${inputs.agenix-secrets}/agenix/tailscale/hosts/hyperberry.age";
    
      services.tailscale = {
        enable = true; 
        authKeyFile = config.age.secrets.tailscale-auth-key.path;
        useRoutingFeatures = lib.mkDefault "both";
      };

      ##########################################################################################
      # For more information, see `man configuration.nix` or https://nixos.org/manual/nixos/stable/options#opt-system.stateVersion .
      # In the vast majority of cases, do not change this version.
      ##########################################################################################
      system.stateVersion = "24.11";
    });

  flake.modules.home-manager.hyperberry = flake.lib.home-manager.mkAspect []
  ({
    lib,
    config,
    pkgs,
    ...
  }:

  {
    home.stateVersion = "25.05";
  });

  #flake.deploy.nodes.hyperberry = {
  #  hostname = "hyperberry";
  #  sshUser = "jaspine";
  #  remoteBuild = false;
  #  profiles.system = {
  #    user = "root";
  #    path = inputs.deploy-rs.lib.x86_64-linux.activate.nixos flake.nixosConfigurations.hyperberry;
  #  };
  #};
}

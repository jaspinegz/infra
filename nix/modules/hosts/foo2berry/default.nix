{
  inputs,
  lib,
  globals,
  prebuiltPackageBranches,
  ...
} @args:

let
  inherit (args.config) flake;
  inherit (args.config.by) keys;

  hostName = "foo2berry";
in
{
  flake.darwinConfigurations.foo2berry = inputs.self.lib.mkDarwin rec {
    system = "aarch64-darwin";
    specialArgs = {
      pkgs = prebuiltPackageBranches.nixpkgs-darwin.${system};
    };
    modules = with flake.modules; [
      (with flake.tags; flake.lib.use [
        flake-default
        darwin-base
        darwin-workstation
      ])
      darwin.foo2berry
      darwin.foo2berry-hardware
      darwin.foo2berry-disk
      darwin.authorized-keys
      {
        by.presets.authorized-keys = {
          groups = [
            {
              users = [ "root" "admin" ];
              keys = keys.ssh.groups.privileged.paths;
            }
            {
              users = [ "builder" ];
              keys = keys.ssh.groups.privileged.paths ++ keys.ssh.groups.wg.paths;
            }
          ];
        };
      }
      darwin.home-manager
      home-manager.foo2berry
      home-manager.foo2berry-hardware
      # MicroVMs
      inputs.vmnet-broker.darwinModules.vmnet-broker
      darwin.foo2berry-vm-proxy
      darwin.foo2berry-vm-immich
      darwin.foo2berry-vm-immich-disk-deps
      # 3rd party modules
      inputs.nix-homebrew.darwinModules.nix-homebrew
      inputs.agenix.darwinModules.default
    ];
  };

  flake.modules.darwin.foo2berry = flake.lib.darwin.mkAspect (with flake.tags; [ hosts ])
    ({
      lib,
      pkgs,
      config,
      ...
    }:

    let
      inherit (config.by) keys git-secrets;
      localAddress = git-secrets.foo2berry.domain;

      nginx' = pkgs.nginx.override { withStream = true; };
    in
    {
      nixpkgs.hostPlatform = "aarch64-darwin";
      networking.hostName = "foo2berry";

      nix-homebrew = {
        # Install Homebrew under the default prefix
        enable = true;

        # User owning the Homebrew prefix
        user = "admin";

        autoMigrate = true;
      };

      system.configurationRevision = inputs.self.rev or inputs.self.dirtyRev or null;

      services.tailscale.enable = true;

      environment.shells = [ pkgs.fish ];
      programs.fish.enable = true;

      services.openssh.enable = true;

      system.primaryUser = "admin";
      users.users.admin = {
        name = "admin";
        home = "/Users/admin";
        uid = 501;
        gid = 20; # staff
      };
      users.users.builder = {
        uid = 701;
        gid = 701;
        description = "Nix remote builder user";
        shell = pkgs.bashInteractive;
      };
      users.groups.builder.gid = 701;
      users.knownUsers = [ "builder" ];

      nix.settings.trusted-users = [ "@admin" "admin" "builder" ];

      environment.systemPackages = with pkgs; [ nginx' ];

      age.secrets = {
        restic-password.file = "${inputs.agenix-secrets}/agenix/${hostName}/restic-password.age";
        restic-envvars.file = "${inputs.agenix-secrets}/agenix/${hostName}/restic-envvars.age";
      };

      services.restic =
        let
          mkBackup = opts: {
            initialize = true;
            repository = "s3:s3.eu-central-1.s4.mega.io/restic-foo2berry-data";
            passwordFile = config.age.secrets.restic-password.path;
            environmentFile = config.age.secrets.restic-envvars.path;
            progressFps = 0.5;
          } // opts;
        in
        {
          backups = {
            foo2berry-data-immich =
              let
                paths = [ "/data/immich" ];
                tag = "foo2berry-immich";
              in
              mkBackup {
                inherit paths;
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
                timerConfig = {
                  # 6 AM daily
                  Hour = 6; Minute = 0;
                };
              };
          };
        };

      environment.etc."bashrc.nix-darwin".text = ''
        if [ -z "$__NIX_DARWIN_SET_ENVIRONMENT_DONE" ]; then
        . ${config.system.build.setEnvironment}
        fi 
      '';

      environment.etc."nginx/conf/nginx.conf".text = ''
        daemon off;
        worker_processes auto;

        events {
          worker_connections  1024;
        }

        stream {
          map $ssl_preread_server_name $name {
              jellyfin.${localAddress} jellyfin;
              immich.${localAddress} immich;
              default immich;
          }

          upstream jellyfin {
              server 10.0.3.2:443;
          }

          upstream immich {
              server 10.0.3.3:443;
          }

          server {
              listen 0.0.0.0:443;
              proxy_pass $name;
              ssl_preread on;
          }
        }
      '';

      launchd = {
        daemons = {
          nginx = {
            script = ''
              #!${pkgs.bash}/bin/bash
              if ! test -e /etc/nginx; then
                  mkdir -p /etc/nginx
                  cp -R ${nginx'}/conf/* /etc/nginx/conf/
              fi

              if ! test -e /etc/nginx/vhosts; then
                  mkdir -p /etc/nginx/vhosts
              fi

              if ! test -e /var/log/nginx; then
                mkdir /var/log/nginx
              fi

              ${nginx'}/bin/nginx -c /etc/nginx/conf/nginx.conf
              ${nginx'}/bin/nginx -s reload
            '';
            serviceConfig = {
              RunAtLoad = true;
              KeepAlive = true;
              EnableTransactions = true;
              StandardOutPath = "/var/log/nginx.launchd.log";
              StandardErrorPath = "/var/log/nginx.launchd.log";
            };
          };
        };
      };

      system.stateVersion = 6;
    });

  flake.modules.home-manager.foo2berry = flake.lib.v2.home-manager.mkAspect {
    extraModules = with flake.modules; [ 
      # Home-manager
      darwin.home-manager
      {
        by.presets.home-manager.user = "admin";
      }
    ];
    module =
      {
        pkgs,
        lib,
        config,
        ...
      }:

      {
        home.file.".bashrc".text =
          let
            env = "/etc/bashrc.nix-darwin";
          in
          ''
            if [ -f ${env} ] then; . ${env}; fi
          '';
      };
  };

  flake.deploy.nodes.foo2berry = {
    hostname = "foo2berry";
    sshUser = "admin";
    remoteBuild = false;
    profiles.system = {
      user = "root";
      path = inputs.deploy-rs.lib.aarch64-darwin.activate.darwin flake.darwinConfigurations.foo2berry;
    };
  };
}

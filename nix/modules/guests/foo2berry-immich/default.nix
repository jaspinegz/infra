{
  inputs,
  lib,
  prebuiltPackageBranches,
  ...
} @args:
let
  inherit (args.config) flake;
  inherit (args.config.by) keys;
  hostName = "foo2berry-vm-immich";

  immich_port = 8903;
  immich-media    = "/data/immich/media";
  immich-db       = "/data/immich/db";
  immich-external = "/data/immich/external";

  mountPoints = {
    immich          = "/shares/immich-media";
    postgresql      = "/shares/immich-db";
    immich-external = "/shares/immich-external";
  };
in
{
  flake.modules.darwin."${hostName}-disk-deps" = flake.lib.darwin.mkAspect [ ]
    ({
      lib,
      config,
      ...
    }:

    {
      foo2berry-disk.directories.data = {
        ensureDirectories = [
          "${immich-media}    admin wheel 770"
          "${immich-db}       admin wheel 770"
          "${immich-external} admin wheel 770"
        ];
      };
    });

  flake.modules.darwin.${hostName} = flake.lib.darwin.mkMicroVM rec {
    enable = true;
    inherit hostName;
    system = "aarch64-linux";
    extraModules = with flake.modules; [
      nixos.authorized-keys
      {
        by.presets.authorized-keys = {
          groups = [
            {
              keys = keys.ssh.hosts.foo2berry.paths ++ keys.ssh.groups.privileged.paths;
              users = [ "root" ];
            }
          ];
        };
      }
      nixos.unix-groups
    ];
    microvmConfig = {
      networking = {
        macAddress = "02:00:00:00:00:13";
        ipAddress = "10.0.3.3";
        forwardPorts = [
          {
            sourcePort = 80;
            targetPort = 80;
          }
          {
            sourcePort = 443;
            targetPort = 443;
          }
        ];
      };
      tailscale = {
        enable = true;
        autologin.enable = true;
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
  in
  {
    microvm.vcpu = 4;
    microvm.mem = 1024 * 3;

    microvm.shares = [
      # Immich media storage
      {
        source = immich-media;
        mountPoint = mountPoints.immich;
        tag = "immich-media";
        proto = "virtiofs";
        socket = "immich-media.sock";
      }
      # PostgreSQL database storage
      {
        source = immich-db;
        mountPoint = mountPoints.postgresql;
        tag = "immich-db";
        proto = "virtiofs";
        socket = "immich-db.sock";
      }
      # Immich external media libraries
      {
        source = immich-external;
        mountPoint = mountPoints.immich-external;
        tag = "immich-external";
        proto = "virtiofs";
        socket = "immich-external.sock";
      }
      # SSL certificates
      {
        source = "/etc/ssl/certs";
        mountPoint = "/shares/certs";
        tag = "ssl-certs";
        proto = "virtiofs";
        socket = "ssl-certs.sock";
      }
    ];

    # Virtualization.framework Shared Directories always set uid=0,gid=0 in the
    # guest on virtiofs mounts. However, systemd services require chmod
    # permission for their execution directories, and many other services need
    # it as well (postgresql to manage its own database directory). Setup a
    # bindfs mount for the relevant directories to work around this.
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
          certs = {
            source = "/shares/certs";
            target = "/etc/ssl/certs";
            ownership = {
              force-user  = "root";
              force-group = "nginx";
              perms       = "0750";
            };
            inherit policy;
          };
          postgresql = {
            source = "/shares/immich-db";
            target = "/var/lib/postgresql";
            service.after = [ "shares-postgresql.mount" ];
            ownership = {
              force-user  = "postgres";
              force-group = "postgres";
              perms       = "0700";
            };
            inherit policy;
          };
          immich = {
            source = "/shares/immich-media";
            target = "/var/lib/immich";
            service.after = [ "shares-immich.mount" ];
            ownership = {
              force-user  = "immich";
              force-group = "immich";
              perms       = "0700";
            };
            inherit policy;
          };
          external = {
            source = "/shares/immich-external";
            target = "/media";
            service.after = [ "shares-external.mount" ];
            ownership = {
              force-user  = "immich";
              force-group = "immich";
              perms       = "0700";
            };
            inherit policy;
          };
        };
    };

    environment.systemPackages = with pkgs; [
      immich-cli
      bindfs
    ];

    # Immich service configuration
    services.immich = {
      enable = true;
      package = prebuiltPackageBranches.nixpkgs-immich.${pkgs.system}.immich;
      openFirewall = true;
      host = "0.0.0.0";
      port = immich_port;
      database = {
        enable = true;
        createDB = true;
      };
      machine-learning.enable = false;
    };

    #services.postgresql.dataDir = "/var/lib/postgresql.db";

    users.users.immich.extraGroups = [ "media" "data" ];
    users.users.postgres.extraGroups = [ "data" ];

    # Nginx reverse proxy with SSL
    services.nginx =
      let
        tailscale_address = secrets.hosts.foo2berry-vm-immich.ssh.hostName;
        local_address = "immich.${secrets.foo2berry.domain}";
        locations."/" = {
          proxyPass = "http://localhost:${toString immich_port}";
          proxyWebsockets = true;

          extraConfig = ''
            client_max_body_size 16G;
          '';
        };
      in
      {
        enable = true;
        virtualHosts."${tailscale_address}" = {
          forceSSL = true;
          sslCertificate = "/etc/ssl/certs/${tailscale_address}.crt";
          sslCertificateKey = "/etc/ssl/certs/${tailscale_address}.key";
          inherit locations;
        };
        virtualHosts."${local_address}" = {
          forceSSL = true;
          enableACME = true;
          acmeRoot = null;
          inherit locations;
        };
      };

    age.secrets.cloudflare-key.file = "${inputs.agenix-secrets}/agenix/foo2berry/cloudflare-key.age";

    security.acme = {
      acceptTerms = true;
      defaults.email = secrets.foo2berry.acme.email;
      certs."immich.${secrets.foo2berry.domain}" = {
        domain = "immich.${secrets.foo2berry.domain}";
        group = "nginx";
        dnsProvider = "cloudflare";
        environmentFile = config.age.secrets.cloudflare-key.path;
      };
    };

    users.users.nginx.extraGroups = [ "data" ];

    networking.firewall.allowedTCPPorts = [
      22
      80
      443
    ];
  });
}

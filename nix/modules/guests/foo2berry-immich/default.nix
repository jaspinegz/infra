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
  immich_media = "/data/immich/media";
  immich_db = "/data/immich/db";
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
          "${immich_media}  root data 770"
          "${immich_db}     root data 770"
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
        ];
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

  {
    microvm.vcpu = 8;
    microvm.mem = 1024 * 6 + 1;

    microvm.shares = [
      # Immich media storage
      {
        source = immich_media;
        mountPoint = "/var/lib/immich";
        tag = "immich-media";
        proto = "virtiofs";
        socket = "immich-media.sock";
      }
      # PostgreSQL database storage
      {
        source = immich_db;
        mountPoint = "/var/lib/postgresql";
        tag = "immich-db";
        proto = "virtiofs";
        socket = "immich-db.sock";
      }
      # SSL certificates
      {
        source = "/etc/ssl/certs";
        mountPoint = "/etc/ssl/certs";
        tag = "ssl-certs";
        proto = "virtiofs";
        socket = "ssl-certs.sock";
      }
    ];

    environment.systemPackages = with pkgs; [
      immich-cli
    ];

    # Immich service configuration
    services.immich = {
      enable = true;
      package = builtins.break prebuiltPackageBranches.nixpkgs-immich.${pkgs.system}.immich;
      openFirewall = true;
      host = "0.0.0.0";
      port = immich_port;
      database = {
        enable = true;
        createDB = true;
      };
      machine-learning.enable = false;
    };

    users.users.immich.extraGroups = [ "media" "data" ];
    users.users.postgres.extraGroups = [ "data" ];

    # Nginx reverse proxy with SSL
    services.nginx =
      let
        secrets = config.by.git-secrets;
        tailscale_address = secrets.hosts.foo2berry-vm-immich.ssh.hostName;
        local_address = "immich.${secrets.foo2berry-proxy.domain}";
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
          default = true;
          sslCertificate = "/etc/ssl/certs/${local_address}.crt";
          sslCertificateKey = "/etc/ssl/certs/${local_address}.key";
          inherit locations;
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

{
  inputs,
  lib,
  globals,
  prebuiltPackageBranches,
  ...
} @args:

let
  inherit (args.config) flake;

  hostName = "vm-jellyfin";
  jellyfin_library = "/media/content";
  jellyfin_data = "/data/jellyfin-data";
  jellyfin_cache = "/data/jellyfin-cache";
  jellyfin_http = 8096;
in
{
  flake.modules.nixos.${hostName} = flake.lib.v2.nixos.mkMicroVM
  rec {
    inherit hostName;
    enable = true;
    system = "x86_64-linux";
    extraModules = [
      ### aspects
      ### 3rd party modules
      inputs.agenix.nixosModules.default
      ({
        config,
        pkgs,
        ...
      }:

      let
        secrets = config.by.git-secrets;
      in
      {
        microvm.vcpu = 16;
        microvm.mem = 1024 * 6 + 1;
        microvm.shares = [
          # jellyfin media library
          {
            source = jellyfin_library;
            mountPoint = "/shares/jellyfin/library";
            tag = "jellyfin-library";
            proto = "virtiofs";
            socket = "jellyfin-library.sock";
          }
          # jellyfin data directory
          {
            source = jellyfin_data;
            mountPoint = "/shares/jellyfin/data";
            tag = "jellyfin-data";
            proto = "virtiofs";
            socket = "jellyfin-data.sock";
          }
          # jellyfin cache directory
          {
            source = jellyfin_cache;
            mountPoint = "/var/cache/jellyfin";
            tag = "jellyfin-cache";
            proto = "virtiofs";
            socket = "jellyfin-cache.sock";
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
              library = {
                source = "/shares/jellyfin/library";
                target = "/srv/jellyfin/library";
                service.after = [ "shares-library.mount" ];
                ownership = {
                  force-user  = "jellyfin";
                  force-group = "jellyfin";
                  perms       = "0700";
                };
                inherit policy;
              };
              data = {
                source = "/shares/jellyfin/data";
                target = "/srv/jellyfin/data";
                service.after = [ "shares-data.mount" ];
                ownership = {
                  force-user  = "jellyfin";
                  force-group = "jellyfin";
                  perms       = "0700";
                };
                inherit policy;
              };
            };
        };

        microvm.virtiofsd.extraArgs = [ "--cache=auto" ];   # or "always" for a read-only store

        nix.channel.enable = false;

        systemd.tmpfiles.rules = [
          "Z /etc/ssl/certs 550 root data"
        ];

        services.jellyfin = {
          enable = true;
          package = prebuiltPackageBranches.nixpkgs-unstable.${system}.jellyfin;
          dataDir = "/srv/jellyfin/data";
        };

        systemd.services.jellyfin.environment = {
          DOTNET_GCHeapHardLimit = "0x100000000"; # 4 GB cap
        };

        users.users.jellyfin.extraGroups = [ "media" "data" ];

        # Nginx reverse proxy with SSL
        services.nginx =
          let
            address = secrets.hosts.${hostName}.ssh.hostName;
          in
          {
            enable = true;
            recommendedProxySettings = true;
            recommendedGzipSettings = true;
            recommendedOptimisation = true;
            recommendedTlsSettings = true;
            virtualHosts."${address}" = {
              default = true;
              forceSSL = false;
              addSSL = true;
              sslCertificate = "/etc/ssl/certs/${address}.crt";
              sslCertificateKey = "/etc/ssl/certs/${address}.key";
              locations."/" = {
                proxyPass = "http://localhost:${toString jellyfin_http}";
                proxyWebsockets = true;
              };
            };
          };

          users.users.nginx.extraGroups = [ "data" ]; # for certs

          networking.firewall.allowedTCPPorts = [
            22
            80
            443
          ];
        })
      ];
      microvmConfig = {
        networking = {
          macAddress = "02:00:00:00:00:08";
          ipAddress = "10.0.0.18";
        };
        tailscale = {
          enable = true;
          autologin.enable = true;
        };
      };
      tags = with flake.tags; [ ];
    };
}

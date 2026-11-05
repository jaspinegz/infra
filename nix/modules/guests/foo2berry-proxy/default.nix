{
  inputs,
  lib,
  ...
} @args:
let
  inherit (args.config) flake;
  inherit (args.config.by) keys;
  hostName = "foo2berry-vm-proxy";
in
{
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
    ];
    microvmConfig = {
      networking = {
        macAddress = "02:00:00:00:00:12";
        ipAddress = "10.0.3.2";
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
    inherit (config.by) git-secrets;
  in
  {
    microvm.vcpu = 2;
    microvm.mem = 1024 * 1;

    microvm.shares = [
      # SSL certificates
      {
        source = "/etc/ssl/certs";
        mountPoint = "/shares/certs";
        tag = "shares-certs";
        proto = "virtiofs";
      }
    ];

    by.programs.bindfs = {
      enable = true;
      mounts.certs = {
        source = "/shares/certs";
        target = "/etc/ssl/certs";
        ownership = {
          force-user  = "root";
          force-group = "nginx";
          perms       = "0750";
        };
        policy = {
          chown = "ignore";
          chgrp = "ignore";
          chmod = "ignore";
        };
      };
    };

    services.nginx =
      let
        destination = "100.91.239.123";
        tailscaleAddress = git-secrets.hosts.foo2berry-vm-proxy.ssh.hostName;
        localAddress = "jellyfin.${git-secrets.foo2berry.domain}";

        locations."/" = {
          proxyPass = "http://${destination}";
          proxyWebsockets = true;
        };
      in
      {
        enable = true;
        recommendedProxySettings = true;
        virtualHosts."${tailscaleAddress}" = {
          forceSSL = true;
          sslCertificate = "/etc/ssl/certs/${tailscaleAddress}.crt";
          sslCertificateKey = "/etc/ssl/certs/${tailscaleAddress}.key";
          inherit locations;
        };
        virtualHosts."${localAddress}" = {
          forceSSL = true;
          enableACME = true;
          acmeRoot = null;
          inherit locations;
        };
      };

    age.secrets.cloudflare-key.file = "${inputs.agenix-secrets}/agenix/foo2berry/cloudflare-key.age";

    security.acme = {
      acceptTerms = true;
      defaults.email = git-secrets.foo2berry.acme.email;
      certs."jellyfin.${git-secrets.foo2berry.domain}" = {
        domain = "jellyfin.${git-secrets.foo2berry.domain}";
        group = "nginx";
        dnsProvider = "cloudflare";
        environmentFile = config.age.secrets.cloudflare-key.path;
      };
    };

    networking.firewall.allowedTCPPorts = [
      22
      80
      443
    ];
  });
}

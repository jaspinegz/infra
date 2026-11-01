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
    inherit (config.by) git-secrets;
  in
  {
    microvm.vcpu = 2;
    microvm.mem = 1024 * 1;

    services.nginx =
      let
        destination = "100.91.239.123";
      in
      {
        enable = true;
        recommendedProxySettings = true;
        virtualHosts."jellyfin.${git-secrets.foo2berry.domain}" = {
          forceSSL = false;
          enableACME = true;
          acmeRoot = null;
          locations."/" = {
            proxyPass = "http://${destination}";
            proxyWebsockets = true;
          };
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
  });
}

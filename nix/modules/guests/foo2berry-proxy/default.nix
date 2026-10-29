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
    microvm.vcpu = 1;
    microvm.mem = 1024 * 4;

    services.nginx = {
      enable = true;
      virtualHosts."test" = {
        locations."/" = {
          return = "200 '<html><body>It works</body></html>'";
          extraConfig = ''
            default_type text/html;
          '';
        };
      };
    };
  });
}

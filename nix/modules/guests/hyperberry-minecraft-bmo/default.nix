{
  inputs,
  lib,
  globals,
  ...
} @args:

let
  inherit (args.config) flake;

  hostName = "vm-mc-bmo";
  port = 25565;
  data = "/data/minecraft_2026-bmo";
in
{
  flake.modules.nixos.${hostName} = flake.lib.nixos.mkMicroVM
  rec {
      enable = true;
      inherit hostName;
      system = "x86_64-linux";
      extraModules = [
        ### aspects
        ### 3rd party modules
        inputs.agenix.nixosModules.default
        inputs.nix-minecraft.nixosModules.minecraft-servers
      ];
      microvmConfig = {
        networking = {
          macAddress = "02:00:00:00:00:20";
          ipAddress = "10.0.0.30";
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
    builtins.break {
      microvm.vcpu = 4;
      microvm.mem = 1024 * 8 + 1;
      microvm.shares = [
        {
          proto = "virtiofs";
          source = data;
          mountPoint = "/shares/minecraft";
          tag = "shares-minecraft";
        }
      ];

      systemd.tmpfiles.rules = [
        "Z ${data}         770 root data -"
        "Z ${data}/vanilla 770 root data -"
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
            minecraft = {
              source = "/shares/minecraft";
              target = "/srv/minecraft";
              service.after = [ "shares-minecraft.mount" ];
              ownership = {
                force-user  = "minecraft";
                force-group = "minecraft";
                perms       = "0750";
              };
              inherit policy;
            };
          };
        };

      services.minecraft-servers = {
        enable = true;
        eula = true;
        openFirewall = true;
        dataDir = "/srv/minecraft";
        managementSystem = {
          tmux.enable = true;
        };
        servers.vanilla = {
          enable = true;
          jvmOpts = "-Xmx7G -Xms4G";
          package = pkgs.minecraftServers.vanilla;
          serverProperties = {
            server-port = port;
            difficulty = 3;
            max-players = 2;
            motd = "jaspine & bmo's server";
            white-list = true;
            enable-rcon = true;
            "rcon.password" = secrets.vm-mc-bmo.rcon-password;
          };
        };
      };
      
      environment.systemPackages = with pkgs; [
        (writeShellScriptBin "rcon-cmd" ''
          #!${pkgs.bash}/bin/bash
          ${pkgs.rcon}/bin/rcon -H 127.0.0.1 -p 25575 -P "${secrets.vm-mc-bmo.rcon-password}" "$@"
        '')
      ];
    });
}

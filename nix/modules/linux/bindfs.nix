{
  inputs,
  ...
} @args:
let
  inherit (args.config) flake;
in

{
  flake.modules.nixos.bindfs = flake.lib.nixos.mkAspect (with flake.tags; [ nixos-base ])
    ({
      lib,
      config,
      pkgs,
      ...
    }:

    let
      cfg = config.by.programs.bindfs;
    in
   {
      options.by.programs.bindfs = {
        enable = lib.mkEnableOption "Enable bindfs mount generation.";
        mounts = lib.mkOption {
          type = lib.types.attrsOf (lib.types.submodule {
            options = {
              source = lib.mkOption {
                type = lib.types.str;
              };
              target = lib.mkOption {
                type = lib.types.str;
              };
              service = lib.mkOption {
                type = lib.types.attrs;
                default = { };
              };
              ownership = {
                force-user  = lib.mkOption {
                  type = lib.types.nullOr lib.types.str;
                  default = null;
                };
                force-group = lib.mkOption {
                  type = lib.types.nullOr lib.types.str;
                  default = null;
                };
                perms = lib.mkOption {
                  type = lib.types.nullOr lib.types.str;
                  default = null;
                };
                #TODO
                # --mirror
                # --mirror-only
                # --map
                # --map-paswsd
                # --map-group
                # --map-passwd-rev
                # --map-group-rev
                # --uid-offset
                # --gid-offset
                # --create-as-user
                # --create-as-mounter
                # --create-for-user
                # --create-for-group
                # --create-with-perms
                # --delete-deny
                # --rename-deny
                # --read-rate
                # --write-rate
                # --hide-hard-links
                # --resolve-symlinks
                # --resolved-symlink-deletion
                # --no-allow-other
                # --realistic-permissions
                # --ctime-from-mtime
                # --enable-lock-forwarding
                # --disable-lock-forwarding
                # --enable-ioctl
                # --block-devices-as-files
                # --multithreaded
                # --direct-io
                # --no-direct-io
                # --forward-odirect
                # -r
                # -d
              };
              policy = {
                chown = lib.mkOption {
                  type = lib.types.enum [ "normal" "ignore" "deny" ];
                  default = "normal";
                };
                chgrp = lib.mkOption {
                  type = lib.types.enum [ "normal" "ignore" "deny" ];
                  default = "normal";
                };
                chmod = lib.mkOption {
                  type = lib.types.enum [ "normal" "ignore" "deny" ];
                  default = "normal";
                  #TODO
                  # --chmod-filter
                  # --chmod-allow-x
                };
                xattr = lib.mkOption {
                  type = lib.types.enum [ "none" "ro" "rw" ];
                  default = "rw";
                };
              };
            };
          });
        };
      };

      config = lib.mkIf (cfg.enable) {
        systemd.services = builtins.listToAttrs (
          lib.mapAttrsToList (mountName: mount: {
            name  = "bindfs-${mountName}";
            value = {
              enable = true;
              wantedBy = [ "local-fs.target" ];
              serviceConfig = {
                User = "root";
                Type = "forking";
                ExecStart = pkgs.writeShellScript "bindfs-${mountName}.sh"
                  (let
                    opts = lib.cli.toCommandLineGNU { } mount.ownership ++ [
                      "--chown-${mount.policy.chown}"
                      "--chgrp-${mount.policy.chgrp}"
                      "--chmod-${mount.policy.chmod}"
                      "--xattr-${mount.policy.xattr}"
                    ];
                    optsStr = builtins.concatStringsSep " " opts;
                  in
                  ''
                    # Make sure directory exists
                    mkdir -p ${mount.target}
                    chmod 000 ${mount.target}
                    # Set a high soft-cap for maximum number of open file descriptors
                    ulimit -n 524288
                    # Start the bindfs mount
                    ${pkgs.bindfs}/bin/bindfs ${optsStr} ${mount.source} ${mount.target}
                  '');
              };
            } // mount.service;
          }) cfg.mounts
        );
      };
    });
}

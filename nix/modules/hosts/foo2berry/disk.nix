{
  inputs,
  prebuiltPackageBranches,
  ...
} @args:
let
  inherit (args.config) flake;
in

{
  flake.modules.darwin.foo2berry-disk  = flake.lib.darwin.mkAspect []
    ({
      lib,
      config,
      pkgs,
      ...
    }:

    let
      cfg = config.foo2berry-disk;
    in
    {
      options.foo2berry-disk = {
        directories = lib.mkOption {
          type = lib.types.attrsOf (lib.types.submodule {
            options = {
              ensureDirectories = lib.mkOption {
                type = lib.types.listOf lib.types.str;
                example = "/data/a/b/c root wheel 775";
              };
            };
          });
        };
      };

      config.age.secrets.foo2berry-data-key.file = "${inputs.agenix-secrets}/agenix/foo2berry/foo2berry-data-key.age";

      # Ensure /data is mounted
      config.launchd.daemons.mount-foo2berry-data =
        let
          keyPath = config.age.secrets.foo2berry-data-key.path;
          disk = "EA97F46E-8A9A-413A-BB32-EB117DC2BE3F";
          mountPoint = "/data";
          logFile = "/var/log/mount-foo2berry-data.log";

          #TODO: this is completely nonfunctional due to FDA
          ensureDirectoryCommands = lib.concatMapStringsSep "\n" (v: (
            lib.concatMapStringsSep "\n" (dir: ''
              DIRLINE="${dir}"
              PATH=$(echo "$DIRLINE"  | ${pkgs.gawk}/bin/awk '{ print $1 }')
              OWNER=$(echo "$DIRLINE" | ${pkgs.gawk}/bin/awk '{ print $2 }')
              GROUP=$(echo "$DIRLINE" | ${pkgs.gawk}/bin/awk '{ print $3 }')
              MODE=$(echo "$DIRLINE"  | ${pkgs.gawk}/bin/awk '{ print $4 }')
              ${pkgs.coreutils}/bin/mkdir -p "$PATH"
              ${pkgs.coreutils}/bin/chown -fR "$OWNER":"$GROUP" "$PATH"
              ${pkgs.coreutils}/bin/chmod -fR "$MODE" "$PATH"
            '') v.ensureDirectories)
          ) (builtins.attrValues cfg.directories);
        in
        {
          script = ''
            #!/bin/bash
            set -x
            sleep 1
            echo "checking ${keyPath}"
            echo $(whoami)
            if [ ! -f ${keyPath} ]; then
              echo "key not available, exiting"
              exit 1
            fi
            echo "checking if ${mountPoint} is mounted"
            mount | grep -q ${mountPoint}
            if [ $? -ne 0 ]; then
              echo "trying to mount"
              cat ${keyPath} | diskutil apfs unlockVolume ${disk} -mountPoint ${mountPoint} -stdinpassphrase
              if [ $? -ne 0 ]; then
                echo "mount failed"
                exit 1
              fi
              # create necessary directories
              ${ensureDirectoryCommands}
            fi
            exit 0
          '';
          serviceConfig = {
            RunAtLoad = true;
            KeepAlive.SuccessfulExit = false;
            StandardOutPath = logFile;
            StandardErrorPath = logFile;
            WatchPaths = [ keyPath ];
          };
        };

    });
}

# Modified version of NixOS module services.backup.restic[0] to support
# Darwin hosts.
# [0]: https://github.com/NixOS/nixpkgs/blob/nixos-unstable/nixos/modules/services/backup/restic.nix
{
  inputs,
  lib,
  ...
} @args:

let
  inherit (args.config) flake;
  lib' = flake.lib;

  launchdTimerOpts = {
    Minute  = lib.mkOption { type = lib.types.nullOr lib.types.int; default = null; };
    Hour    = lib.mkOption { type = lib.types.nullOr lib.types.int; default = null; };
    Day     = lib.mkOption { type = lib.types.nullOr lib.types.int; default = null; };
    Weekday = lib.mkOption { type = lib.types.nullOr lib.types.int; default = null; };
    Month   = lib.mkOption { type = lib.types.nullOr lib.types.int; default = null; };
  };
in
{
  flake.modules.darwin.restic = lib'.v2.darwin.mkAspect {
    tags = with flake.tags; [ darwin-base ];
    module = 
      {
        lib,
        pkgs,
        config,
        utils ? pkgs.utils,
        ...
      }:

      {
        options.services.restic.backups = lib.mkOption {
          description = ''
            Periodic backups to create with Restic.
          '';
          type = lib.types.attrsOf (
            lib.types.submodule (
              { name, ... }:
              {
                options = {
                  passwordFile = lib.mkOption {
                    type = with lib.types; nullOr str;
                    default = null;
                    description = ''
                      Read the repository password from a file.
                    '';
                    example = "/etc/nixos/restic-password";
                  };

                  environmentFile = lib.mkOption {
                    type = with lib.types; nullOr str;
                    default = null;
                    description = ''
                      file containing the credentials to access the repository, in the
                      format of an EnvironmentFile as described by {manpage}`systemd.exec(5)`
                    '';
                  };

                  rcloneOptions = lib.mkOption {
                    type =
                      with lib.types;
                      nullOr (
                        attrsOf (oneOf [
                          str
                          bool
                        ])
                      );
                    default = null;
                    description = ''
                      Options to pass to rclone to control its behavior.
                      See <https://rclone.org/docs/#options> for
                      available options. When specifying option names, strip the
                      leading `--`. To set a flag such as
                      `--drive-use-trash`, which does not take a value,
                      set the value to the Boolean `true`.
                    '';
                    example = {
                      bwlimit = "10M";
                      drive-use-trash = "true";
                    };
                  };

                  rcloneConfig = lib.mkOption {
                    type =
                      with lib.types;
                      nullOr (
                        attrsOf (oneOf [
                          str
                          bool
                        ])
                      );
                    default = null;
                    description = ''
                      Configuration for the rclone remote being used for backup.
                      See the remote's specific options under rclone's docs at
                      <https://rclone.org/docs/>. When specifying
                      option names, use the "config" name specified in the docs.
                      For example, to set `--b2-hard-delete` for a B2
                      remote, use `hard_delete = true` in the
                      attribute set.
                      Warning: Secrets set in here will be world-readable in the Nix
                      store! Consider using the `rcloneConfigFile`
                      option instead to specify secret values separately. Note that
                      options set here will override those set in the config file.
                    '';
                    example = {
                      type = "b2";
                      account = "xxx";
                      key = "xxx";
                      hard_delete = true;
                    };
                  };

                  rcloneConfigFile = lib.mkOption {
                    type = with lib.types; nullOr path;
                    default = null;
                    description = ''
                      Path to the file containing rclone configuration. This file
                      must contain configuration for the remote specified in this backup
                      set and also must be readable by root. Options set in
                      `rcloneConfig` will override those set in this
                      file.
                    '';
                  };

                  inhibitsSleep = lib.mkOption {
                    default = false;
                    type = lib.types.bool;
                    example = true;
                    description = ''
                      Prevents the system from sleeping while backing up.
                    '';
                  };

                  repository = lib.mkOption {
                    type = with lib.types; nullOr str;
                    default = null;
                    description = ''
                      repository to backup to.
                    '';
                    example = "sftp:backup@192.168.1.100:/backups/${name}";
                  };

                  repositoryFile = lib.mkOption {
                    type = with lib.types; nullOr path;
                    default = null;
                    description = ''
                      Path to the file containing the repository location to backup to.
                    '';
                  };

                  paths = lib.mkOption {
                    # This is nullable for legacy reasons only. We should consider making it a pure listOf
                    # after some time has passed since this comment was added.
                    type = lib.types.nullOr (lib.types.listOf lib.types.str);
                    default = [ ];
                    description = ''
                      Which paths to backup, in addition to ones specified via
                      `dynamicFilesFrom`.  If null or an empty array and
                      `dynamicFilesFrom` is also null, no backup command will be run.
                       This can be used to create a prune-only job.
                    '';
                    example = [
                      "/var/lib/postgresql"
                      "/home/user/backup"
                    ];
                  };

                  command = lib.mkOption {
                    type = lib.types.listOf lib.types.str;
                    default = [ ];
                    description = ''
                      Command to pass to --stdin-from-command. If null or an empty array, and `paths`/`dynamicFilesFrom`
                      are also null, no backup command will be run.
                    '';
                    example = [
                      "sudo"
                      "-u"
                      "postgres"
                      "pg_dumpall"
                    ];
                  };

                  exclude = lib.mkOption {
                    type = lib.types.listOf lib.types.str;
                    default = [ ];
                    description = ''
                      Patterns to exclude when backing up. See
                      https://restic.readthedocs.io/en/latest/040_backup.html#excluding-files for
                      details on syntax.
                    '';
                    example = [
                      "/var/cache"
                      "/home/*/.cache"
                      ".git"
                    ];
                  };

                  timerConfig = lib.mkOption {
                    type = lib.types.nullOr (lib.types.submodule { options = launchdTimerOpts; });
                    default = {
                      Hour = 6;
                    };
                    description = ''
                      When to run the backup. See {manpage}`launchd.plist(5)`
                      "StartCalendarInterval" for details. If null no timer is
                      created and the backup will only run when explicitly
                      started.
                    '';
                    example = {
                      Hour   = 6;
                      Minute = 30;
                    };
                  };

                  user = lib.mkOption {
                    type = lib.types.str;
                    default = "root";
                    description = ''
                      As which user the backup should run.
                    '';
                    example = "postgresql";
                  };

                  extraBackupArgs = lib.mkOption {
                    type = lib.types.listOf lib.types.str;
                    default = [ ];
                    description = ''
                      Extra arguments passed to restic backup.
                    '';
                    example = [
                      "--cleanup-cache"
                      "--exclude-file=/etc/nixos/restic-ignore"
                    ];
                  };

                  extraOptions = lib.mkOption {
                    type = lib.types.listOf lib.types.str;
                    default = [ ];
                    description = ''
                      Extra extended options to be passed to the restic --option flag.
                    '';
                    example = [
                      "sftp.command='ssh backup@192.168.1.100 -i /home/user/.ssh/id_rsa -s sftp'"
                    ];
                  };

                  initialize = lib.mkOption {
                    type = lib.types.bool;
                    default = false;
                    description = ''
                      Create the repository if it doesn't exist.
                    '';
                  };

                  pruneOpts = lib.mkOption {
                    type = lib.types.listOf lib.types.str;
                    default = [ ];
                    description = ''
                      A list of options (--keep-\* et al.) for 'restic forget
                      --prune', to automatically prune old snapshots.  The
                      'forget' command is run *after* the 'backup' command, so
                      keep that in mind when constructing the --keep-\* options.
                    '';
                    example = [
                      "--keep-daily 7"
                      "--keep-weekly 5"
                      "--keep-monthly 12"
                      "--keep-yearly 75"
                    ];
                  };

                  runCheck = lib.mkOption {
                    type = lib.types.bool;
                    default = builtins.length config.services.restic.backups.${name}.checkOpts > 0;
                    defaultText = lib.literalExpression "builtins.length config.services.backups.${name}.checkOpts > 0";
                    description = "Whether to run the `check` command with the provided `checkOpts` options.";
                    example = true;
                  };

                  checkOpts = lib.mkOption {
                    type = lib.types.listOf lib.types.str;
                    default = [ ];
                    description = ''
                      A list of options for 'restic check'.
                    '';
                    example = [
                      "--with-cache"
                    ];
                  };

                  dynamicFilesFrom = lib.mkOption {
                    type = with lib.types; nullOr str;
                    default = null;
                    description = ''
                      NOTE: Not implemented for Darwin.

                      A script that produces a list of files to back up.  The
                      results of this command are given to the '--files-from'
                      option. The result is merged with paths specified via `paths`.
                    '';
                    example = "find /home/matt/git -type d -name .git";
                  };

                  backupPrepareCommand = lib.mkOption {
                    type = with lib.types; nullOr str;
                    default = null;
                    description = ''
                      A script that must run before starting the backup process.
                    '';
                  };

                  backupCleanupCommand = lib.mkOption {
                    type = with lib.types; nullOr str;
                    default = null;
                    description = ''
                      A script that must run after finishing the backup process.
                    '';
                  };

                  package = lib.mkPackageOption pkgs "restic" { };

                  createWrapper = lib.mkOption {
                    type = lib.types.bool;
                    default = true;
                    description = ''
                      Whether to generate and add a script to the system path, that has the same environment variables set
                      as the systemd service. This can be used to e.g. mount snapshots or perform other opterations, without
                      having to manually specify most options.
                    '';
                  };

                  progressFps = lib.mkOption {
                    type = with lib.types; nullOr numbers.nonnegative;
                    default = null;
                    description = ''
                      Controls the frequency of progress reporting.
                    '';
                    example = 0.1;
                  };

                  noCache = lib.mkOption {
                    type = lib.types.bool;
                    default = false;
                    description = ''
                      Disables local caching of repository data. May improve performance for local repositories.
                    '';
                  };
                };
              }
            )
          );
          default = { };
          example = {
            localbackup = {
              paths = [ "/home" ];
              exclude = [ "/home/*/.cache" ];
              repository = "/mnt/backup-hdd";
              passwordFile = "/etc/nixos/secrets/restic-password";
              initialize = true;
            };
            remotebackup = {
              paths = [ "/home" ];
              repository = "sftp:backup@host:/backups/home";
              passwordFile = "/etc/nixos/secrets/restic-password";
              extraOptions = [
                "sftp.command='ssh backup@host -i /etc/nixos/secrets/backup-private-key -s sftp'"
              ];
              timerConfig = {
                Hour   = 0;
                Minute = 5;
              };
            };
            commandbackup = {
              command = [
                "\${lib.getExe pkgs.sudo}"
                "-u postgres"
                "\${pkgs.postgresql}/bin/pg_dumpall"
              ];
              extraBackupArgs = [ "--tag database" ];
              repository = "s3:example.com/mybucket";
              passwordFile = "/etc/nixos/secrets/restic-password";
              environmentFile = "/etc/nixos/secrets/restic-environment";
              pruneOpts = [
                "--keep-daily 14"
                "--keep-weekly 4"
                "--keep-monthly 2"
                "--group-by tags"
              ];
            };
          };
        };

        config = {
          launchd.daemons = lib.mapAttrs' (
            name: backup:
            let
              extraOptions = lib.concatMapStrings (arg: " -o ${arg}") backup.extraOptions;
              cacheFlag = lib.optionalString backup.noCache " --no-cache";
              resticCmd = "${lib.getExe backup.package}${extraOptions}${cacheFlag}";
              excludeFlags = lib.optional (
                backup.exclude != [ ]
              ) "--exclude-file=${pkgs.writeText "exclude-patterns" (lib.concatStringsSep "\n" backup.exclude)}";
              fileBackup = (backup.dynamicFilesFrom != null) || (backup.paths != null && backup.paths != [ ]);
              commandBackup = backup.command != [ ];
              doInit = backup.initialize || doBackup || backup.backupPrepareCommand != null;
              initCmd = ''
                ${lib.optionalString (backup.backupPrepareCommand != null) ''
                  ${pkgs.writeScript "backupPrepareCommand" backup.backupPrepareCommand}
                ''}
                ${lib.optionalString backup.initialize ''
                  ${resticCmd} cat config --no-lock > /dev/null || {
                    status=$?
                    if [ "$status" -eq 10 ]; then
                      ${resticCmd} init
                    else
                      exit "$status"
                    fi
                  }
                ''}
              '';
              doBackup = fileBackup || commandBackup;
              doCleanup = doBackup || backup.backupCleanupCommand != null;
              cleanupCmd = ''
                ${lib.optionalString (backup.backupCleanupCommand != null) ''
                  ${pkgs.writeScript "backupCleanupCommand" backup.backupCleanupCommand}
                ''}
              '';
              pruneCmd = lib.optionals (builtins.length backup.pruneOpts > 0) [
                (resticCmd + " unlock")
                (resticCmd + " forget --prune " + (lib.concatStringsSep " " backup.pruneOpts))
              ];
              checkCmd = lib.optionals backup.runCheck [
                (resticCmd + " check " + (lib.concatStringsSep " " backup.checkOpts))
              ];
              # Helper functions for rclone remotes
              rcloneRemoteName = builtins.elemAt (lib.splitString ":" backup.repository) 1;
              rcloneAttrToOpt = v: "RCLONE_" + lib.toUpper (builtins.replaceStrings [ "-" ] [ "_" ] v);
              rcloneAttrToConf = v: "RCLONE_CONFIG_" + lib.toUpper (rcloneRemoteName + "_" + v);
              toRcloneVal = v: if lib.isBool v then lib.boolToString v else v;
            in      
            lib.nameValuePair "restic-backups-${name}" (
              {
                environment = {
                  RESTIC_PASSWORD_FILE = backup.passwordFile;
                  RESTIC_REPOSITORY = backup.repository;
                }
                // lib.optionalAttrs (backup.repositoryFile != null) {
                  RESTIC_REPOSITORY_FILE = backup.repositoryFile;
                }
                // lib.optionalAttrs (!backup.noCache) {
                  # not %C, because that wouldn't work in the wrapper script
                  RESTIC_CACHE_DIR = "/var/cache/restic-backups-${name}";
                }
                // lib.optionalAttrs (backup.rcloneOptions != null) (
                  lib.mapAttrs' (
                    name: value: lib.nameValuePair (rcloneAttrToOpt name) (toRcloneVal value)
                  ) backup.rcloneOptions
                )
                // lib.optionalAttrs (backup.rcloneConfigFile != null) {
                  RCLONE_CONFIG = backup.rcloneConfigFile;
                }
                // lib.optionalAttrs (backup.rcloneConfig != null) (
                  lib.mapAttrs' (
                    name: value: lib.nameValuePair (rcloneAttrToConf name) (toRcloneVal value)
                  ) backup.rcloneConfig
                )
                // lib.optionalAttrs (backup.progressFps != null) {
                  RESTIC_PROGRESS_FPS = toString backup.progressFps;
                };
                path = with pkgs; [ findutils coreutils openssh ];
                script = builtins.concatStringsSep "\n"
                ([
                  ''
                  #!${pkgs.bash}/bin/bash
                  export $(cat ${backup.environmentFile} | xargs -0)
                  ''
                  ]
                  ++ lib.optionals doInit [ initCmd ]
                  ++ lib.optionals doBackup [
                    "${resticCmd} backup ${
                      lib.concatStringsSep " " (
                        backup.extraBackupArgs
                        ++ lib.optionals fileBackup (excludeFlags ++ [ (builtins.concatStringsSep " " backup.paths) ])
                        ++ lib.optionals commandBackup ([ "--stdin-from-command=true --" ] ++ backup.command)
                      )
                    }"
                  ]
                  ++ pruneCmd
                  ++ checkCmd
                  ++ lib.optionals doCleanup [ cleanupCmd ]);
                serviceConfig = {
                  UserName = backup.user;
                  StartCalendarInterval = backup.timerConfig;
                  ProcessType = "Background";
                  StandardOutPath   = "/var/log/restic-backups-${name}.log";
                  StandardErrorPath = "/var/log/restic-backups-${name}.log";
                };
              }
              )
              ) config.services.restic.backups;

              environment.systemPackages = lib.mapAttrsToList (
                name: backup:
                let
                  extraOptions = lib.concatMapStrings (arg: " -o ${arg}") backup.extraOptions;
                  cacheFlag = lib.optionalString backup.noCache " --no-cache";
                  resticCmd = "${lib.getExe backup.package}${extraOptions}${cacheFlag}";
                in
                pkgs.writeShellScriptBin "restic-${name}" ''
                  set -a  # automatically export variables
                  ${lib.optionalString (backup.environmentFile != null) "source ${backup.environmentFile}"}
                  # set same environment variables as the systemd service
                  ${lib.pipe config.launchd.daemons."restic-backups-${name}".environment [
                    (lib.filterAttrs (n: v: v != null && n != "PATH"))
                    (lib.mapAttrs (_: v: "${v}"))
                    lib.toShellVars
                  ]}
                  exec ${resticCmd} "$@"
                ''
                ) (lib.filterAttrs (_: v: v.createWrapper) config.services.restic.backups);
              };
            };
  };
}

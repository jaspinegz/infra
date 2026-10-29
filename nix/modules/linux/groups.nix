{
  inputs,
  ...
} @args:
let
  inherit (args.config) flake;
  mkGroup = gid: {
    inherit gid;
  };
  groups = {
    # The intention is to make groups across all hosts and guests well
    # defined, so that gids in shared filesystems mean the same thing
    # universally.
    media = mkGroup 3001;
    data  = mkGroup 3002;
  };
in

{
  flake.modules.nixos.unix-groups = flake.lib.nixos.mkAspect (with flake.tags; [ nixos-base ])
    ({
      lib,
      config,
      ...
    }:

    {
      users.groups = groups;
    });

  flake.modules.darwin.unix-groups = flake.lib.darwin.mkAspect (with flake.tags; [ darwin-base ])
    ({
      lib,
      config,
      ...
    }:

    {
      users.groups = groups;
      users.knownGroups = builtins.attrNames groups;
    });
}

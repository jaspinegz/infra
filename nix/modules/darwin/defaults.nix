{
  inputs,
  ...
} @args:
let
  inherit (args.config) flake;
in

{
  flake.modules.darwin.darwin-sane-defaults = flake.lib.darwin.mkAspect (with flake.tags; [ darwin-base ])
    ({
      lib,
      config,
      ...
    }:

    {
      system.defaults.dock.autohide = false;
      system.defaults.dock.show-recents = false;
      system.defaults.dock.persistent-apps = lib.mkDefault [ ];
    });
}

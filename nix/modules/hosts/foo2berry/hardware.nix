{
  inputs,
  ...
} @args:
let
  inherit (args.config) flake;
  hostName = "foo2berry";
in

{
  flake.modules.darwin.foo2berry-hardware = flake.lib.darwin.mkAspect []
    ({
      lib,
      config,
      ...
    }:

    {
      by.host-constants.hostName = hostName;
    });

  flake.modules.home-manager.foo2berry-hardware = flake.lib.home-manager.mkAspect []
    ({
      lib,
      config,
      ...
    }:

    {
      by.host-constants.hostName = hostName;
    });
}

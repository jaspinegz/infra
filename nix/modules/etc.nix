{
  inputs,
  ...
} @args:
let
  inherit (args.config) flake;
in

{
  flake.modules.nixos.___ = flake.lib.nixos.mkAspect (with flake.tags; [ nixos-host ])
    ({
      lib,
      config,
      ...
    }:

    {
      environment.etc."current-flake".source = inputs.self;
    });
}

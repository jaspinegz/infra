{
  inputs,
  lib,
  config,
  ...
}:

let
  lib' = config.flake.lib;
in

with lib;
{
  flake.lib.types.tag = lib.mkOptionType {
    name = "tag";
  };

  flake.tags = {
    darwin-base        = lib'.mkTag "darwin-base";
    darwin-desktop     = lib'.mkTag "darwin-desktop";
    darwin-privileged  = lib'.mkTag "darwin-privileged";
    darwin-workstation = lib'.mkTag "darwin-workstation";
    flake-default      = lib'.mkTag "flake-default";
    hosts              = lib'.mkTag "hosts";
    nixos-base         = lib'.mkTag "nixos-base";
    nixos-desktop      = lib'.mkTag "nixos-desktop";
    nixos-privileged   = lib'.mkTag "nixos-privileged";
    nixos-workstation  = lib'.mkTag "nixos-workstation";
    nixos-host         = lib'.mkTag "nixos-host";
    raspberry-pi       = lib'.mkTag "raspberry-pi";
  };
}

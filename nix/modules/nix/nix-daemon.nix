{
  inputs,
  ...
} @args:
let
  inherit (args.config) flake;
  inherit (args.config.by) keys git-secrets;
in
{
  flake.modules.nixos.nix-defaults = flake.lib.v2.nixos.mkAspect {
    tags = with flake.tags; [ nixos-base ];
    module = {
      nix = {
        settings = {
          substituters = [
            "https://cache.nixos.org/"
          ];
          trusted-public-keys = [
            "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
            "berry-privileged-20260512:bmoVuDlCjUl3iC3pVOzWz0WGtUlDd27FVwICLyQVUrE="
          ];
          experimental-features = [
            "nix-command"
            "flakes"
          ];
        };
        extraOptions = ''
          builders-use-substitutes = true
        '';
        channel.enable = false;
      };
    };
  };

  # Note: it's VERY important that GC is not done by NixOS guests who do not
  # have full ownership of their Nix store. This is not handled correctly and
  # results in stale overlayfs markers.
  flake.modules.nixos.nix-gc = flake.lib.v2.nixos.mkAspect {
    tags = with flake.tags; [ nixos-host ];
    module = {
      nix = {
        optimise = {
          automatic = true;
          dates = [ "02:45" ];
        };
        gc = {
          automatic = true;
          dates = "weekly";
          options = "--delete-older-than 5d";
        };
      };
    };
  };

  flake.modules.darwin.nix-daemon = flake.lib.darwin.mkAspect (with flake.tags; [ darwin-base ])
    (_args:
    
    {
      nix = {
        settings = {
          substituters = [
            "https://cache.nixos.org/"
            "https://nix-community.cachix.org"
            "https://cuda-maintainers.cachix.org"
          ];
          trusted-public-keys = [
            "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
            "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
            "cuda-maintainers.cachix.org-1:0dq3bujKpuEPMCX6U4WylrUDZ9JyUG0VpVZa7CNfq5E="
            "berry-privileged-20260512:bmoVuDlCjUl3iC3pVOzWz0WGtUlDd27FVwICLyQVUrE="
          ];
          experimental-features = [
            "nix-command"
            "flakes"
            "flake-self-attrs"
          ];
        };
        extraOptions = ''
          builders-use-substitutes = true
        '';
        channel.enable = false;
        optimise = {
          automatic = true;
          interval = [{ Hour = 2; Minute = 45; }];
        };
        gc = {
          automatic = true;
          interval = [{ Hour = 3; Minute = 0; Weekday = 7; }];
          options = "--delete-older-than 5d";
        };
      };
    });
}

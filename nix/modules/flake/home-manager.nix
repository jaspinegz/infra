{
  inputs,
  ...
} @args:

let
  inherit (args.config) flake;
in
{
  flake.modules.nixos.home-manager = flake.lib.nixos.mkAspect []
    ({
      lib,
      config,
      _classArgs,
      ...
    }:

    let
      inherit (_classArgs) modules;
      flat = lib.lists.flatten (builtins.map (m: flake.lib.mkModuleTree m [ ]) modules);
      aspects = builtins.filter (a:
	      builtins.isAttrs a &&
	      a ? "_type" &&
	      (a._type == "v1__aspect" || a._type == "v2__aspect")) flat;
      homeManagerAspects = builtins.filter (aspect: aspect.class == "home-manager") aspects;

      cfg = config.by.presets.home-manager;
    in
    builtins.break {
      imports = [
        inputs.home-manager.nixosModules.home-manager
      ];

      options.by.presets.home-manager = {
        user = lib.mkOption {
          type = lib.types.str;
          default = "jaspine";
        };
      };

      config = {
        home-manager.useGlobalPkgs = true;
        home-manager.useUserPackages = true;
        home-manager.backupFileExtension = "bak";
        home-manager.users.${cfg.user} = {
          home.username = "${cfg.user}";
          home.homeDirectory = "/home/${cfg.user}";
          home.stateVersion = lib.mkForce "26.05";
          programs.home-manager.enable = true;
        };
        home-manager.sharedModules = builtins.map (aspect: aspect.module) homeManagerAspects;
      };
    });

  flake.modules.darwin.home-manager = flake.lib.darwin.mkAspect []
    ({
      lib,
      config,
      _classArgs,
      ...
    }:

    let
      inherit (_classArgs) modules;
      flat = lib.lists.flatten (builtins.map (m: flake.lib.mkModuleTree m [ ]) modules);
      aspects = builtins.filter (a:
        builtins.isAttrs a &&
        a ? "_type" &&
        (a._type == "v1__aspect" || a._type == "v2_aspect")) flat;
      homeManagerAspects = builtins.filter (aspect: aspect.class == "home-manager") aspects;

      cfg = config.by.presets.home-manager;
    in
    {
      imports = [
        inputs.home-manager.darwinModules.home-manager
      ];

      options.by.presets.home-manager = {
        user = lib.mkOption {
          type = lib.types.str;
          default = "jaspine";
        };
      };

      config = {
        home-manager.useGlobalPkgs = true;
        home-manager.useUserPackages = true;
        home-manager.backupFileExtension = "bak";
        home-manager.users.${cfg.user} = {
          home.username = "${cfg.user}";
          home.homeDirectory = "/Users/${cfg.user}";
          home.stateVersion = lib.mkForce "26.05";
          programs.home-manager.enable = true;
        };
        home-manager.sharedModules = builtins.map (aspect: aspect.module) homeManagerAspects;
      };
    });
}

{
  inputs,
  lib,
  config,
  ...
}:

let
  lib' = config.flake.lib;
in
{
  flake.lib.v2 = {
    types.aspect = opts:
      let
        evaluated = lib.evalModules {
          modules = [
            {
              options = {
                exports = lib.mkOption {
                  type = lib.types.attrsOf lib.types.raw;
                  default = { };
                  description = "Export these fields to other flake modules.";
                };
                tags = lib.mkOption {
                  type = lib.types.listOf lib'.types.tag;
                  default = [ ];
                  description = "A list of tags to describe this module.";
                };
                class = lib.mkOption {
                  type = lib.types.str;
                  description = "A module class.";
                };
                module = lib.mkOption {
                  type = lib.types.deferredModule;
                  description = "A module definition.";
                };
                extraModules = lib.mkOption {
                  #TODO
                  type = lib.types.listOf lib.types.unspecified;
                  default = [ ];
                };
              };
            }
            opts
          ];
        };
        result = 
          {
            _type = "v2__aspect";
            inherit (evaluated.config) exports tags class module extraModules;
          };
      in
      result;

      generic.mkAspect = opts:
        lib'.v2.types.aspect (opts // { class = "generic"; });
      nixos.mkAspect = opts:
        lib'.v2.types.aspect (opts // { class = "nixos"; });
      darwin.mkAspect = opts:
        lib'.v2.types.aspect (opts // { class = "darwin"; });
      home-manager.mkAspect = opts:
        lib'.v2.types.aspect (opts // { class = "home-manager"; });
      android.mkAspect = opts:
        lib'.v2.types.aspect (opts // { class = "android"; });
    };
}

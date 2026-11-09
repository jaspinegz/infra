{
  inputs,
  lib,
  globals,
  config,
  ...
}:

let
  inherit (config) flake;

  # https://discourse.nixos.org/t/list-compare-diff-or-substraction/62367/5
  subtractLists = a: b: let
    foundIndex = lib.lists.findFirstIndex (x: x == lib.lists.head b) null a;
    length =  builtins.length a;
  in
    if a == [] then [] else
    if b == [] then a else
    if foundIndex == null then
      subtractLists a (lib.lists.tail b)
    else
      subtractLists (lib.lists.sublist 0 foundIndex a ++ lib.lists.sublist (foundIndex + 1) length a) (lib.lists.tail b);
in
{
  # Define options to merge downstream flake lib contributions.
  options.flake.lib = lib.mkOption {
    type = lib.types.lazyAttrsOf (
      lib.types.either
        (lib.types.lazyAttrsOf lib.types.unspecified)
        lib.types.unspecified);
    default = { };
  };

  config.flake.lib = rec {
    mkTag = tagName: {
      _type = "tag";
      name = tagName;
    };

    mkAspect =
      {
        class,
        tags ? [],
      } @args:

      (module: (args // { _type = "v1__aspect"; module = module; }));

    use = useTags: lib.pipe flake.modules [
      (builtins.attrValues)
      (builtins.map builtins.attrValues)
      (lib.lists.flatten)
      (builtins.filter (v: (v ? _type) && (v._type == "v1__aspect" || v._type == "v2__aspect")))
      (builtins.filter (v: builtins.any (t: lib.lists.elem t useTags) v.tags))
    ];

    # helpers for specific classes
    generic.mkAspect =
      tags: (flake.lib.mkAspect { class = "generic"; inherit tags; });
    nixos.mkAspect =
      tags: (flake.lib.mkAspect { class = "nixos"; inherit tags; });
    darwin.mkAspect =
      tags: (flake.lib.mkAspect { class = "darwin"; inherit tags; });
    home-manager.mkAspect =
      tags: (flake.lib.mkAspect { class = "home-manager"; inherit tags; });
    android.mkAspect =
      tags: (flake.lib.mkAspect { class = "android"; inherit tags; });

    mkModuleTree = module: path:
      # Skip duplicates, which would cause infinite recursion
      if builtins.elem module path then
        [ ]
      else
      let 
        path' = [ module ] ++ path;
      in
      # Recurse
      if module ? "_type" && module._type == "v2__aspect" then
        [ module ] ++ (builtins.concatMap (m: mkModuleTree m path') module.extraModules)
      else
        [ module ];

    mkNixOS =
      {
        system,
        modules,
        specialArgs ? { },
      } @args:

      let
        flat = lib.lists.flatten (builtins.map (m: mkModuleTree m [ ]) modules);
        aspects = builtins.filter (a:
          builtins.isAttrs a &&
          a ? "_type" &&
          (a._type == "v1__aspect" || a._type == "v2__aspect")
        ) flat;
        nixosAspects = builtins.filter (a: a.class == "nixos") aspects;
        nixosModules = lib.lists.subtractLists aspects flat;
      in
        inputs.nixpkgs.lib.nixosSystem {
          inherit system;
          modules = lib.lists.unique
            (nixosModules ++ (builtins.map (aspect: aspect.module) nixosAspects));
          specialArgs = specialArgs // { _classArgs = args; };
        };

    mkDarwin =
      {
        system,
        modules,
        specialArgs ? { },
      } @args:

      let
        flat = lib.lists.flatten (builtins.map (m: mkModuleTree m [ ]) modules);
        aspects = builtins.filter (a:
          builtins.isAttrs a &&
          a ? "_type" &&
          (a._type == "v1__aspect" || a._type == "v2__aspect")
        ) flat;
        darwinAspects = builtins.filter (a: a.class == "darwin") aspects;
        darwinModules = lib.lists.subtractLists aspects flat;
      in
        inputs.nix-darwin.lib.darwinSystem {
          inherit system;
          modules = lib.lists.unique
            (darwinModules ++ (builtins.map (aspect: aspect.module) darwinAspects));
          specialArgs = specialArgs // { _classArgs = args; };
        };

    mkAOSP =
      {
        modules,
      } @args:

      let
        flat = lib.lists.flatten (builtins.map (m: mkModuleTree m [ ]) modules);
        aspects = builtins.filter (a:
          builtins.isAttrs a &&
          a ? "_type" &&
          (a._type == "v1__aspect" || a._type == "v2__aspect")
        ) flat;
        androidAspects = builtins.filter (a: a.class == "android") aspects;
        robotnixModules = lib.lists.subtractLists aspects flat;
      in
        inputs.robotnix.lib.robotnixSystem {
          imports = robotnixModules ++ (builtins.map (aspect: aspect.module) androidAspects);
        };
  };
}

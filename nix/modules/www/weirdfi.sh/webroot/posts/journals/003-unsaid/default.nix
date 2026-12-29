{
  inputs,
  ...
} @args:
let
  inherit (args.config) flake;
in

{
  flake.modules.nixos."weirdfi.sh-003-unsaid" = flake.lib.nixos.mkAspect (with flake.tags; [ flake-default ])
    ({
      lib,
      config,
      pkgs,
      ...
    }:

    let
      inherit (pkgs.by.lib) replaceOptionalVars;
      cfg = config.by.www."weirdfi.sh";
      inherit (cfg) templates;
      lib' = cfg.lib;
    in
    {
      config.by.www."weirdfi.sh".pages = [
        rec {
          title = "left_unsaid";
          description = "On the things we don't say";
          date = "2026-12-29";
          slug = "/journals/left-unsaid";
          permalink = null;
          src = lib.pipe ./default.7 [
            (path: replaceOptionalVars path (templates // { inherit title description; }))
            (path: lib'.renderMdoc "index.html" path)
          ];
        }
      ];
    });
}

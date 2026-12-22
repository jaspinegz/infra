{
  inputs,
  ...
} @args:
let
  inherit (args.config) flake;
in

{
  flake.modules.nixos."weirdfi.sh-meta-devlogs" = flake.lib.nixos.mkAspect (with flake.tags; [ flake-default ])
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

      directory = lib'.mkDirectory "/fiction/meta-devlogs";
    in
    {
      config.by.www."weirdfi.sh".pages = [
        rec {
          title = "001_meta_devlogs";
          description = "";
          isIndex = true;
          date = "2026-12-21";
          slug = "/fiction/meta-devlogs";
          permalink = null;
          src = lib.pipe ./default.7 [
            (path: replaceOptionalVars path (templates // { inherit title description directory; }))
            (path: lib'.renderMdoc "index.html" path)
          ];
        }
      ];
    });
}

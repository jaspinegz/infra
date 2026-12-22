{
  inputs,
  ...
} @args:
let
  inherit (args.config) flake;
in

{
  flake.modules.nixos."weirdfi.sh-fiction-001.a-post-ordering" = flake.lib.nixos.mkAspect (with flake.tags; [ flake-default ])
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
          title = "001.a-post_ordering";
          description = "Devlog #20261221 - Post Ordering";
          date = "2026-12-21";
          slug = "/fiction/meta-devlogs/001.a-post-ordering";
          permalink = null;
          src = lib.pipe ./default.7 [
            (path: replaceOptionalVars path (templates // { inherit title description; }))
            (path: lib'.renderMdoc "index.html" path)
          ];
        }
      ];
    });
}

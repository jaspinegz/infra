{
  inputs,
  ...
} @args:
let
  inherit (args.config) flake;
in

{
  flake.modules.nixos."weirdfi.sh-003-on-privilege" = flake.lib.nixos.mkAspect (with flake.tags; [ flake-default ])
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
          title = "003-on-privilege";
          description = "A beginner's guide to utilizing privilege as a socially responsible adult.";
          date = "2026-11-08";
          slug = "/posts/003-on-privilege/";
          permalink = null;
          src = lib.pipe ./default.7 [
            (path: replaceOptionalVars path templates)
            (path: replaceOptionalVars path { inherit title description; })
            (path: lib'.renderMdoc "index.html" path)
          ];
        }
      ];
    });
}

{
  inputs,
  ...
} @args:
let
  inherit (args.config) flake;
in

{
  flake.modules.nixos."weirdfi.sh-songs" = flake.lib.nixos.mkAspect (with flake.tags; [ flake-default ])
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

      directory = lib'.mkDirectory "/songs";
    in
    {
      config.by.www."weirdfi.sh".pages = [
        rec {
          title = "songs";
          description = "";
          isIndex = true;
          date = "2026-10-14";
          slug = "/songs";
          permalink = null;
          src = lib.pipe ./default.7 [
            (path: replaceOptionalVars path (templates // { inherit title description directory; }))
            (path: lib'.renderMdoc "index.html" path)
          ];
        }
      ];
    });
}

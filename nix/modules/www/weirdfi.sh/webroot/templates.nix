{
  inputs,
  ...
} @args:
let
  inherit (args.config) flake;
in

{
  flake.modules.nixos."weirdfi.sh-templates" = flake.lib.nixos.mkAspect (with flake.tags; [ flake-default ])
    ({
      lib,
      config,
      pkgs,
      ...
    }:

    let
      cfg = config.by.www."weirdfi.sh";
      lib' = cfg.lib;
    in
    {
      config.by.www."weirdfi.sh".templates = {
        back = ''
          .Lk / "↩ take me home"
        '';
        back-posts = ''
          .Lk /posts "↩ back to posts"
        '';
        build-time = ''
          .Pp
          The source code for this website is available:
          .Lk https://github.com/jaspinegz/d1/blob/master/nix/modules/www/weirdfi.sh/default.nix link .
          This page was last built declaratively on `@nix-rfc822@`, which might
          be cool if anybody knew what it means.
        '';
        thoughts = ''
          .Pp
          My thoughts are my own and do not represent any current or former
          employer, obviously.
        '';
        header = ''
          .Dd @color-scheme@
          .Dt WEIRDFI.SH 7
          .Os @nix-gitrev@
        '';
      };
    });
}

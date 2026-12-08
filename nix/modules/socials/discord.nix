### Note: this module is obviously against Discord ToS, so if it is "allowed", it
#         is only by the grace of the support team.
{
  inputs,
  lib,
  ...
} @args:
let
  inherit (args.config) flake;
in

{
  flake.modules.nixos.daily-discord-bio-jaspine = flake.lib.nixos.mkAspect []
    ({
      lib,
      config,
      pkgs,
      ...
    }:

    let
      gitrev = inputs.self.shortRev
        or inputs.self.dirtyShortRev
        or inputs.self.lastModified
        or "unknown";
    in
    {
      config.by.socials.discord = {
        enable = true;
        bio.script = pkgs.writeShellScript "bio.sh" ''
          #!/${pkgs.bash}/bin/bash
          DAYS=$(( (`date -d "00:00" +%s` - `date -d 20001221 +%s`) / (24*3600) ))

          echo "plant-based computer enthusiast (v$DAYS)"
          echo ""
          echo "100% grass-fed organic & free-range produce"
          echo ""
          echo "Usage: jasper [OPTIONS]"
          echo ""
          echo "Options:"
          echo "  -W, --website   My personal website, where I overshare on the internet."
          echo "    https://weirdfi.sh"
          echo "  -C, --code   Self-hosted code repository for myself and friends."
          echo "    https://git.weirdfi.sh"
        '';
      };
    });

  flake.modules.nixos.daily-discord-bio = flake.lib.nixos.mkAspect []
    ({
      lib,
      config,
      pkgs,
      ...
    }:

    let
      cfg = config.by.socials.discord;
    in
    {
      options.by.socials.discord = {
        enable = lib.mkEnableOption "Enable automatic Discord bio management";
        bio = {
          script = lib.mkOption {
            description = "Shell script to execute to generate a bio.";
            type = lib.types.nullOr lib.types.path;
            default = null;
          };
        };
        timerConfig = lib.mkOption {
          type = lib.types.attrs;
          default = {
            OnCalendar = "*-*-* 06:00:00";
            Persistent = true;
          };
        };
      };

      config = lib.mkIf (cfg.enable) {
        age.secrets.discord-user-token.file = "${inputs.agenix-secrets}/agenix/socials/discord-user-token.age";

        systemd.services.daily-discord-bio =
          let
            tokenFile = config.age.secrets.discord-user-token.path; 
            userAgent = ''
              Custom (shell script to update my personal account bio; pls no ban; E: abuse@curz.sh; KTHXBYE)'';
          in
          {
            enable = true;
            path = with pkgs; [ coreutils ];
            serviceConfig = {
              ExecStart = pkgs.writeScript "daily-discord-bio.sh" ''
                #!${pkgs.bash}/bin/bash
                BIO="$(${pkgs.bash}/bin/bash ${cfg.bio.script})"
                if (( $(cat "$BIO" | wc -c) > 300 )); then
                  echo "E: bio is too many characters!"
                  exit 1
                fi
                ${pkgs.curl}/bin/curl -v 'https://discord.com/api/v9/users/%40me/profile' \
                  --compressed \
                  -X PATCH \
                  -H "Authorization: $(cat ${tokenFile})" \
                  -H "Content-Type: application/json" \
                  -H "User-Agent: ${userAgent}" \
                  --data-binary "$(${pkgs.jq}/bin/jq -n --arg bio "$BIO" '{bio: $bio}')"
              '';
            };
          };

          systemd.timers.daily-discord-bio = {
            enable = true;
            wantedBy = [ "timers.target" ];
            inherit (cfg) timerConfig;
          };
      };
    });
}

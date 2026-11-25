{
  inputs,
  ...
} @args:
let
  inherit (args.config) flake;
  inherit (args.config.by) git-secrets;
in

{
  flake.modules.home-manager.waybar = flake.lib.home-manager.mkAspect []
    ({
      lib,
      config,
      pkgs,
      ...
    }:

    let
      inherit (config.by) host-constants;

      formatter = pkgs.formats.toml { };

      i3status-rust-config = (formatter.generate "config.toml" {
        icons_format = "{icon}";
        theme = {
          theme = "native";
          overrides = {
            idle_fg = "#ebdbb2";
            info_fg = "#458588";
            good_fg = "#8ec07c";
            warning_fg = "#fabd2f";
            critical_fg = "#fb4934";
          };
        };
        icons = {
          icons = "awesome4";
        };
        block = [
          {
            block = "custom";
            json = true;
            shell = "bash";
            cycle = [
              ''
                echo '{"icon": "net_wired", "text": "(WAN) <hidden>"}'
              ''
              ''
                IP=$(curl 'https://api.ipify.org')
                echo '{"icon": "net_wired", "text": "(WAN) '$IP'"}'
              ''
            ];
            interval = 3600;
            format = " $icon $text ";
          }
          rec {
            block = "net";
            device = host-constants.hardware.interfaces.ethernet;
            format     = " $icon (${device}) $ip [^icon_net_down $speed_down ^icon_net_up $speed_up ] ";
            format_alt = " $icon (${device}) $ipv6 [^icon_net_down $speed_down ^icon_net_up $speed_up ] ";
          }
          rec {
            block = "net";
            device = "tailscale0";
            format     = " $icon (${device}) $ip ";
            format_alt = " $icon (${device}) $ipv6 ";
          }
          {
            block = "custom";
            json = true;
            shell = "bash";
            format = " $icon (VPN) $text ";
            cycle =
              let
                mkScript = var: ''
                  RESULT=$(tailscale exit-node list)
                  if echo "$RESULT" | grep -q selected; then
                    COUNTRY=$(echo "$RESULT" | awk '/selected/ { print $3; }')
                    HOSTNAME=$(echo "$RESULT" | awk '/selected/ { print $2; }')
                    IP=$(echo "$RESULT" | awk '/selected/ { print $1; }')
                    echo '{"icon": "net_vpn", "state": "Idle", "text": "'${var}'"}'
                  else
                    echo '{"icon": "net_vpn", "state": "Warning", "text": "Disconnected"}'
                  fi
                ''; 
              in
              [
                (mkScript "$HOSTNAME")
                (mkScript "$COUNTRY")
                (mkScript "$IP")
              ];
            click = [
              {
                button = "right";
                sync = true;
                update = true;
                cmd = ''
                  RESULT=$(tailscale exit-node list)
                  if echo "$RESULT" | grep -q selected; then
                    # Switch off
                    tailscale set --exit-node=
                  else
                    # Switch on
                    tailscale set --exit-node=${git-secrets.blueberry.vpn.default}
                  fi
                '';
              }
            ];
          }
          {
            block = "cpu";
            format = " CPU $utilization ";
            interval = 0.5;
            info_cpu     = 95;
            warning_cpu  = 95;
            critical_cpu = 95;
          }
          {
            block = "memory";
            format = " MEM $mem_used_percents ";
            interval = 0.5;
          }
          {
            block = "memory";
            format = " SWAP $swap_used ";
            interval = 0.5;
          }
        ];
      });
      i3bar-river-config = (formatter.generate "config.toml" {
        command = "i3status-rs ${i3status-rust-config}";
        font = "Hack";
        height = 16;
      });
    in
    {
      home.packages = with pkgs; [ i3bar-river i3status-rust ];

      systemd.user.services.i3bar-river = {
        Unit = {
          Description = "A Wayland-compatible i3bar implementation.";
          After = [ config.wayland.systemd.target ];
          PartOf = [ config.wayland.systemd.target ];
          ConditionEnvironment = "WAYLAND_DISPLAY";
        };

        Service = {
          ExecStart = "${pkgs.i3bar-river}/bin/i3bar-river --config ${i3bar-river-config}";
        };
      };
    });
  }

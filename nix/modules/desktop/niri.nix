{
  inputs,
  config,
  ...
}:

let
  inherit (config) flake;
in
{
  flake.modules.home-manager.niri = flake.lib.home-manager.mkAspect []
    ({
      lib,
      config,
      pkgs,
      ...
    }:

    let
      browser = "firefox";
      file-explorer = "nautilus";
      bluetooth-manager = "blueman-manager";
      sound-manager = "pavucontrol";
      terminal = "alacritty";
      app-launcher = "fuzzel";
      
      inherit (config.by) host-constants;
    in
    {
      imports = [
        inputs.niri.homeModules.niri
      ];

      home.packages = with pkgs; [
        alacritty
        awww
        blueman
        fuzzel
        libnotify
        nautilus
        nfsm
        nfsm-cli
        pavucontrol
        qiv
        wlsunset
        xwayland-satellite
        #bar
        i3status-rust
        i3bar-river
      ];

      programs.niri.enable = true;
      programs.niri.package = pkgs.niri;

      programs.niri.settings.binds = {
        # application shortcuts
        "Mod+B".action.spawn = browser;
        "Mod+E".action.spawn = file-explorer;
        "Mod+Shift+B".action.spawn = bluetooth-manager;
        "Mod+Shift+P".action.spawn = sound-manager;
        "Mod+Return".action.spawn = terminal;
        "Mod+D".action.spawn = app-launcher;

        # desk
        "Mod+Insert".action.spawn = ["keylight" "--color" "-33"];
        "Mod+Delete".action.spawn = ["keylight" "--color" "+33"];
        "Mod+Page_Down".action.spawn = ["keylight" "--brightness" "-10"];
        "Mod+Page_Up".action.spawn = ["keylight" "--brightness" "+10"];

        # actions
        "Mod+Ctrl+WheelScrollDown" = {
          action.focus-workspace-down = {};
          cooldown-ms = 300;
        };
        "Mod+Ctrl+WheelScrollUp" = {
          action.focus-workspace-up = {};
          cooldown-ms = 300;
        };
        "Mod+WheelScrollDown" = {
          action.focus-column-right = {};
          cooldown-ms = 50;
        };
        "Mod+WheelScrollUp" = {
          action.focus-column-left = {};
          cooldown-ms = 50;
        };
        "Mod+BracketLeft".action.consume-or-expel-window-left = {};
        "Mod+BracketRight".action.consume-or-expel-window-right = {};
        "Mod+W".action.switch-preset-column-width = {};
        "Mod+W".cooldown-ms = 300;
        "Mod+F".action.maximize-column = {};
        "Mod+Shift+F".action.spawn = "nfsm-cli"; # Niri fullscreen manager
        "Mod+Ctrl+F".action.expand-column-to-available-width = {};
        "Mod+Shift+S".action.screenshot = {};
        "Mod+Shift+E".action.quit = {};
        "Mod+Shift+Q".action.close-window = {};
        "Mod+Equal".action.switch-preset-column-width = {};
        "Mod+Space" = lib.mkForce { action.toggle-window-floating = {}; };
      };

      programs.niri.settings.spawn-at-startup = [
        { argv = ["i3bar-river"]; }
        { argv = ["nfsm"]; }
        { argv = ["awww-daemon"]; }
        { argv = ["way-displays"]; }
        { argv = ["wlsunset"]; }
        { argv = ["xwayland-satellite"]; }
      ];

      programs.niri.settings.prefer-no-csd = true;

      programs.niri.settings.layout.gaps = 8;
      programs.niri.settings.layout.struts = {
        left   = 4;
        right  = 4;
        top    = 4;
        bottom = 4;
      };
      programs.niri.settings.layout.preset-column-widths = [
        { proportion = 1. / 3.; }
        { proportion = 1. / 2.; }
      ];
      programs.niri.settings.layout.default-column-width = { proportion = 1. / 2.; };
      programs.niri.settings.layout.border.enable = false;

      programs.niri.settings.input.warp-mouse-to-focus = { mode = "center-xy-always"; };
      programs.niri.settings.input.focus-follows-mouse.enable = true;
      programs.niri.settings.input.focus-follows-mouse.max-scroll-amount = "0%";
      programs.niri.settings.input.keyboard.xkb.layout = "gb";
      programs.niri.settings.input.keyboard.repeat-delay = 225;
      programs.niri.settings.input.keyboard.repeat-rate = 20;
      programs.niri.settings.input.mouse.accel-speed = -1;

      programs.niri.settings.window-rules = [
        {
          matches = [{ app-id = "Alacritty"; }];
          opacity = 0.95;
        }
      ];

      home.file.".config/i3bar-river/config.toml".source =
        let
          toml = pkgs.formats.toml { };
          settings = {
            command = "i3status-rs";
            font = "Maple Mono";
            height = 20;
          };
        in
          toml.generate "config.toml" settings;

      home.file.".config/i3status-rust/config.toml".source =
        let
          toml = pkgs.formats.toml { };
          settings = {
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
                block = "net";
                device = host-constants.hardware.interfaces.ethernet;
                format = " $icon $ip ";
              }
              {
                block = "net";
                device = "tailscale0";
                format = " $icon $ip ";
              }
              {
                block = "vpn";
                driver = "tailscale";
                interval = 10;
                format_connected = "VPN: $icon ";
                format_disconnected = "VPN: $icon ";
                format_connecting = "VPN: $icon ";
                state_connected = "good";
                state_disconnected = "warning";
              }
              {
                block = "cpu";
                interval = 1;
                info_cpu = 20;
                critical_cpu = 95;
                format = " CPU $utilization ";
              }
              {
                block = "memory";
                format = " MEM $mem_total_used_percents.eng(w:2) ";
                format_alt = " MEM $swap_used_percents.eng(w:2) ";
              }
              {
                block = "disk_space";
                path = "/";
                info_type = "available";
                alert_unit = "GB";
                interval = 20;
                alert = 10.0;
                format = " $icon  root: $available.eng(w:2) / $total.eng(w:2) ";
              }
              {
                block = "sound";
                click = [
                  {
                    button = "left";
                    cmd = "pavucontrol";
                  }
                ];
                format = " $icon  $volume ";
              }
              {
                block = "time";
                interval = 1;
                format = " $timestamp.datetime(f:'%a %d/%m %R') ";
              }
            ];
          };
        in
          toml.generate "config.toml" settings;
    });
}

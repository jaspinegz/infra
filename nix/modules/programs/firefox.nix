{
  inputs,
  lib,
  ...
} @args:

let
  inherit (args.config) flake;

  mkFirefox = system: pkgs: {
    programs.firefox = {
      enable = true;
      package = lib.mkIf (system == "aarch64-darwin") null;

      # https://github.com/jwiegley/nix-config/blob/3923dcd280f7c34175fbf434e9b6aafb8f627ff6/config/firefox.nix#L4
      policies = {
        AppAutoUpdate = false;
        BackgroundAppUpdate = false;

        DisableBuiltinPDFViewer = false;
        DisableFirefoxStudies = true;
        DisableFirefoxAccounts = false;
        DisableFirefoxScreenshots = true;
        DisableForgetButton = true;
        DisableMasterPasswordCreation = true;
        DisableProfileImport = true;
        DisableProfileRefresh = true;
        DisableSetDesktopBackground = true;
        DisplayMenuBar = "default-off";
        DisplayBookmarksToolbar = "default-off";
        DisablePocket = true;
        DisableTelemetry = true;
        DisableFormHistory = true;
        DisablePasswordReveal = true;
        DontCheckDefaultBrowser = true;

        OfferToSaveLogins = false;
        EnableTrackingProtection = {
          Value =  true;
          Locked = true;
          Cryptomining = true;
          Fingerprinting = true;
          EmailTracking = true;
        };
        DefaultDownloadDirectory = "\${home}/Downloads";
        OverrideFirstRunPage = "";
        OverridePostUpdatePage = "";
        ExtensionUpdate = false;
        SearchBar = "unified";

        FirefoxSuggest = {
          WebSuggestions = false;
          SponsoredSuggestions = false;
          ImproveSuggest = false;
          Locked = true;
        };

        #Handlers = {
        #  mimeTypes."application/pdf".action = "saveToDisk";
        #};
        PasswordManagerEnabled = false;
        PromptForDownloadLocation = false;

        SanitizeOnShutdown = {
          Cache = true;
          Downloads = true;
          FormData = true;
          Locked = true;
          OfflineApps = true;

          Cookies = false;
          History = false;
          Sessions = false;
          SiteSettings = false;
        };

        SearchEngines = {
          PreventInstalls = true;
          Add = [
            {
              Name = "Kagi";
              URLTemplate = "https://kagi.com/search?q={searchTerms}";
              Method = "GET";
              IconURL = "https://kagi.com/asset/405c65f/favicon-32x32.png?v=49886a9a8f55fd41f83a89558e334f673f9e25cf";
              Description = "Kagi Search";
            }
          ];
          Remove = [ "Google" "Bing"];
          Default = "Kagi";
        };
        SearchSuggestEnabled = false;
      };

      profiles.default = {
        id = 0;
        isDefault = true;
        extraConfig = ''
          # These two are required for the extensions mentioned below to be
          # enabled.
          user_pref("extensions.autoDisableScopes", 0);
          user_pref("extensions.enabledScopes", 15);
        '';

        #userChrome = ''
        #  @import url('${pkgs.by.firefox-csshacks}/chrome/hide_tabs_toolbar.css');
        #'';

        extensions = {
          force = true;
          packages = with pkgs.nur.repos.rycee.firefox-addons; [
            ublock-origin
            bitwarden
            clearurls
            containerise
            istilldontcareaboutcookies
            privacy-badger
          ];
        };

        settings = {
          # Enable userChrome.css
          "toolkit.legacyUserProfileCustomizations.stylesheets" = true;
          # Enable vertical tabs
          "sidebar.verticalTabs" = true;

          "browser.uiCustomization.state" =
            let
              bitwarden = "_446900e4-71c2-419f-a6a7-df9c091e268b_-browser-action";
              privacy-badger = "jid1-mnnxcxisbpnsxq_jetpack-browser-action";
              ublock-origin = "ublock0_raymondhill_net-browser-action";
              view-image = "_287dcf75-bec6-4eec-b4f6-71948a2eea29_-browser-action";
              wappalyzer = "wappalyzer_crunchlabz_com-browser-action";
            in
            {
              "placements" = {
                "widget-overflow-fixed-list" = [ ];
                "nav-bar" = [
                  "back-button"
                  "forward-button"
                  "stop-reload-button"
                  "urlbar-container"
                  "downloads-button"
                  bitwarden
                ];
                "toolbar-menubar" = [ "menubar-items" ];
                "TabsToolbar" = [
                  "tabbrowser-tabs"
                  "alltabs-button"
                ];
                "PersonalToolbar" = [ "personal-bookmarks" ];
              };
              "seen" = [
                bitwarden
                privacy-badger
                ublock-origin
                "developer-button"
              ];
              "dirtyAreaCache" = [
                "nav-bar"
                "toolbar-menubar"
                "TabsToolbar"
                "PersonalToolbar"
              ];

              "currentVersion" = 18;
              "newElementCount" = 0;
            };
        };
      };
    };
  };
in
{
  flake.modules.home-manager.firefox = flake.lib.home-manager.mkAspect (with flake.tags; [ nixos-desktop darwin-desktop])
  ({
    lib,
    config,
    pkgs,
    ...
  }:

  {
    config = mkFirefox pkgs.system pkgs;
  });
}

{
  description = "NixOS configuration as a flake";

  inputs = {
    agenix.inputs.nixpkgs.follows = "nixpkgs";
    agenix.url = "github:ryantm/agenix";
    #awww.url = "git+https://codeberg.org/LGFae/awww";
    deploy-rs.inputs.nixpkgs.follows = "nixpkgs";
    deploy-rs.url = "github:jaspinegz/deploy-rs/dcurgz/add-skip-offline";
    dgop.inputs.nixpkgs.follows = "nixpkgs";
    dgop.url = "github:AvengeMedia/dgop";
    disko.inputs.nixpkgs.follows = "nixpkgs";
    disko.url = "github:nix-community/disko/latest";
    flake-compat.flake = false;
    flake-compat.url = "github:NixOS/flake-compat";
    isd.url = "github:kainctl/isd"; # systemd tui
    maccel.url = "github:Gnarus-G/maccel"; # mouse acceleration kernel driver
    microvm.inputs.nixpkgs.follows = "nixpkgs";
    microvm.url = "github:astro/microvm.nix";
    naersk.inputs.nixpkgs.follows = "nixpkgs";
    naersk.url = "github:nix-community/naersk";
    nfsm.inputs.nixpkgs.follows = "nixpkgs";
    nfsm.url = "github:gvolpe/nfsm?rev=211eb44e77ce0b6e10f32b15f78f8aee5340fcbd"; # https://github.com/gvolpe/nfsm/pull/3/changes/211eb44e77ce0b6e10f32b15f78f8aee5340fcbd
    #TODO:use epireyn fork while sodiboo is busy
    niri.inputs.nixpkgs.follows = "nixpkgs";
    niri.url = "github:epireyn/niri-flake";
    nix-flatpak.url = "github:gmodena/nix-flatpak/?ref=latest";
    nix-homebrew.url = "github:zhaofengli/nix-homebrew";
    nix-minecraft.url = "github:Infinidoge/nix-minecraft";
    nix-rosetta-builder.inputs.nixpkgs.follows = "nixpkgs";
    nix-rosetta-builder.url = "github:cpick/nix-rosetta-builder";
    nix-std.url = "github:chessai/nix-std";
    nixgl.url = "github:nix-community/nixGL";
    nixos-raspberrypi.url = "github:nvmd/nixos-raspberrypi/main";
    nixpkgs.url = "github:NixOS/nixpkgs/26.05";
    nurpkgs.inputs.nixpkgs.follows = "nixpkgs";
    nurpkgs.url = "github:nix-community/NUR"; # Nix user repository
    robotnix.url = "github:mio-19/robotnix/gos17";
    stylix.inputs.nixpkgs.follows = "nixpkgs";
    stylix.url = "github:nix-community/stylix";
    sunsetr.inputs.nixpkgs.follows = "nixpkgs";
    sunsetr.url = "github:jaspinegz/sunsetr";

    mac-style-plymouth.inputs.nixpkgs.follows = "nixpkgs";
    mac-style-plymouth.url = "path:./vendor/s4rchiso-plymouth-theme";

    nixos-splash-plymouth = {
      url = "github:Nimrodium/nixos-plymouth-theme";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # On macOS, you should use either the `nixpkgs-unstable` or
    # `nixpkgs-YY.MM-darwin` branches of Nixpkgs. These correspond to
    # the `master` and `nix-darwin-YY.MM` branches of nix-darwin,
    # respectively. Check <https://status.nixos.org/> for the currently
    # supported Nixpkgs releases.
    nix-darwin.inputs.nixpkgs.follows = "nixpkgs";
    nix-darwin.url = "github:nix-darwin/nix-darwin/nix-darwin-26.05";
    nixpkgs-darwin.url = "github:nixos/nixpkgs/nixpkgs-26.05-darwin";

    home-manager.inputs.nixpkgs.follows = "nixpkgs";
    home-manager.url = "github:nix-community/home-manager/release-26.05";

    nixpkgs-immich.url    = "github:nixos/nixpkgs?rev=0bb2eedc20e4739f29e8045034f2828ad7054f8f";
    nixpkgs-ollama.url    = "github:nixos/nixpkgs?rev=9d29d5f667d7467f98efc31881e824fa586c927e";
    nixpkgs-tailscale.url = "github:nixos/nixpkgs?rev=7aaa00e7cc9be6c316cb5f6617bd740dd435c59d";
    nixpkgs-aseprite.url  = "github:nixos/nixpkgs?rev=49a4bd0573c376468dd7996ddb6f9fa31d8c4d97";

    nixpkgs-trilium.url   = "github:nixos/nixpkgs?rev=19cfded70b91ca0981373973c5b1efffdd4d6647";
    nixpkgs-nvidia.url    = "github:nixos/nixpkgs?rev=619c39f6eac5d1ed6b8f073a9414baf7034b2356";
    nixpkgs-unstable.url  = "github:nixos/nixpkgs/nixos-unstable";

    # friends
    keys-natter = { url = "https://github.com/Naterjack.keys"; flake = false; };
    keys-citrus = { url = "https://github.com/citrus-tree.keys"; flake = false; };
    keys-raka = { url = "https://github.com/raka-gunarto.keys"; flake = false; };

    ## local flakes
    agenix-secrets.url = "path:./agenix-secrets";
    neoforge-1-21-1.inputs.nixpkgs.follows = "nixpkgs";
    neoforge-1-21-1.url = "path:./vendor/neoforge-1-21-1";
    nix-time.url = "path:./vendor/flockenzeit";
    weirdfish-server.inputs.nixpkgs.follows = "nixpkgs";
    weirdfish-server.url = "path:./vendor/weirdfish-server";

    ## my projects
    keylight.url = "git+https://git.weirdfi.sh/jaspine/keylight.git";
    mandoc-forked.url = "git+https://git.weirdfi.sh/jaspine/mandoc.git";

    ## forks
    vmnet-helper.url = "git+https://git.weirdfi.sh/jaspine/vmnet-helper.git";
    vmnet-broker.url = "git+https://git.weirdfi.sh/jaspine/vmnet-broker.git";

    import-tree.url = "github:vic/import-tree";
    flake-parts.url = "github:hercules-ci/flake-parts";
  };

  outputs = inputs:
    let
      inherit (inputs.nixpkgs) lib;
      globals = {
        FLAKE_ROOT = ./.;
      };
      systems = [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" ];
      mkNixpkgs = nixpkgs': system: (import nixpkgs' {
        inherit system;
        config.allowUnfree = true;
        config.nvidia.acceptLicense = true;
        config.android_sdk.accept_license = true;
            # bitwarden-desktop https://github.com/NixOS/nixpkgs/issues/526914
            config.permittedInsecurePackages = [
              "electron-39.8.10"
            ];
            overlays = import ./overlays {
              inherit inputs globals;
              inherit (inputs.nixpkgs) lib;
            } ++
            [
              inputs.nurpkgs.overlays.default
              inputs.nix-minecraft.overlay
            ];
          });
      prebuiltPackages =
        lib.genAttrs systems (system: mkNixpkgs inputs.nixpkgs system);
      prebuiltPackageBranches =
        let
          branches = {
            nixpkgs-stable = inputs.nixpkgs;
            inherit (inputs)
              nixpkgs-darwin
              nixpkgs-immich
              nixpkgs-ollama
              nixpkgs-tailscale
              nixpkgs-aesprite
              nixpkgs-trilium
              nixpkgs-nvidia
              nixpkgs-vesktop
              nixpkgs-unstable
              ;
          };
        in
          (builtins.mapAttrs (k: nixpkgs': 
            lib.genAttrs systems (system: mkNixpkgs nixpkgs' system)) branches);
    in
    inputs.flake-parts.lib.mkFlake
      {
        inherit inputs;
        specialArgs = {
          inherit
            globals
            mkNixpkgs
            prebuiltPackages
            prebuiltPackageBranches
            ;
        };
      }
      {
        inherit systems;
        imports = (inputs.import-tree.withLib lib).leaves ./modules;

        perSystem = { system, ... }:
          let
            pkgs = prebuiltPackages.${system};
          in
          {
            packages.weirdfish-server = pkgs.by.weirdfish-server;
            packages.neoforge-1-21-1  = pkgs.by.neoforge-1-21-1;
          };
      };
}

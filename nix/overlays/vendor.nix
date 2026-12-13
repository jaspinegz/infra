{
  inputs,
  globals,
  ...
} @args:

let
  inherit (globals) FLAKE_ROOT;

  vendor = "${FLAKE_ROOT}/vendor";
in
_final: prev: {
  external = {
    claude-code-acp =  prev.callPackage "${vendor}/claude-code-acp" { };
    firefox-csshacks = prev.callPackage "${vendor}/firefox-csshacks" { };
    flockenzeit =      prev.callPackage "${vendor}/flockenzeit" { };
    vmnet-helper =     prev.callPackage "${vendor}/vmnet/vmnet-helper" { };
    vmnet-broker =     prev.callPackage "${vendor}/vmnet/vmnet-broker" { };
  };

  by = prev.by // {
    # Minecraft
    magma-1-21-1 =      prev.callPackage "${vendor}/magma-1-21-1" { };
    # Modpacks
    modpack-leedlemon = prev.callPackage "${vendor}/modpack-leedlemon" { };
    modpack-slime =     prev.callPackage "${vendor}/modpack-slime" { };
    # My projects
    keylight =          inputs.keylight.packages.${prev.system}.default;
    mandoc-fork =       inputs.mandoc-forked.packages.${prev.system}.default;
  
    # Inputs
    neoforge-1-21-1 =  inputs.neoforge-1-21-1.packages.${prev.system}.default;
    weirdfish-server = inputs.weirdfish-server.packages.${prev.system}.default;

    #bin-nix' = import ../bin args;

    # Local bin scripts
    bin' = prev.stdenv.mkDerivation {
      name = "local-scripts";
      src = "${FLAKE_ROOT}/bin";
      installPhase = ''
        mkdir -p $out/bin
        find . -maxdepth 2 \( -type f -o -type l \) -executable \
          -exec cp -pL {} $out/bin \;
      '';
      meta = with prev.lib; {
        description = "Local utility scripts";
        platforms = platforms.all;
      };
    };
  };
}

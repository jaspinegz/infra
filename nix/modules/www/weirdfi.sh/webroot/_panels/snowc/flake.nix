{
  inputs = {
    self.submodules = true;
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils }: flake-utils.lib.eachDefaultSystem (system:
    let
      pkgs = nixpkgs.legacyPackages.${system};
      package = pkgs.callPackage ./package.nix { target = "index.html"; };
      shaders = pkgs.callPackage ./shaders { };
    in
    {
      packages.default = package;
      packages.snowc = package;

      devShell = pkgs.mkShell rec {
        inherit (package) nativeBuildInputs buildInputs;
      };
    });
}

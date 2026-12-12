# vim: sw=2:smarttab
let
  nixpkgs = fetchTarball "https://github.com/NixOS/nixpkgs/tarball/nixos-26.05";
  pkgs = import nixpkgs { };
in
pkgs.mkShellNoCC {
  packages = with pkgs; [ 
    # Repository
    nix git git-crypt openssh gnupg pinentry-curses expect
    # Terminal
    ripgrep bat
  ];
}

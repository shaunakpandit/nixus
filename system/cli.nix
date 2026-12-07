# Command-line tools for every host, NixOS and macOS alike (environment.systemPackages exists in both).
{ pkgs, ... }:
{
  environment.systemPackages = with pkgs; [
    fd
    bc
    git-ignore
    curl
    go
    comma
    lua
    luarocks
    cargo
    bat
    fzf
    ripgrep
    unzip
    dig
    tree-sitter
    mysql84
  ];
}

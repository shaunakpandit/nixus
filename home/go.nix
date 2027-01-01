# Go debugging and linting. The toolchain is on every host (system/cli.nix), and gopls and the
# formatters come with Neovim (home/nvim/default.nix).
{ pkgs, ... }:
{
  home.packages = with pkgs; [
    delve
    golangci-lint
  ];
}

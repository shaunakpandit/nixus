{ pkgs, ... }:
let
  # Global default; pin per-project versions with devenv's languages.php.version
  php = pkgs.php85.buildEnv {
    extensions = { enabled, all }: enabled ++ [ all.redis ];
    # `localhost` means the socket to mysqlnd; system/darwin/mysql.nix puts it in /tmp, not Linux's /run/mysqld.
    extraConfig = ''
      pdo_mysql.default_socket = /tmp/mysql.sock
      mysqli.default_socket = /tmp/mysql.sock
    '';
  };
  dotnet = pkgs.dotnetCorePackages.sdk_10_0;
in
{
  home.packages = with pkgs; [
    php
    php.packages.composer
    nodejs_24
    typescript
    dotnet
  ];

  programs.nvf.settings.vim = {
    lsp.servers.roslyn_ls = { };
    extraPackages = [ pkgs.roslyn-ls ];
  };

  home.sessionVariables.DOTNET_ROOT = "${dotnet}/share/dotnet";

  # The sandbox refuses localhost connections without this, so Claude can't reach dev servers (:8000).
  programs.claude-code.settings.sandbox.network.allowLocalBinding = true;
}

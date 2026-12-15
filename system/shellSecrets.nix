# Exports sops secrets as environment variables in every zsh, for scripts and Claude Code sessions
# that call the local Plex and *arr APIs. The host's sops file needs each secret named below.
{ config, lib, ... }:
let
  variables = {
    PLEX_TOKEN = "plex_token";
    ARR_USERNAME = "arr_username";
    ARR_PASSWORD = "arr_password";
    IPTV_USERNAME = "iptv_username";
    IPTV_PASSWORD = "iptv_password";
    IPTV_URL = "iptv_url";
  };
in
{
  imports = [ ./sops.nix ];

  sops.secrets = lib.mapAttrs' (
    _: secret: lib.nameValuePair secret { owner = config.var.username; }
  ) variables;

  # .zshenv, so non-interactive shells (Claude Code's Bash tool) get them too; read at shell start, never stored.
  home-manager.users.${config.var.username}.programs.zsh.sessionVariables = lib.mapAttrs (
    _: secret: "$(< ${config.sops.secrets.${secret}.path})"
  ) variables;
}

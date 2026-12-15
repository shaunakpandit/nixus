# cliamp (home/shell/cliamp.nix) with its Plex token from sops. The host's sops file needs plex_token.
{ config, ... }:
{
  imports = [ ./sops.nix ];

  sops.secrets.plex_token.owner = config.var.username;

  home-manager.users.${config.var.username}.imports = [ ../home/shell/cliamp.nix ];
}

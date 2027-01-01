# OpenRouter API key, decrypted to ~/.config/openrouter/api_key. The host's sops file needs openrouter_api_key.
{ config, ... }:
{
  imports = [ ./sops.nix ];

  sops.secrets.openrouter_api_key = {
    owner = config.var.username;
    path = "/home/${config.var.username}/.config/openrouter/api_key";
  };
}

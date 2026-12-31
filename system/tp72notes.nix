# Files voice notes from a TP-7 recorder into the notes repo when it is plugged in: transcripts, tasks and links between notes.
# The package, service and udev rules come from github.com/shaunakpandit/tp72notes; watch a run with `journalctl -fu tp72notes`.
#
# The host's sops file needs openrouter_api_key.
# Pushing notes uses ~/.ssh/id_ed25519, which must work without a passphrase.
{ config, ... }:
let
  # Fetched during evaluation because it provides a module, which a package source can't.
  src = builtins.fetchTarball {
    url = "https://github.com/shaunakpandit/tp72notes/archive/f45d91fb688ddd8ec3565672751db0f6e3387651.tar.gz";
    sha256 = "1s122jn5s356y2x7qg1c6c2fisnxicmyz2rdafgbidy4gcldliyh";
  };
in
{
  imports = [
    ./sops.nix
    "${src}/nix/module.nix"
  ];

  # Linked to where tp72notes looks for it.
  sops.secrets.openrouter_api_key = {
    owner = config.var.username;
    path = "/home/${config.var.username}/.config/openrouter/api_key";
  };

  services.tp72notes = {
    enable = true;
    user = config.var.username;
  };
}

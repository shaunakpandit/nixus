# Files voice notes from a TP-7 recorder into the notes repo when it is plugged in: transcripts, tasks and links between notes.
# The package, service and udev rules come from github.com/shaunakpandit/tp72notes; watch a run with `journalctl -fu tp72notes`.
#
# One-time setup, as var.username: put an OpenRouter key in ~/.config/openrouter/api_key (chmod 600).
# Pushing notes uses ~/.ssh/id_ed25519, which must work without a passphrase.
{ config, ... }:
let
  # Fetched during evaluation because it provides a module, which a package source can't.
  src = builtins.fetchTarball {
    url = "https://github.com/shaunakpandit/tp72notes/archive/1e2e0e528c4611d84416f0a513c82a453c450e5f.tar.gz";
    sha256 = "1gkm4md6znwv9bvsjzhrqv81jnsmhnjp4npyfxira5xgiha7453w";
  };
in
{
  imports = [ "${src}/nix/module.nix" ];

  services.tp72notes = {
    enable = true;
    user = config.var.username;
  };
}

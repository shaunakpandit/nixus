# Files voice notes from a TP-7 recorder into the notes repo when it is plugged in: transcripts, tasks and links between notes.
# The package, service and udev rules come from github.com/shaunakpandit/tp72notes; watch a run with `journalctl -fu tp72notes`.
#
# One-time setup, as var.username: put an OpenRouter key in ~/.config/openrouter/api_key (chmod 600).
# Pushing notes uses ~/.ssh/id_ed25519, which must work without a passphrase.
{ config, ... }:
let
  # Fetched during evaluation because it provides a module, which a package source can't.
  src = builtins.fetchTarball {
    url = "https://github.com/shaunakpandit/tp72notes/archive/1e5a6c47d4e7abdd198f698a2948ddaaf0570763.tar.gz";
    sha256 = "06mxnvni2csyn5k7ynshjdihsyk5m2blwqdmbi9a6fv94hb5afw9";
  };
in
{
  imports = [ "${src}/nix/module.nix" ];

  services.tp72notes = {
    enable = true;
    user = config.var.username;
  };
}

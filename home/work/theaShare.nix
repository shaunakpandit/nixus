# The three Thea checkouts (aliases thea, thea2, thea3) and their Claude containers share ~/GitHub/Personal: local skills,
# finished scratch output, a CLAUDE.local.md, and the Claude plugins declared in nixus. `rb` runs thea-share; run it by hand after writing a
# new local-* skill to share it. The skills themselves stay out of this repo, which is public.
# Once per machine, in any container: bash /workspace/Personal/container-setup.sh
{
  config,
  lib,
  pkgs,
  ...
}:
let
  thea-share = pkgs.callPackage ../../packages/thea-share.nix {
    inherit (config.programs.claude-code) plugins;
    gitUser = { inherit (config.programs.git.settings.user) name email; };
  };
in
{
  home.packages = [ thea-share ];
  home.activation.theaShare = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run ${lib.getExe thea-share}
  '';

  programs.claude-code.settings.permissions.additionalDirectories = [
    "${config.home.homeDirectory}/GitHub/Personal"
  ];
}

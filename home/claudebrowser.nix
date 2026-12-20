# Lets Claude drive LibreWolf through the claudebrowser extension (github:shaunakpandit/claudebrowser): the extension
# and its native host in the browser, the lw CLI and its sandbox exclusion in Claude Code. The extension refuses login
# pages and non-web tabs, and its policy keeps it off Proton's sites, so it can't reach Proton Pass.
{
  inputs,
  lib,
  pkgs,
  ...
}:
let
  claudebrowser = inputs.claudebrowser.packages.${pkgs.stdenv.hostPlatform.system};
in
{
  programs.librewolf = {
    nativeMessagingHosts = [ claudebrowser.host ];
    inherit (inputs.claudebrowser.lib) policies;
    profiles.void = {
      extensions.packages = [ claudebrowser.extension ];
      # The claudebrowser extension is unsigned.
      settings."xpinstall.signatures.required" = false;
    };
  };

  home.packages = [ claudebrowser.lw ];

  programs.claude-code = {
    # Appended to the global CLAUDE.md from claudeCodeHost.nix (context is `lines`, so definitions concatenate).
    context = lib.mkAfter ''
      ## Browser

      - `lw` drives the user's LibreWolf. Read ${inputs.claudebrowser}/LIBREWOLF.md before the first call. It runs outside the sandbox only when the command is exactly one bare call, e.g. `lw tabs`. Run it alone: no `cd … &&`, pipes, `;`, `&&`, redirects or env prefixes.
    '';
    settings = {
      permissions.allow = [ "Bash(lw:*)" ];
      # lw reaches the extension's native host over a Unix socket, which the sandbox refuses.
      sandbox.excludedCommands = [ "lw *" ];
    };
  };
}

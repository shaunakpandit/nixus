# Claude Code extras for the Macs: all of gh, agent-browser, ffmpeg, rex, local dev servers.
{ lib, pkgs, ... }:
{
  home.packages = [
    pkgs.agent-browser
    pkgs.ffmpeg
  ];

  programs.claude-code = {
    # Teaches Claude the agent-browser CLI (ships with the package), as in system/claudebox.nix.
    skills.agent-browser = "${pkgs.agent-browser}/skills/agent-browser";
    # Appended to the global CLAUDE.md from claudeCode.nix (context is `lines`, so definitions concatenate).
    context = lib.mkAfter ''
      ## Browser

      - `agent-browser` runs outside the sandbox (Chrome can't start inside it) only when the command is exactly one bare call, e.g. `agent-browser --session <name> open <url>`. Run it alone: no `export …;`, `cd … &&`, pipes, `;`, or `&&`, or it stays sandboxed and fails. Use a named `--session` on every call.

      ## Rex

      - `rex` also runs outside the sandbox (which blocks its server's socket) only as exactly one bare call. Run it alone, as above, or it can't connect.
    '';
    settings = {
      # nixpkgs' Chrome instead of agent-browser downloading its own; the Macs have no Chrome installed.
      env.AGENT_BROWSER_EXECUTABLE_PATH = lib.getExe pkgs.google-chrome;
      permissions = {
        allow = [
          "Bash(gh:*)"
          "Bash(agent-browser:*)"
          "Bash(ffmpeg:*)"
          "Bash(ffprobe:*)"
          # Commands it runs in a pane (`rex run`, `rex send`) skip both the sandbox and the deny rules.
          "Bash(rex:*)"
        ];
        # Token access, credentials, code execution, and irreversible repo changes.
        deny = [
          "Bash(gh auth:*)"
          "Bash(gh secret:*)"
          "Bash(gh variable:*)"
          "Bash(gh extension:*)"
          "Bash(gh ssh-key:*)"
          "Bash(gh gpg-key:*)"
          "Bash(gh repo delete:*)"
          "Bash(gh repo archive:*)"
          "Bash(gh repo rename:*)"
          "Bash(gh repo edit *--visibility*)"
          "Bash(gh release delete:*)"
          "Bash(gh pr merge:*)"
          "Bash(gh api *DELETE*)"

          # agent-browser runs unsandboxed, so keep it from reading local files (~/.ssh) or uploading them.
          # shortcut: a blacklist over its flags, like the nix one in claudeCode.nix.
          "Bash(agent-browser *file:*)"
          "Bash(agent-browser *--allow-file-access*)"
          "Bash(*ALLOW_FILE_ACCESS*)"
          "Bash(agent-browser *upload *)"
        ];
      };
      # The sandbox refuses localhost connections without this, so Claude can't reach dev servers (:8000).
      sandbox.network.allowLocalBinding = true;
      sandbox.excludedCommands = [
        # gh needs ~/.config/gh (denied in the sandbox) and the GitHub API (not reachable through its proxy).
        "gh *"
        # Chrome can't start inside the macOS sandbox (it can't nest its own, and Mach ports are blocked).
        "agent-browser *"
        # The sandbox blocks the Rex server's socket.
        "rex *"
      ];
    };
  };
}

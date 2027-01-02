# CLAUDE.md

A NixOS flake (nixos-unstable + home-manager, nix-darwin for the Macs) for six machines. The repo lives at `~/dev/nixus` (the rebuild alias depends on it) and is public, so **never write secrets into it.** The goal is a repo a human reads easily, where adding a host is a few lines.

| Host    | User      | Role                                                                     |
|---------|-----------|--------------------------------------------------------------------------|
| `t14`   | `void`    | ThinkPad T14 AMD laptop: CachyOS kernel, mango WM, gaming, sops          |
| `d4080` | `void`    | NVIDIA desktop: CachyOS kernel, mango WM, gaming, Star Citizen           |
| `thea`  | `shaunakpandit` | Work MacBook Pro (nix-darwin): AeroSpace, Homebrew casks, dev databases |
| `m4pro` | `shaunak` | Personal MacBook Pro (nix-darwin): Go, AeroSpace, LibreWolf, Rex, MySQL, Docker |
| `m4pro` | `void`    | The same MacBook's Linux side, in `hosts/m4pro-nixos` (Aurora, aarch64): mango WM, Steam, sops |
| `thoth` | `hugh`    | Headless server, legacy NVIDIA: most containers, claudebox microVM       |
| `rama`  | `icarus`  | Headless server: pihole, unbound, glance agent                           |

## Rules and what enforces them

Prefer enforcement over prose: when a mistake happens twice, turn it into a check or assertion whose error names the fix, and add a row here. A rule enforced only by this file is the weakest kind.

| Rule | Enforced by |
|---|---|
| Every host evaluates, Macs included | `nix flake check` (`checks.macs-evaluate` for `darwinConfigurations`) |
| Formatted with nixfmt | `checks.format`, edit hook |
| No anti-patterns or dead code (`_name` for positional args, `# deadnix: skip` for kept alternatives) | `checks.statix`, `checks.deadnix`, edit hook |
| No hardcoded LAN IPs in any file, dotfiles included; use `config.var.homelab.<name>` | `checks.repo-rules` |
| No private keys, API keys or literal `token = "..."` values in the repo | `checks.repo-rules` (patterns only; stay careful) |
| Monitors matched by model, never connector name (`DP-4` renumbers between boots on NVIDIA) | `checks.repo-rules` |
| A host directory holds only its four files | `checks.repo-rules` |
| A host running pihole has a DNS fallback outside itself | assertion in `containers/pihole.nix`, `checks.pihole-dns-fallback` |
| rclone password fields (Proton Drive's password, OTP seed) are written with `--obscure`, not through `programs.rclone` secrets | assertion in `home/protondrive.nix`, `checks.protondrive-obscured-secrets` |
| mango links the host's libinput, not the one its flake was built with | assertion in `system/mango.nix`, `checks.mango-host-libinput` |
| A host-network container opens its ports in its own file | assertion in `system/virtualisation.nix` |
| Every published container port is open on its host (containers reach each other through it) | derived in `system/virtualisation.nix` with the parser in `ports.nix`; `checks.published-ports-open`, `checks.port-parser` |
| Host values (`config.var.*`) exist and have the right type | option types in `var.nix` |
| Every theme has exactly one dark/light partner in `themes/pairs.nix` | assertion in `home/themeToggle.nix` |
| Rex's `init.lua` (`home/rex.nix`) loads without Lua or binding errors | `checks.rex-config` (`rex config check`) |
| A Home Manager `onChange` hook never starts a program; it acts only on what already runs (Rex: `--autostart=false`) | `checks.hooks-start-nothing` (x86 Linux homes, claudebox included) |
| No activation, history rewrites, or force pushes, whatever the permission policy | deny list in `home/shell/claudeCodeHost.nix`, imported by every policy (`claudeCode.nix`, `claudeUnbound.nix`) |
| Aurora hosts (`system/aurora.nix`) use Aurora's nixpkgs, not ours, or the kernel and Mesa build from source | `mkHostFrom` in `flake.nix` |
| No lock bumps | permission deny list in `home/shell/claudeCode.nix` |
| Everything declarative; no imperative fixes | this file |
| Don't touch `hardware-configuration.nix`, `stateVersion`, or `flake.lock` | this file |
| No new flake inputs without asking | this file |

The edit hook (`home/shell/claudeCodeBase.nix`) formats and lints each `.nix` file Claude writes and hands findings back. Checks live in `checks.nix`.

## Verify before claiming done

1. `nix flake check`: lints, repo rules, regression tests, and every host's evaluation (which runs all module assertions). It takes about two minutes, so run it once when the change is finished, not after every edit; while iterating, the edit hook lints each file and step 2's `nix eval` covers the hosts you touched.
2. Prove behavior, not just evaluation: `nix eval` the exact options you changed on every host they affect, and compare against the old values. To see what a change ships, diff the closure against master: `nix store diff-closures "git+file://$PWD?ref=master#nixosConfigurations.<host>.config.system.build.toplevel" ".#nixosConfigurations.<host>.config.system.build.toplevel"` (this builds both, and lists only package version and size changes: a config-only change prints nothing, so the option values from the step above are its proof).
3. **Bug fixes reproduce first.** Rebuild the broken config with `extendModules` and watch it fail. Then add an assertion to the feature file whose message names the fix, plus a `checks.nix` entry proving the assertion fires on the broken config. `checks.pihole-dns-fallback` is the template.
4. Evaluation can't see runtime paths like who connects to which port. Don't remove access (firewall ports, services, permissions) based on reasoning alone; compare the effective result against master (e.g. the open port set) and keep it identical unless the user agrees to change it.
5. New files are invisible to flakes until `git add`ed. Stage them.
6. Never activate. Report the files changed, the hosts affected, and what you verified, then ask the user to run `rb` (`sudo nixos-rebuild switch --flake ~/dev/nixus#<host>`, or `darwin-rebuild` on a Mac).

Claude's allowed and denied commands are in `home/shell/claudeCode.nix`. Run `nix` commands alone (no pipes or `&&`), or the Bash sandbox blocks the daemon socket. Use `nix build --no-link` so no `result` symlink lands in the repo.

## The Nix way

Every change is expressed in Nix. No `nix-env`, `nix profile`, `pip`/`npm -g`, `systemctl enable`, `docker run`, hand-edited dotfiles, `chmod` fixes, or one-off `nix-shell -p`. Use the matching option: `environment.systemPackages`, `home.packages`, `programs.*`, `services.*`, `xdg.configFile`, `systemd.tmpfiles`, `users.users`, `networking.firewall`, `virtualisation.oci-containers`. If an option is missing, try an override, then a small derivation in `packages/`, then ask. Pin custom sources with hashes. Prefer typed options over `extraConfig` strings, and `lib.mkDefault` in shared modules so hosts can override.

## Layout

Three layers, each importing only the one below:

```
hosts/<host>/           configuration.nix, home.nix, variables.nix, hardware-configuration.nix (not on a Mac)
system|home/profiles/   base, desktop, laptop, server, mac: the shared baseline for a kind of machine
system/ home/ containers/   features: one service or tool per file
```

- **Hosts** import exactly one system profile and one home profile, plus extra features, and hold only what is unique to the machine (kernel, firewall ports, ssh keys, secrets, `stateVersion`). Two hosts carrying the same lines means it belongs in a profile or feature.
- **Profiles**: `base` (every NixOS host) → `desktop` (d4080) → `laptop` (t14, m4pro on Linux); `base` → `server` (thoth, rama); `mac` (thea, m4pro on macOS, nix-darwin). On the home side, `mac` imports `base`, so `home/profiles/base.nix` must stay portable (no wayland, systemd user services, or Linux-only packages); guard a Linux-only line in a shared module with `lib.mkIf pkgs.stdenv.hostPlatform.isLinux`. Packages every host wants go in `system/cli.nix`.
- **Features** are switched on by importing them, never by enable-flags. A feature imports its own flake module (`system/mango.nix` imports `inputs.mangowm.nixosModules.mango`), so `flake.nix` never learns which host uses what. A rule a feature depends on lives in that feature as an `assertion`.
- `var.nix` declares the typed `config.var.*` options and their defaults; both base profiles import it. A host's `variables.nix` only sets values (`hostname`, `username`, and any non-defaults) and is imported by both `configuration.nix` and `home.nix`. `homelab.nix` is the one list of LAN addresses, exposed as `config.var.homelab.<name>`; a server needs its own entry (tailscale advertises it).
- Lists such as `extraGroups` and `systemPackages` merge: add to them, don't redefine them.
- `system/darwin/` holds macOS-only features. Homebrew installs only the casks they list (GUI apps nixpkgs can't build for macOS); every rebuild uninstalls anything else, so never `brew install`. Services run as `launchd.user.agents`.
- `containers/` holds `oci-containers` definitions (some generated by `compose2nix`). `system/virtualisation.nix` restarts the ones with `pull = "always"` weekly to pick up new images; pihole and unbound don't pull (DNS must survive an internet outage) and are updated by hand. It also opens every container's published ports in the firewall. Docker routes LAN traffic around the firewall, but a container reaching another through the host's address goes through it. A host-network container opens its own ports in its file. `nix eval --raw .#ports.<host>` shows everything a host exposes and which file opened it.
- `dots/` holds raw config files linked by home-manager, `packages/` holds custom derivations, and `themes/` holds themes (`themes/wallpapers.nix` is the wallpaper catalog, not a theme).

**New host:** follow "First-time setup" in `README.md`. **New feature:** one file in `system/`, `home/`, or `containers/`, imported by the profile if every machine of that kind wants it, else by each host.

## Secrets

Everything evaluated is world-readable in `/nix/store`. Reference secret *paths* only: sops-nix files under `secrets/` (decrypted to `/run/secrets`), or runtime files like `~/.config/openrouter/api_key`.

## Home network

thoth (main compute) and rama (DNS) are on the LAN; addresses are in `homelab.nix`. A Raspberry Pi runs traefik for `jssp.io` (public through Cloudflare), and a DietPi runs the current tailnet pihole and unbound; rama is replacing both Pis. Tailscale DNS points at the pihole.

## Theming and Neovim

Stylix (`system/stylix.nix`) owns colors, fonts, and the cursor; the palette and wallpaper come from the theme file in `themes/` that the host's `var.theme` names, and the font from `var.font` (a name from the list in `var.nix`). Read colors through `config.lib.stylix.colors` and theme extras (terminal cursor, ANSI overrides, Neovim colorscheme plugin) through `config.lib.theme`; a theme-specific color belongs in its theme file, never in an app module. `checks.themes` renders every theme. Derive a variant of an existing theme with `themes/derive.py` (add a `show(...)` call, run it, paste its blocks), not by hand-picking hex. Every theme has a dark/light partner in `themes/pairs.nix`, which the bar's live theme toggle (`home/themeToggle.nix`, a home-manager specialisation) switches to; a new theme needs its partner. Neovim (`home/nvim/`) is configured in Nix through nvf; stylix's nvf target sets its base16 colorscheme. Every plugin is a `vim.lazy.plugins` entry in `home/nvim/plugins.nix` with a lazy-load trigger (event, key, command, or filetype); keep new ones lazy. To add an LSP, add its package to `vim.extraPackages` and its nvim-lspconfig name to `vim.lsp.servers` in `home/nvim/default.nix`; nvim-lspconfig supplies the server config, so don't write one.

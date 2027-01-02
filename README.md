# nixus

A NixOS flake (nixos-unstable + home-manager, plus nix-darwin for the Macs) for my laptops, desktop and home servers. Everything is declarative: packages, dotfiles, services and containers all live here, and secrets are encrypted with sops-nix. The repo is expected at `~/dev/nixus`.

## Hosts

| Host    | User     | Machine                       | Role                                                                    |
|---------|----------|-------------------------------|-------------------------------------------------------------------------|
| `t14`   | `void`   | ThinkPad T14 AMD              | Laptop: mango WM, CachyOS kernel, gaming, sops, builds offloaded to thoth |
| `d4080` | `void`   | Desktop, RTX 4080             | Desktop: mango WM, CachyOS kernel, gaming, Star Citizen                  |
| `thea`  | `shaunakpandit` | Work MacBook Pro (nix-darwin) | AeroSpace, Teams, OneDrive/SharePoint, Docker, MySQL, PostgreSQL, Redis, PHP/Node/.NET |
| `m4pro` | `shaunak` | Personal MacBook Pro (nix-darwin) | Go development: AeroSpace, LibreWolf, Rex, Zed, Docker, MySQL, Prism Launcher, RuneLite |
| `m4pro` | `void` | The same MacBook Pro, booted into Aurora Linux (`hosts/m4pro-nixos`) | Laptop: mango WM, Steam, sops; set up like t14 |
| `thoth` | `hugh`   | Headless server, legacy NVIDIA | Main homelab: Plex, Open WebUI, Crafty, Glance/Gatus, claudebox VM |
| `rama`  | `icarus` | Dell Precision 5810           | Homelab DNS, media: Pi-hole, Unbound, Grimmory                          |

LAN addresses for all of them are in `homelab.nix`.

## First-time setup

### Any new machine

1. Install NixOS from the ISO, creating the user you'll set as `username` below.
2. Get git for the bootstrap only (the base profile installs it permanently) and clone:
   ```sh
   nix --extra-experimental-features 'nix-command flakes' shell nixpkgs#git
   git clone https://github.com/shaunakpandit/nixus ~/dev/nixus
   ```
3. Copy the closest sibling host: `hosts/t14` for a laptop, `hosts/d4080` for a desktop, `hosts/rama` for a server.
4. In the new `hosts/<name>/`:
   - replace `hardware-configuration.nix` with `/etc/nixos/hardware-configuration.nix`;
   - set `hostname` and `username` in `variables.nix` (every option and its default is in `var.nix`);
   - set `system.stateVersion` (and `home.stateVersion`) to the installer's value from `/etc/nixos/configuration.nix`;
   - drop imports and settings that belong to the machine you copied (sops secrets, remote builder, firewall ports, GPU modules).
5. Add `<name> = mkHost "<name>";` to `flake.nix`, and its LAN IP to `homelab.nix`.
6. `git add` the new files (flakes only see tracked files), then:
   ```sh
   sudo nixos-rebuild switch --flake ~/dev/nixus#<name> --extra-experimental-features 'nix-command flakes'
   ```
   From then on, `rb` rebuilds the current host.

### GUI clients (laptop/desktop)

- Import `system/profiles/desktop.nix` and `home/profiles/desktop.nix` (or the `work` pair for a work laptop).
- Add optional features to the host's import lists: `system/gaming`, `system/cachyos.nix`, `system/nvidia.nix`, `system/laptop.nix`, `home/protondrive.nix`, …
- Anything that needs a secret (Proton Drive, remote builder keys, API keys) needs sops on that machine first; see below.

### macOS (nix-darwin)

Macs import `system/profiles/mac.nix` and `home/profiles/mac.nix` and are listed under `darwinConfigurations` in `flake.nix` (`mkMac`). nixpkgs supplies every CLI tool; Homebrew (`system/darwin/homebrew.nix`) installs only the casks nixpkgs can't build, and every rebuild uninstalls any formula or cask not listed there.

1. Install Nix with the [NixOS installer](https://github.com/NixOS/nix-installer) (uninstall any older Nix first) and Homebrew, then clone the repo to `~/dev/nixus`.
2. Unlink dotfiles home-manager now owns (it backs up plain files as `*.backup`, but writes through symlinked directories): `~/.zshrc`, `~/.config/{aerospace,ghostty,nvim,starship.toml,tmux}`.
3. First switch, which installs `darwin-rebuild` (it asks you to move `/etc/nix/nix.conf`, `/etc/zshrc` and `/etc/bashrc` aside to `*.before-nix-darwin` if they exist):
   ```sh
   sudo nix run nix-darwin/master#darwin-rebuild -- switch --flake ~/dev/nixus#<name>
   ```
   From then on, `rb` rebuilds.
4. Grant AeroSpace Accessibility access, and open Tailscale from Applications to approve its system extension and log in.

### Aurora Linux on an Apple Silicon Mac

`m4pro` is both a `darwinConfigurations` and a `nixosConfigurations` entry, so `rb` works on either side of the dual boot.

1. Install NixOS (minimal) with the [Aurora Installer](https://aurorasilicon.org/docs/download/), naming the user `void` and the machine `m4pro`. Keep macOS: deleting it can lock you out of Recovery.
2. Run `sudo aurora-update`, restart, then clone the repo to `~/dev/nixus`.
3. Set up sops (below). `secrets/m4pro.yaml` starts as a copy of `secrets/t14.yaml`, so only its recipients change.
4. Replace `hosts/m4pro-nixos/hardware-configuration.nix` with `/etc/nixos/machine.nix` and `git add` it.
5. Try it with `sudo nixos-rebuild test --flake ~/dev/nixus#m4pro`, which leaves the boot loader alone, then run `rb`.

### Servers

- Import `system/profiles/server.nix` and `home/profiles/base.nix`, plus the `containers/*.nix` this server runs.
- The host **must** have an entry in `homelab.nix`: tailscale advertises it as a subnet route.
- Don't list container ports in `networking.firewall`: `system/virtualisation.nix` opens every published port automatically. A host-network container (like plex) opens its own ports in its `containers/` file. `nix eval --raw .#ports.<host>` lists everything a host exposes and which file opened it.
- Add your SSH public key to `users.users.<user>.openssh.authorizedKeys.keys`.
- Join the tailnet after the first switch: `sudo tailscale login` (or put an auth key in `/etc/tailscale/authkey`).

## sops

Secrets live encrypted in `secrets/<host>.yaml`. Each host decrypts its own file (t14's key also opens every other file, and thoth's opens rama's), and they're decrypted at boot into `/run/secrets` (never the Nix store). `.sops.yaml` lists which age keys can open which file. The `sops`, `age` and `ssh-to-age` tools come from `system/sops.nix` once it's imported; before that, use `nix develop` in the repo.

### Set up a host

1. Generate an age key on the machine (keep a backup; losing it means losing the secrets):
   ```sh
   mkdir -p ~/.config/sops/age
   age-keygen -pq=false -o ~/.config/sops/age/keys.txt
   age-keygen -y ~/.config/sops/age/keys.txt   # prints the public key, age1...
   ```
   On a server with an SSH host key you can use that instead: `ssh-to-age < /etc/ssh/ssh_host_ed25519_key.pub`, and set `sops.age.sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];` in step 4.
2. Add the public key and a rule for the host's file to `.sops.yaml`:
   ```yaml
   keys:
     - &void age1...
     - &d4080 age1...
   creation_rules:
     - path_regex: secrets/d4080\.yaml$
       key_groups:
         - age:
             - *d4080
   ```
3. Create the encrypted file (sops finds the key in `~/.config/sops/age/keys.txt` and opens your `$EDITOR`):
   ```sh
   sops secrets/d4080.yaml
   ```
   Write plain YAML (`name: value`), save and quit; sops writes it back encrypted. Then `git add secrets/d4080.yaml`.
4. In `hosts/<host>/configuration.nix`, import `../../system/sops.nix` and point it at the key:
   ```nix
   sops.age.keyFile = "/home/void/.config/sops/age/keys.txt";
   ```
5. Declare secrets (next section) and rebuild.

### Reinstall a sops host

Building never needs the key: the encrypted files are in git and sops keeps secret names in plain text. Only activation decrypts, using the key file. So on a fresh install:

1. Install NixOS and clone the repo as usual.
2. Restore the backed-up key (one line, e.g. a secure note in Proton Pass) to the path in `sops.age.keyFile`:
   ```sh
   mkdir -p ~/.config/sops/age
   $EDITOR ~/.config/sops/age/keys.txt
   ```
3. Run the first `nixos-rebuild switch`.

If you forget step 2, the switch still activates everything else and reports a secrets error; restore the key and `rb` again. If the key is lost for good, the encrypted file can't be recovered: generate a new key, replace the host's recipient in `.sops.yaml`, and recreate `secrets/<host>.yaml` with fresh values.

### Add a secret

1. `sops secrets/<host>.yaml`, add a line `my_secret: value`, save.
2. Declare it in `hosts/<host>/configuration.nix`:
   ```nix
   sops.secrets.my_secret.owner = config.var.username;   # omit owner for root-only
   ```
3. Use the path, never the value: `config.sops.secrets.my_secret.path` in NixOS modules, `osConfig.sops.secrets.my_secret.path` in home-manager modules. It resolves to `/run/secrets/my_secret` unless you set `path`.

Other commands: `sops updatekeys secrets/<host>.yaml` after changing a file's recipients in `.sops.yaml`; `sops -d secrets/<host>.yaml` to print it decrypted.

---

## Layout

```
flake.nix            inputs and mkHost; one line per host
homelab.nix          LAN IPs, available as config.var.homelab.<name>
var.nix              the typed config.var.* options every host sets in variables.nix
checks.nix           lints, repo rules and regression tests run by nix flake check
ports.nix            what a host exposes and which file opened it (nix eval --raw .#ports.<host>)
hosts/<host>/        picks one profile + extra features; machine-only values (variables.nix)
system/profiles/     base, desktop, laptop, server (NixOS); mac (nix-darwin)
home/profiles/       base, desktop, laptop, mac (home-manager)
system/darwin/       macOS-only features: Homebrew casks, launchd databases
system/ home/        one feature per file; importing it turns it on
containers/          OCI containers for the servers
packages/            custom derivations
dots/                raw config files linked into ~/.config (cliamp)
themes/              one theme per file: scheme, wallpaper, overrides
secrets/             sops-encrypted secrets, one file per host
```

A host imports one system profile and one home profile; each profile imports the one below it (`laptop` → `desktop` → `base`, `mac` → `base` on the home side). Features that only some machines want are imported by those hosts directly.

## Profiles

- **system/profiles/base.nix**: stylix theme, boot, locale, store optimisation and weekly GC, NetworkManager, printing, zsh, the user account, shared CLI packages.
- **system/profiles/desktop.nix**: base plus pipewire audio, the mango Wayland compositor, QMK/peripheral udev rules, Helium browser policies, Dolphin, Plexamp.
- **system/profiles/laptop.nix**: desktop plus Proton Drive, rama's shares, the OpenRouter key, the tailscale client, compose2nix.
- **system/profiles/server.nix**: base plus fail2ban, tailscale (subnet router), Docker/OCI with weekly image refresh and the NVIDIA container toolkit, terminfo for SSH, compose2nix.
- **system/profiles/mac.nix**: nix-darwin base: stylix, the shared CLI packages, Nix GC, declarative Homebrew, Plexamp, the Rex app, the Tailscale app.
- **home/profiles/base.nix**: zsh/shell, tmux, Neovim with LSPs and formatters, dev tools, CLI utilities, `mytools`. Kept portable for macOS hosts.
- **home/profiles/desktop.nix**: mango config, Ghostty, LibreWolf, mangobar, the dark/light theme toggle, Fuzzel, feh, Sioyek, EasyEffects, IPTVnator, idle/suspend, cliamp, newsboat, Claude Code.
- **home/profiles/laptop.nix**: desktop plus the tag 2 dashboard, night light, chess, VNC client, clichat scratchpad, gowifi and gostartools.
- **home/profiles/mac.nix**: base plus AeroSpace, the choose pickers, Ghostty, Rex, Zed, Claude Code with its browser and gh tools. The host picks its browser: `home/librewolf.nix`, or `home/zen.nix` with `system/darwin/zen.nix`.

## Optional features

| Feature | What it does | Used by |
|---|---|---|
| `system/cachyos.nix` | CachyOS kernels and binary cache | t14, d4080 |
| `system/gaming` | GPU/32-bit drivers, Steam, RuneLite | t14, d4080 |
| `system/gaming/performance.nix` | CachyOS sysctls, zram, ntsync | d4080 |
| `system/gaming/starcitizen.nix` | RSI launcher via nix-citizen, input/cache tweaks | d4080 |
| `system/nvidia.nix` / `nvidiaLegacy.nix` | NVIDIA drivers (current / Pascal-era) | d4080 / thoth, rama |
| `system/aurora.nix` | Aurora Linux's kernel, graphics, audio, boot files and binary cache for Apple Silicon | m4pro |
| `system/openrouter.nix` | OpenRouter API key from sops | t14, m4pro, thoth |
| `system/laptop.nix` | Power management, backlight | t14 |
| `system/sops.nix` | sops-nix, decrypts `secrets/<host>.yaml` | t14, m4pro, d4080, rama, thoth |
| `system/mtp.nix` | MTP device access | thoth |
| `system/claudebox.nix` | microVMs where Claude runs isolated (internet + home DNS only), one per `claudebox.boxes.<name>`, sharing a CPU/RAM pool and optionally the GPU (virgl); setup steps in the file | thoth |
| `home/protondrive.nix` | Mounts Proton Drive at `~/ProtonDrive` with rclone (needs sops secrets, below) | t14, m4pro |
| `home/helium.nix`, `home/discord.nix`, `home/games/*` | Helium browser, Discord (Vencord), Prism Launcher, chess-tui | various |
| `home/nightlight.nix`, `home/idleSuspend.nix`, `home/joystickIdleInhibit.nix` | Bar night-light toggle, idle screen-off then sleep (battery-only on laptops), no blanking while a gamepad/HOTAS is in use | various |
| `home/claudebrowser.nix` | Lets Claude Code drive the running LibreWolf with `lw`, through the [claudebrowser](https://github.com/shaunakpandit/claudebrowser) extension | d4080, m4pro |
| `home/isle.nix` | [Isle](https://github.com/kebabzter/isle), ported to mango: bar, launcher, clipboard, audio mixer, timer, notifications and lock screen, in place of mangobar and dunst | m4pro |
| `home/tradingview.nix` | TradingView | t14 |
| `home/vnc.nix`, `home/dunst.nix` | VNC client, notifications | t14, m4pro |
| `home/work` | PHP 8.5 (redis), Node 24, TypeScript, .NET 10, 1Password/AWS CLIs, caddy, PowerShell, work git email, pickers for Thea's PRs and issues | thea |
| `home/go.nix` | delve and golangci-lint | m4pro |
| `system/darwin/microsoft365.nix`, `zen.nix` | Teams and OneDrive casks, the Zen browser | thea |
| `system/darwin/docker.nix` | Docker Desktop | thea, m4pro |
| `system/darwin/mysql.nix` | MySQL 8.4 as a launchd agent, localhost:3307, socket in `/tmp` | thea, m4pro |
| `system/darwin/postgresql.nix`, `redis.nix` | PostgreSQL 16 and Redis as launchd agents, localhost only | thea |

### Proton Drive

`home/protondrive.nix` configures rclone declaratively and mounts the drive at `~/ProtonDrive`, which shows up in Dolphin. It reads three sops secrets that the host declares:

```yaml
protondrive_username: you@proton.me
protondrive_password: ...
protondrive_otp_secret: ABCDEF...   # the TOTP seed behind your 2FA codes (from Proton Pass or 2FA setup)
```

rclone generates the 2FA code from the seed. The config is rewritten at every login, so don't add rclone remotes by hand on that machine. To add it to another host: set up sops there, add the three secrets and their `sops.secrets.protondrive_*.owner` lines (copy from `hosts/t14/configuration.nix`), and import `home/protondrive.nix`.

## Homelab

thoth is the main server; rama is replacing the two Raspberry Pis (Pi-hole/Unbound and Traefik). Services are exposed publicly through Cloudflare on `jssp.io`, routed by Traefik.

| Container | Host | Port | Notes |
|---|---|---|---|
| Open WebUI | thoth | 3000 | |
| Plex | rama | 32400 | also reachable over tailscale |
| Grimmory | rama | 6060 | generated by compose2nix; Shelfmark (`system/books.nix`, :8084) drops ebooks into its Bookdrop |
| Audiobookshelf | rama | 9292 | podcasts and audiobooks; subscriptions in `system/books.nix` |
| Crafty Controller | thoth | 8443 | Minecraft servers on 25500–25600, Bedrock 19132 |
| Glance / Gatus | thoth | 8080 / 8081 | dashboard and status checks (`containers/monitoring.nix`) |
| Portainer | thoth | 9443 | currently disabled |
| Pi-hole | rama | 8089 | blocklists declared in `containers/pihole.nix` |
| Unbound | rama | 5335 | recursive resolver behind Pi-hole |
| Glance agent | rama | 27973 | stats for thoth's Glance |

To add a container: create `containers/<name>.nix` (`virtualisation.oci-containers`), import it in the server's `configuration.nix`, open its ports there, and add it to `containers/monitoring.nix` if it should appear on the dashboard. t14 uses thoth as a remote Nix builder.

## Theming

Stylix (`system/stylix.nix`) sets colors, fonts and the cursor for everything; home modules read `config.lib.stylix.colors` instead of hardcoding hex. The palette and wallpaper come from a theme, one file in `themes/`, and a host picks one with `var.theme = "techbase";` in its `variables.nix` (default `black-metal-immortal`), and a font with `var.font = "iosevka";` (the choices are listed in `var.nix`, default `zed-mono`). A theme names a [tinted-theming scheme](https://github.com/tinted-theming/schemes) or declares its own base16 colors, plus a wallpaper (`wallpapers.dome`, named in the catalog `themes/wallpapers.nix`, which pins each file in the wallpapers repo by hash) or a set of named ones (`{ main = wallpapers.shiri2; wide = wallpapers.glass; }`) that a host assigns to outputs with `var.monitors`, and optionally a terminal cursor, terminal color overrides, and a Neovim colorscheme plugin to use in place of stylix's base16 one. The fields are documented at the top of `system/stylix.nix`; modules that style what stylix can't reach read the theme as `config.lib.theme`.

`themes/derive.py` derives a new theme's colors from black-metal-immortal's structure: a negative on a light background (`lightmetal-immortal`), immortal's grays moved onto another theme's neutrals (`techbase-slim`), or immortal with new accents (`darkmetal-proton`). Add a `show(...)` call at its bottom, run `python3 themes/derive.py`, and paste the printed `scheme` and Neovim `colors` blocks into the new theme file.

Every theme has a dark/light partner in `themes/pairs.nix` (a desktop host's evaluation fails otherwise). The mangobar button from `home/themeToggle.nix` swaps to the partner live: the partner is a home-manager specialisation built alongside the host's generation, and the button activates one or the other. `rb` and reboots return to `var.theme`; set that for a lasting change. Running Neovim and LibreWolf keep their old colors until restarted.

## Neovim

Config is in `home/nvim/`, written in Nix with [nvf](https://github.com/NotAShelf/nvf). Plugins come from nixpkgs and lazy-load through lz.n (`plugins.nix`); colors come from stylix. To add an LSP, add its package to `vim.extraPackages` and its [nvim-lspconfig](https://github.com/neovim/nvim-lspconfig/tree/master/lsp) name to `vim.lsp.servers` in `home/nvim/default.nix`. Run `nvf-print-config` to see the generated init.lua.

## Commands

```sh
rb                                        # switch the current host (nixos-rebuild or darwin-rebuild)
nixos-rebuild build --flake .#<host>      # build without activating
nix flake check                           # evaluate every host
nix flake update [input]                  # bump flake.lock
```

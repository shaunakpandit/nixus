---
name: system-audit
description: Audit a NixOS machine for problems hiding in its logs (hangs, failed resumes, crash loops, spinning or failing services), trace each to the commit that caused it, and raise a PR with fixes plus checks that stop each one from coming back. Use for /system-audit, "audit my system", "is my machine secretly broken", or after a hang, failed resume or power cycle.
---

# System audit

Find what is actually wrong on this machine, prove why, fix it in the flake, and make each fix enforce itself. The output is a PR whose body is an issue matrix.

## 1. Collect evidence

Run the read-only sweep next to this file (`bash <this skill's directory>/collect.sh [since] [repo]`, default `"14 days ago"` and `~/dev/nixus`). Save the output to a scratch file and read it in sections, because it runs to hundreds of lines. Sections:

- **boots**: an `UNCLEAN` boot ended without a shutdown (a crash, hang or power cut). Every unclean boot needs an explanation: read its last 80 lines (`journalctl -b <offset> -o short-iso | tail -80`).
- **power configuration**: kernel cmdline, `mem_sleep` (only `[s2idle]` means no S3 on this machine), swap, sleep.conf and logind.conf, NVIDIA params and modprobe options.
- **sleep cycles** and **sleep requests**: pair each `suspend entry` with its `exit`, and each `Performing sleep operation` with its `returned from` line. Note who asked (`requested from client ... (unit X)`: `session-N.scope` is a keybinding or app, `user@N.service` is swayidle) and which verb ran.
- **crashes**, **failing units**, **recurring warnings** (digits folded so repeats group), and **commits in the window**.

For any recurring line, `bash collect.sh timeline 'PATTERN' [since]` gives counts per hour. Use it to tell whether the problem is ongoing, a burst that stopped, or tied to an event (resumes, reboots, a commit's timestamp).

The user may report symptoms on another host that you can't read from here. Ask them to run `collect.sh` there, or work from the code and say so in the PR.

## 2. Find the mechanism

Write each finding as symptom, then mechanism, then commit. Settle for nothing less than the mechanism:

- **Look for anomalies, not just errors**: a sleep far longer than `HibernateDelaySec`; a second sleep request within a second of a resume; a unit restarting in a loop; a journal that stops mid-resume.
- **Match to commits**: `git log -G '<keyword>' --format='%h %ad %s'` on the feature's words, then read the diffs. Compare event timestamps with commit and rebuild times.
- **Read the source** of the program doing the wrong thing. `nix build --no-link --print-out-paths .#nixosConfigurations.<host>.pkgs.<pkg>.src` (or `...config.programs.<x>.package.src`) gives you its code. Bugs found this way have included a wlinhibit loop that ignored `wl_display_dispatch`'s `-1` (it spun forever after the compositor exited) and mango repeating a held press binding, which re-fired a suspend keybind on resume.
- **See what actually ships**: render generated config with `nix build --no-link '.#nixosConfigurations.<host>.config.home-manager.users.<user>.xdg.configFile."<path>".source'` and read or diff it against the running one.

Sort each finding into one bucket: **fix** (cause found and fixable in the repo), **decision** (BIOS settings, behavior trade-offs: offer options, don't choose), **resolved** (stopped on its own or fixed by a later commit; cite it), or **noise** (harmless; list it once so the next audit doesn't redo it).

## 3. Fix, then enforce

Work on a new branch. Follow the repo's CLAUDE.md, especially "Verify before claiming done". For each **fix**:

1. Make the smallest root-cause change. Patch an upstream bug with `packages/<name>.patch` plus an overlay in the feature that owns it, not a workaround in every consumer.
2. Make it enforce itself, in order of preference:
   - **Assertion** in the feature file, with a message that names the file and the fix, plus a `checks.nix` entry that rebuilds the broken config with `extendModules` and requires the assertion to fire (template: `checks.pihole-dns-fallback`, `checks.mango-sleep-on-release`).
   - **Runtime regression test** in `checks.nix` for behavior evaluation can't see. Run the patched and the stock program, require patched to pass and stock to still fail, so the test can't pass vacuously and says when upstream makes the patch obsolete (template: `checks.wlinhibit-exits`).
   - If neither fits, say so in the matrix. Don't invent a check that proves nothing.
3. Verify: `nix eval` or render the changed options on every affected host and diff them against master, run the changed scripts on this machine, then `nix flake check` once at the end.

## 4. Raise the PR

Commit, push the branch, and open the PR with `gh pr create --body-file`. The body leads with what couldn't be read (other hosts' journals, no real suspend cycle), then the matrix:

| # | Sev | Host | Symptom (evidence: timestamps, counts, log lines) | Cause (mechanism + commit) | Fix | Guard |

Then the **Already resolved** and **Noise** lists, **Verification** (what you ran and what it showed), any behavior change the user will notice, and the hosts to rebuild with `rb`. Never activate.

## Sandbox gotchas

- `journalctl -k` means the current boot only. Use `_TRANSPORT=kernel` to search across boots.
- Kernel lines logged during a sleep carry the time it began. Trust systemd-sleep's `returned from` line for wake time.
- In zsh, a glob with no matches aborts the whole command: quote globs or test with `ls`.
- `systemctl` and `systemctl --user` can't reach the bus from the sandbox. Use the journal's `Failed with result` lines instead.
- Unix sockets can't be created in the sandbox, so anything that needs a compositor or daemon runs inside a `checks.nix` derivation. There, use `sway-unwrapped` (the wrapper needs D-Bus; mango needs a GPU) with `WLR_BACKENDS=headless WLR_RENDERER=pixman`. A subshell can't `wait` for its parent's children, so avoid `$(...)` around `wait`.
- Run `nix` commands alone (no pipes or `&&`) so they leave the sandbox. `git add -A` fails on masked dotfiles: stage with `git add -u` plus the new files by name.

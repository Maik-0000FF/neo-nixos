# neo: NixOS Equalize Operations

<p align="center">
  <img src="https://img.shields.io/badge/NixOS-flake-5277C3?style=for-the-badge&logo=nixos&logoColor=white" height="48" alt="NixOS flake">
</p>

Keep your NixOS configuration, your dotfiles, and any other git repositories in sync
across machines through one central git remote, with apt-style commands.

`neo` treats a configured set of git repos as a single unit. Every command first scans
all of them and shows, per repo, what is out of sync, so nothing happens behind your back.

New here? See **[SETUP.md](SETUP.md)** for a full walkthrough: a self-hosted git hub, an
SSH alias, keys, and wiring your repos to it.

## Commands

| command | what it does |
| --- | --- |
| `neo update` | Read-only status of all repos (behind / ahead / diverged / uncommitted). |
| `neo commit` | Commit uncommitted changes with a generated message (`host date time`). |
| `neo upgrade` | Pull from the remote, resolve divergence by rebase, then run your apply command (only when the build repos actually changed). |
| `neo push` | Push local commits to the remote. |
| `neo reset <repo>\|all` | Hard-reset repo(s) to the remote state (discards local commits, changes and untracked files; shows what would be lost first). Does not build. |
| `neo outdated` | Read-only: check pinned sources for newer versions. |
| `neo bump` | Update pinned sources (e.g. an AppImage url+hash). |
| `neo help` | Show this help. |

## Why

If you run more than one machine, your NixOS config and dotfiles drift apart. neo is a
tiny, safe "package manager" for your own repositories against a remote you control (for
example a self-hosted git server on a Raspberry Pi): see what changed, commit, pull and
apply, or push, without remembering per-repo git commands on each machine.

## Safety

- pull is **fast-forward only**, it never auto-merges.
- divergence (local *and* remote commits) is detected and resolved with a guarded
  `git pull --rebase` that stops cleanly on conflict and tells you exactly what to do.
- prompts **default to No**, only `y`/`Y` confirms, so a stray Enter never acts.
- on any fetch/pull/push error the real git output is shown together with a plain-language
  explanation and the fix.
- neo runs **as your user** (your SSH identity, your repos) and refuses to run as root.
- `commit` and `push` are separate, deliberate steps.
- an optional **push guard** can dry-build a repo before pushing it, so a broken config never
  reaches the remote (and every machine) without you confirming the override.
- `reset` lists exactly what it would discard (local commits, changes, untracked files) and
  asks **per repo** before touching anything, and it never builds.

## Install

neo targets NixOS with flakes.

Try it once without installing anything:

```sh
nix run github:Maik-0000FF/neo-nixos -- help
```

Install it permanently in your system flake:

1. Add the input near the top of your `flake.nix`:

   ```nix
   inputs.neo-nixos.url = "github:Maik-0000FF/neo-nixos";
   ```

2. Pass `inputs` to your modules, if you do not already, in your `nixosSystem` call:

   ```nix
   specialArgs = { inherit inputs; };
   ```

3. Add the package in any module that receives `inputs`:

   ```nix
   environment.systemPackages = [ inputs.neo-nixos.packages.${pkgs.system}.default ];
   ```

4. Rebuild (`neo` is on your PATH afterwards):

   ```sh
   sudo nixos-rebuild switch --flake .#<your-host>
   ```

### Configure it

```sh
mkdir -p ~/.config/neo
curl -fsSL https://raw.githubusercontent.com/Maik-0000FF/neo-nixos/main/config.example \
  -o ~/.config/neo/config
$EDITOR ~/.config/neo/config
```

Set at least `REPOS`; see [Configuration](#configuration) for every option. Then follow
**[SETUP.md](SETUP.md)** to create the hub and wire your repos to it.

## Configuration

`~/.config/neo/config` is sourced as bash (see `config.example`):

- `REPOS`: array of repo paths to sync. Each must use your central remote as `origin`.
- `REBUILD_CMD`: array; command run by `neo upgrade` to apply changes (empty = skip).
- `BUILD_REPOS`: optional; subset of `REPOS` whose change makes `neo upgrade` offer
  `REBUILD_CMD`. neo records, per build repo, the working state it last applied, so the apply
  is offered only when that repo's commits or working tree changed since then (handy when
  `REBUILD_CMD` builds the working tree, e.g. `nixos-rebuild --impure`). This catches a
  change that is committed and pushed but not yet applied here. Empty = always offer.
- `FLAKE_DIR` / `FLAKE_RELOCK_INPUT`: optional; re-lock a local flake input before the
  rebuild (handy when a repo is consumed as a `git+file` flake input, e.g. dotfiles). When
  the input moved this rewrites `FLAKE_DIR/flake.lock`; neo tracks the built working state so
  this does not cause repeated apply offers, but still commit the lock bump (`neo commit`).
- `PUSH_GUARD_REPO` / `PUSH_GUARD_CMD`: optional; a pre-push guard for one repo. Before
  `neo push` pushes `PUSH_GUARD_REPO`, it runs `PUSH_GUARD_CMD`; on failure it asks whether to
  push that repo anyway and pushes the others regardless. Use it where breakage would spread to
  every machine: a dry build (e.g. `nixos-rebuild dry-build`, no sudo) catches a broken config
  before it reaches the remote. `PUSH_GUARD_REPO` must equal a `REPOS` entry verbatim (neo warns
  at startup otherwise). Empty `PUSH_GUARD_REPO` = no guard.
- `BUMP_CMDS`: optional; updater commands for pinned sources (see below).

## Pinned sources

Besides git repos, neo can manage *pinned sources*: things you fetch by url + hash (for
example an AppImage of an upstream build your distro does not package). `neo outdated`
checks them for newer versions (read-only); `neo bump` writes the new pin. These are
separate verbs from the git ones on purpose, so a pin moves only when you ask.

Register one or more updater commands in your config:

```sh
BUMP_CMDS=( freecad-weekly-update )
```

Each must support a `--check` flag (report only, no write). See
[examples/freecad-weekly/](examples/freecad-weekly/) for a complete, working example.

## Requirements

`bash`, `git`, `openssh`, `coreutils` (all bundled by the flake package). The apply step
needs whatever `REBUILD_CMD` uses.

## Name

**neo** = **N**ixOS **E**qualize **O**perations.

## License

GPL-3.0-or-later. See [LICENSE](LICENSE).

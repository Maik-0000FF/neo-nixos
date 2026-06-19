# Setting up neo with a self-hosted git hub

A complete walkthrough: a central git server (the hub) you control, SSH access by a stable
name, your NixOS machines wired to it, and the daily loop. Replace the placeholders
(`hub`, `myhub.local`, `youruser`, the repo names) with your own.

The hub is just a server running git (a Raspberry Pi, NAS, or VPS), so its setup is plain
shell. The client side runs neo and is NixOS, so it is shown declaratively.

## 1. Create the hub repos

On your always-on machine (a Raspberry Pi, NAS, home server, or VPS), create one repo
per repository you want to sync. A non-bare repo with `receive.denyCurrentBranch=updateInstead`
accepts pushes and keeps a checked-out copy you can browse on the server:

```sh
# on the hub, once per repo:
mkdir -p ~/git-repos/nixos
git -C ~/git-repos/nixos init -b main
git -C ~/git-repos/nixos config receive.denyCurrentBranch updateInstead
```

Prefer a pure remote with no working tree? Use `git init --bare ~/git-repos/nixos.git`
and skip the config line.

## 2. Reach the hub by a stable name

A fixed IP only works on one network. Two common options, and the SSH alias in step 3
hides which one you pick:

- Simplest at home: give the hub a static IP (a DHCP reservation on your router).
- Most portable: give the hub a unique mDNS hostname, so it is reachable as
  `<name>.local` on any LAN without configuration. Pick a distinctive name (avoid generic
  ones like `server`, which collide over mDNS and get auto-renamed). The hub needs an mDNS
  responder (avahi, shipped by default on Raspberry Pi OS). Each NixOS client needs mDNS
  resolution, declared once:

```nix
services.avahi = { enable = true; nssmdns4 = true; openFirewall = true; };
```

## 3. One SSH alias for the hub

Give the hub one short alias `hub` that all git remotes use; if its name or address ever
changes you update a single place. On NixOS, declare it (Home Manager shown; put the
hostname in a `let` binding so a rename stays a one-line change):

```nix
programs.ssh.matchBlocks."hub" = {
  hostname = "myhub.local";
  user = "youruser";
  identityFile = "~/.ssh/hub_ed25519";
  identitiesOnly = true;
};
```

Rebuild, and `~/.ssh/config` gets the alias. Without Home Manager, write the same block
into `~/.ssh/config` by hand (`Host hub`, `HostName myhub.local`, `User youruser`,
`IdentityFile ~/.ssh/hub_ed25519`, `IdentitiesOnly yes`).

## 4. Keyless access with an SSH key

```sh
ssh-keygen -t ed25519 -f ~/.ssh/hub_ed25519 -C "$(hostname)->hub"
ssh-copy-id -i ~/.ssh/hub_ed25519.pub youruser@myhub.local   # asks for the password once
ssh hub "echo ok"                                            # should print ok, no password
```

The first `ssh hub` confirms the host key once (type `yes`); that does not repeat.

## 5. Wire your repos to the hub

Push an existing repo and point its origin at the alias:

```sh
git -C ~/.config/nixos remote add origin hub:git-repos/nixos   # or: remote set-url origin ...
git -C ~/.config/nixos push -u origin main
```

Or clone fresh from the hub on another machine (the target path is up to you):

```sh
git clone hub:git-repos/nixos ~/.config/nixos
```

Repeat for each repo (your NixOS config, your dotfiles, ...). Keeping another remote such
as GitHub as a backup is fine; it stays untouched, only `origin` points at the hub.

## 6. Configure neo

```sh
mkdir -p ~/.config/neo
cp config.example ~/.config/neo/config
$EDITOR ~/.config/neo/config   # set REPOS, and REBUILD_CMD if `neo upgrade` should rebuild
```

## 7. Daily use

```sh
neo update    # what is out of sync on this machine?
neo commit    # commit local changes (generated message: host, date, time)
neo push      # send them to the hub
neo upgrade   # pull from the hub and apply (rebuild)
```

A typical loop: on machine A run `neo commit` then `neo push`; on machine B run
`neo upgrade`. Run `neo update` any time to see the state of all repos at once.

## 8. Adding another repo later

Bringing a new repo under neo (a new project, another config directory) is the same
wiring as above, for one repo:

1. Create it on the hub (step 1), once:

   ```sh
   # on the hub:
   mkdir -p ~/git-repos/<name>
   git -C ~/git-repos/<name> init -b main
   git -C ~/git-repos/<name> config receive.denyCurrentBranch updateInstead
   ```

2. Point its `origin` at the hub alias and push (step 5):

   ```sh
   git -C <path> remote add origin hub:git-repos/<name>
   git -C <path> push -u origin main
   ```

3. Add its path to `REPOS` in `~/.config/neo/config`. If a change to it should trigger
   your apply step (`REBUILD_CMD`), add the same path to `BUILD_REPOS` too:

   ```sh
   REPOS=( "$HOME/.config/nixos" "$HOME/dotfiles" "<path>" )
   ```

`neo update` now lists the new repo alongside the others. On every other machine, clone it
once (`git clone hub:git-repos/<name> <path>`) and add the same path to that machine's
config.

## Troubleshooting

- `Could not resolve hostname ...local`: mDNS is not resolving. Check that the hub
  advertises its name and the client has avahi plus nss-mdns. Right after enabling avahi
  the very first lookup can be flaky, retry, or reboot once for a clean state. You can
  always fall back to the IP temporarily.
- `refusing to update checked out branch` when pushing: the hub repo is non-bare; run
  `git config receive.denyCurrentBranch updateInstead` inside it (step 1).
- neo asks for a password on every repo: your remotes still use the IP or no key is in
  use. Point the remotes at the `hub` alias (step 5) and set up the key (step 4).

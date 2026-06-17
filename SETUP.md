# Setting up neo with a self-hosted git hub

A complete, generic walkthrough: a central git server you control, SSH access by a
stable name, your repos wired to it, and the daily loop. Replace the placeholders
(`hub`, `myhub.local`, `youruser`, the repo names) with your own.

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
  responder (avahi, shipped by default on Raspberry Pi OS and most distros); each client
  needs mDNS resolution (avahi plus nss-mdns).

## 3. One SSH alias for the hub

Add a host alias to `~/.ssh/config` on each machine. All git remotes then use the short
handle `hub`, and if the hub's name or address ever changes you edit a single line:

```
Host hub
    HostName myhub.local
    User youruser
    IdentityFile ~/.ssh/hub_ed25519
    IdentitiesOnly yes
```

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

## NixOS note

On NixOS you can declare the pieces instead of editing files by hand. Enable mDNS once:

```nix
services.avahi = { enable = true; nssmdns4 = true; openFirewall = true; };
```

and define the SSH alias declaratively (system-wide via `programs.ssh.extraConfig`, or per
user via Home Manager `programs.ssh`). Keeping the hub name in one place (a `let` binding
or a single attribute) means a rename or a new hub is a one-line change.

## Troubleshooting

- `Could not resolve hostname ...local`: mDNS is not resolving. Check that the hub
  advertises its name and the client has avahi plus nss-mdns. Right after enabling avahi
  the very first lookup can be flaky, retry, or reboot once for a clean state. You can
  always fall back to the IP temporarily.
- `refusing to update checked out branch` when pushing: the hub repo is non-bare; run
  `git config receive.denyCurrentBranch updateInstead` inside it (step 1).
- neo asks for a password on every repo: your remotes still use the IP or no key is in
  use. Point the remotes at the `hub` alias (step 5) and set up the key (step 4).

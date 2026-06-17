# Example: pinned FreeCAD weekly AppImage

A complete example of a *pinned source* that `neo bump` and `neo outdated` manage: the
FreeCAD development "weekly" AppImage, declared in Nix and kept current by a small helper.

Why an AppImage instead of the nixpkgs package? Sometimes you want a specific upstream
build (here, FreeCAD's weekly dev build) that the distro package does not provide. Pinning
it by url + hash keeps it declarative and reproducible: every machine builds the exact
same binary, and you move to a newer build only when you choose to.

## Files

- `freecad-weekly.nix` - the pin: `appimageTools.wrapType2` over a `fetchurl` with a fixed
  url + hash + version. Put it in your config, e.g. `pkgs/freecad-weekly.nix`, and install
  it with `environment.systemPackages = [ (pkgs.callPackage ./pkgs/freecad-weekly.nix { }) ];`
  It provides the command `freecad-weekly`.
- `freecad-weekly-update` - the updater the bump commands call. It finds the newest weekly
  release that actually has a Linux x86_64 AppImage (skipping incomplete builds), and
  writes the new url + hash + version into the pin file. With `--check` it only reports
  whether a newer version exists.

## Wiring it up

1. Copy `freecad-weekly.nix` into your config (e.g. `pkgs/freecad-weekly.nix`) and install
   the package.
2. Put `freecad-weekly-update` on your `PATH` (or package it; on NixOS, wrap it with
   `pkgs.writeShellApplication` and add `curl jq coreutils gnugrep gnused` as runtimeInputs).
3. Register it in your neo config (`~/.config/neo/config`):

   ```sh
   BUMP_CMDS=( freecad-weekly-update )
   ```

## Daily use

```sh
neo outdated   # "freecad-weekly: 2026.06.10 (up to date)"  or  "... -> 2026.06.24 available"
neo bump       # writes the new pin if a newer weekly exists
neo commit && neo push   # publish the changed pin
neo upgrade    # on each machine: pull and rebuild with the new pin
```

The pattern generalises: any source you can pin by url + hash can have its own updater in
`BUMP_CMDS`, as long as it also supports the `--check` flag.

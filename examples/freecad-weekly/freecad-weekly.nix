# Example: FreeCAD weekly as a pinned AppImage, fully declarative.
#
# Use it from your NixOS config via callPackage, e.g.:
#   environment.systemPackages = [ (pkgs.callPackage ./pkgs/freecad-weekly.nix { }) ];
#
# Bump the pin with `neo bump` (which runs the freecad-weekly-update helper); it rewrites
# the version/url/hash lines below. `neo outdated` reports whether a newer weekly exists.
{ appimageTools, fetchurl, makeWrapper }:
let
  pname = "freecad-weekly";
  version = "2026.06.10";

  src = fetchurl {
    url = "https://github.com/FreeCAD/FreeCAD/releases/download/weekly-2026.06.10/FreeCAD_weekly-2026.06.10-Linux-x86_64.AppImage";
    hash = "sha256-6ff7qH3AVWymZpcKfgq50+ANmEXPGMkLCIrcwmsglhQ=";
  };
in
appimageTools.wrapType2 {
  inherit pname version src;

  # Separate config dir so a weekly AppImage and a native FreeCAD don't clash:
  extraInstallCommands = ''
    source ${makeWrapper}/nix-support/setup-hook
    wrapProgram $out/bin/${pname} --set FREECAD_USER_HOME "$HOME/.freecad-weekly"
  '';
}

#!/usr/bin/env bash
# Gibt einem Benutzer Schreibrechte auf allen Platten aus hosts/<ordner>/disks.nix,
# damit z. B. Steam dort Spiele ablegen kann.
# Aufruf: sudo bash ~/nixos/hosts/chown-disks.sh <benutzer> [ordner]   (ohne Ordner: tv)
set -euo pipefail
user=${1:-} file=$(dirname "$(readlink -f "$0")")/${2:-tv}/disks.nix
die() { echo "$1" >&2; exit 1; }

[ -n "$user" ] || die "Aufruf: sudo bash chown-disks.sh <benutzer> [ordner]"
[ "$(id -u)" = 0 ] || die "Bitte mit sudo starten."
id "$user" >/dev/null 2>&1 || die "Benutzer $user gibt es nicht."
[ -f "$file" ] || die "$file gibt es nicht."

mounts=$(nix-instantiate --eval --strict --raw --argstr file "$file" -E '{ file }:
  let d = import (/. + file); in
  builtins.concatStringsSep "\n" (map (x: x.mountPoint) ((d.extraDisks or [ ]) ++ (d.extraDisksGaming or [ ])))')
[ -n "$mounts" ] || die "In $file steht keine Platte."

while read -r m; do
  # ls löst bei Automount das Einhängen aus
  if ! ls "$m" >/dev/null 2>&1 || ! mountpoint -q "$m"; then
    echo "$m: nicht eingehängt, übersprungen"; continue
  fi
  case "$(findmnt -no FSTYPE "$m" | tail -n1)" in
    autofs) echo "$m: nicht eingehängt, übersprungen"; continue ;;
    ntfs* | vfat | exfat)
      echo "$m: kennt keine Linux-Besitzer. In disks.nix ergänzen: options = [ \"uid=$(id -u "$user")\" ];"; continue ;;
  esac
  [ ! -d "$m/etc" ] || { echo "$m: sieht nach einem Betriebssystem aus, übersprungen"; continue; }

  # Nicht die ganze Platte rekursiv: fremde Dateien behalten ihren Besitzer
  chown "$user:" "$m"
  echo "$m: gehört jetzt $user"
  for lib in "$m/SteamLibrary" "$m/steamapps"; do
    [ -d "$lib" ] || continue
    chown -Rh "$user:" "$lib"
    echo "  $lib: samt Inhalt"
  done
done <<<"$mounts"

#!/usr/bin/env bash
# Zeigt zu jeder Platte ein paar Fakten und trägt jede einhängbare Partition in
# hosts/<ordner>/disks.nix unter extraDisks ein. Schon eingetragene bleiben, wie sie sind.
# Aufruf auf dem jeweiligen Host: bash ~/nixos/hosts/disks.sh [ordner]   (ohne Angabe: tv)
set -euo pipefail
hosts=$(dirname "$(readlink -f "$0")")
host=${1:-tv}
file=$hosts/$host/disks.nix
[ -f "$file" ] || { echo "$file gibt es nicht. Aufruf: bash disks.sh [ordner], z. B. tv" >&2; exit 1; }
[[ $(uname -n) == "$host"-* ]] || echo "ACHTUNG: Dieser Rechner heißt $(uname -n), eingetragen wird bei $host." >&2

# Ein Feld eines Geräts, ohne Leerzeichen am Rand; mehrere Zeilen mit Leerzeichen getrennt
get() { lsblk -dno "$1" "$2" | xargs -d '\n' | sed 's/^ *//; s/ *$//'; }

# Setzt einen Eintrag an den Anfang von extraDisks. Geschrieben wird nur, was Nix auch lesen kann.
add() {
  local new
  new=$(entry=$1 awk '
    !done && /^ *extraDisks = \[/ {
      print "  extraDisks = ["; print ENVIRON["entry"]
      if (/\];/) print "  ];"
      done = 1; next
    }
    { print }
    END { exit !done }' "$file") && nix-instantiate --parse - <<<"$new" >/dev/null ||
    { echo "  -> FEHLER: konnte nicht in $file eintragen, Datei unverändert" >&2; exit 1; }
  printf '%s\n' "$new" >"$file"
}

block() {
  local part=$1 uuid fs label mounts used name
  uuid=$(get UUID "$part") fs=$(get FSTYPE "$part") label=$(get LABEL "$part")
  mounts=$(get MOUNTPOINTS "$part") used=$(get FSUSE% "$part")
  echo
  echo "  $part: $(get SIZE "$part"), ${fs:-kein Dateisystem}${label:+, Name \"$label\"}${mounts:+, eingehängt: $mounts}${used:+ ($used belegt)}"

  case "$mounts" in
    "" | /mnt/* | /run/media/* | /media/*) ;;
    *) echo "  -> gehört zum laufenden System, nicht eingetragen"; return ;;
  esac
  case "$fs" in
    ext4 | xfs | btrfs | f2fs | vfat | exfat) ;;
    ntfs) fs=ntfs3 ;;
    crypto_LUKS) echo "  -> verschlüsselt: erst entsperren, dann Skript erneut starten"; return ;;
    *) echo "  -> nicht einhängbar, nicht eingetragen"; return ;;
  esac
  [[ $uuid =~ ^[A-Za-z0-9-]+$ ]] || { echo "  -> keine gültige UUID, nicht eingetragen"; return; }

  # Kommentare zählen nicht, sonst gilt das Beispiel in desktop/disks.nix als eingetragen
  if cat "$hosts/$host"/*.nix | grep -v '^ *#' | grep -F -- "$uuid" >/dev/null; then
    echo "  -> steht schon bei $host, nichts geändert"; return
  fi

  [ "$(get TYPE "$part")" != crypt ] || echo "  -> verschlüsselt: braucht zusätzlich boot.initrd.luks.devices, siehe README Schritt 3"

  name=$(tr -cs 'A-Za-z0-9_-' '-' <<<"$label" | sed 's/^-*//; s/-*$//')
  name=${name:-${uuid:0:8}}
  # Gleicher Name doppelt: Nix würde eine der beiden Platten stillschweigend weglassen
  ! grep -qF "\"/mnt/$name\"" "$file" || name+=-${uuid:0:8}
  add "    {
      mountPoint = \"/mnt/$name\";
      uuid = \"$uuid\";
      fsType = \"$fs\";
    }"
  echo "  -> eingetragen als /mnt/$name"
}

# Typ "disk" ohne zram (RAM-Swap) und leere Kartenleser
lsblk -dnbpo NAME,TYPE,SIZE | awk '$2 == "disk" && $3 > 0 && $1 !~ /zram/ {print $1}' | while read -r disk; do
  kind=SSD
  [ "$(get ROTA "$disk")" = 0 ] || kind="HDD (oder USB-Gerät)"
  echo "== $disk: $(get MODEL "$disk")"
  echo "  Größe: $(get SIZE "$disk"), Typ: $kind, Anschluss: $(get TRAN "$disk")"
  [ "$(get TRAN "$disk")" != usb ] || echo "  USB-Laufwerk: wird auch eingetragen; bei einem Stick den Eintrag besser wieder löschen"

  # Ohne Partitionen kann das Dateisystem direkt auf der Platte liegen.
  # Nur Endgeräte: Bei entsperrtem LUKS zählt der Inhalt, nicht die Hülle.
  lsblk -nrpo NAME "$disk" | sort -u | while read -r dev; do
    [ "$(lsblk -nrpo NAME "$dev" | wc -l)" -gt 1 ] || block "$dev"
  done
  echo
done
echo "Prüfen mit: git -C $(dirname "$hosts") diff hosts/$host/disks.nix"

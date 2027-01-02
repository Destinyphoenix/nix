#!/usr/bin/env bash
# Zeigt zu jeder Platte ein paar Fakten und je Partition einen fertigen Block
# für hosts/<hostname>/disks.nix. Liest nur, ändert nichts.
# Aufruf: bash ~/nixos/hosts/disks.sh
set -euo pipefail
hosts=$(dirname "$(readlink -f "$0")")

# Ein Feld eines Geräts, ohne Leerzeichen am Rand; mehrere Zeilen mit Leerzeichen getrennt
get() { lsblk -dno "$1" "$2" | xargs -d '\n' | sed 's/^ *//; s/ *$//'; }

block() {
  local part=$1 uuid fs label mounts used name known
  uuid=$(get UUID "$part") fs=$(get FSTYPE "$part") label=$(get LABEL "$part")
  mounts=$(get MOUNTPOINTS "$part") used=$(get FSUSE% "$part")
  echo
  echo "  $part: $(get SIZE "$part"), ${fs:-kein Dateisystem}${label:+, Name \"$label\"}${mounts:+, eingehängt: $mounts}${used:+ ($used belegt)}"

  case "$mounts" in
    "" | /mnt/* | /run/media/* | /media/*) ;;
    *) echo "  -> gehört zum laufenden System, kein Block nötig"; return ;;
  esac
  case "$fs" in
    ext4 | xfs | btrfs | f2fs | vfat | exfat) ;;
    ntfs) fs=ntfs3 ;;
    crypto_LUKS) echo "  -> verschlüsselt: erst entsperren, dann Skript erneut starten"; return ;;
    *) echo "  -> nicht einhängbar, kein Block"; return ;;
  esac
  [[ $uuid =~ ^[A-Za-z0-9-]+$ ]] || { echo "  -> keine gültige UUID, kein Block"; return; }

  known=$(cd "$hosts" && grep -rlF --include='*.nix' -- "$uuid" . | sed 's|^\./||' | xargs) || true
  [ -z "$known" ] || echo "  -> UUID steht schon in: $known"

  [ "$(get TYPE "$part")" != crypt ] || echo "  -> verschlüsselt: braucht zusätzlich boot.initrd.luks.devices, siehe README Schritt 3"

  name=$(tr -cs 'A-Za-z0-9_-' '-' <<<"$label" | sed 's/^-*//; s/-*$//')
  cat <<EOF

    {
      mountPoint = "/mnt/${name:-${uuid:0:8}}";
      uuid = "$uuid";
      fsType = "$fs";
    }
EOF
}

# Typ "disk" ohne zram (RAM-Swap) und leere Kartenleser
lsblk -dnbpo NAME,TYPE,SIZE | awk '$2 == "disk" && $3 > 0 && $1 !~ /zram/ {print $1}' | while read -r disk; do
  kind=SSD
  [ "$(get ROTA "$disk")" = 0 ] || kind="HDD (oder USB-Gerät)"
  echo "== $disk: $(get MODEL "$disk")"
  echo "  Größe: $(get SIZE "$disk"), Typ: $kind, Anschluss: $(get TRAN "$disk")"
  [ "$(get TRAN "$disk")" != usb ] || echo "  USB-Laufwerk: lieber im Dateimanager anklicken statt fest eintragen"

  # Ohne Partitionen kann das Dateisystem direkt auf der Platte liegen.
  # Nur Endgeräte: Bei entsperrtem LUKS zählt der Inhalt, nicht die Hülle.
  lsblk -nrpo NAME "$disk" | sort -u | while read -r dev; do
    [ "$(lsblk -nrpo NAME "$dev" | wc -l)" -gt 1 ] || block "$dev"
  done
  echo
done

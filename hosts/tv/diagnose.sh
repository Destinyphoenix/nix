#!/usr/bin/env bash
# Vorübergehend: Warum reagiert die Steam-Taste nicht? Liest nur, ändert nichts.
# Aufruf am TV: sudo bash ~/nixos/hosts/tv/diagnose.sh
echo "== System: $(uname -r), $(basename "$(readlink -f /run/current-system)" | cut -c34-)"

echo "== Valve-Geräte am USB"
for d in /sys/bus/usb/devices/*/; do
  [ "$(cat "$d/idVendor" 2>/dev/null)" = 28de ] && echo "$(cat "$d/idProduct") $(cat "$d/product" 2>/dev/null)"
done

echo "== hidraw (Valve) und wer es offen hat"
for h in /sys/class/hidraw/*; do
  grep -qi ':0*28de:' "$h/device/uevent" 2>/dev/null || continue
  dev=/dev/$(basename "$h")
  users=$(for f in /proc/[0-9]*/fd/*; do
    [ "$(readlink "$f" 2>/dev/null)" = "$dev" ] && cat "$(dirname "$(dirname "$f")")/comm"
  done | sort -u | tr '\n' ' ')
  echo "$dev $(sed -n 's/^DRIVER=//p' "$h/device/uevent") offen: ${users:-niemand}"
done

echo "== Prozesse"
for p in plasma-bigscreen-inputhandler kded6 steam xdg-desktop-portal; do
  pid=$(pgrep -u steam -f "(^|/)\.?$p" | head -1)
  echo "$p: ${pid:-läuft nicht} $([ -n "$pid" ] && tr '\0' '\n' <"/proc/$pid/environ" | grep '^PLASMA_PLATFORM=')"
done

echo "== Log"
journalctl -b --no-pager -o cat _UID="$(id -u steam)" |
  grep -iE 'inputhandler|gamepad|suppression|remote desktop|mediacenter|kded_plasma_bigscreen' | tail -25

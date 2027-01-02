# Markdown in Zed: Links prüfen und vervollständigen (marksman), Stil prüfen
# (rumdl) und Bilder aus der Zwischenablage einfügen (Leertaste p i).
#
# Ergänzt nur die bestehende Zed-Config aus hm-modules/zed/zed.nix – Listen
# werden von HM zusammengeführt.
{ pkgs, lib, ... }:

let
  taskName = "Bild aus Zwischenablage einfügen";

  # Zed-Tasks können nichts am Cursor einfügen. Deshalb speichert der Task die
  # Datei, das Skript ergänzt den Link auf der Platte, und Zed lädt sie neu.
  # ZED_FILE und ZED_ROW setzt Zed.
  paste-image = pkgs.writeShellApplication {
    name = "zed-paste-image";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.gnugrep
      pkgs.wl-clipboard
      pkgs.libnotify
      pkgs.gawk
      pkgs.gnused
    ];
    text = ''
      fail() {
        notify-send "Zed: Bild einfügen" "$1" || true
        echo "$1" >&2
        exit 1
      }

      types=$(wl-paste --list-types 2>/dev/null) || fail "Zwischenablage ist leer"
      for ext in png jpeg webp gif none; do
        grep -qx "image/$ext" <<<"$types" && break
      done
      [ "$ext" != none ] || fail "Kein Bild in der Zwischenablage"

      dir=$(dirname "$ZED_FILE")
      image="img/$(date +%Y-%m-%d_%H%M%S).$ext"
      mkdir -p "$dir/img"
      wl-paste --type "image/$ext" >"$dir/$image" || {
        rm -f "$dir/$image"
        fail "Bild konnte nicht gespeichert werden"
      }

      # Unter der Cursorzeile einfügen; sed kann nichts hinter das Dateiende setzen
      if [ "$ZED_ROW" -le "$(awk 'END { print NR }' "$ZED_FILE")" ]; then
        sed -i --follow-symlinks "''${ZED_ROW}a ![]($image)" "$ZED_FILE"
      else
        echo "![]($image)" >>"$ZED_FILE"
      fi
    '';
  };
in
{
  programs.zed-editor = {
    extensions = [
      "marksman"
      "rumdl"
    ];

    # Aus nixpkgs statt Download durch die Extensions.
    extraPackages = [
      pkgs.marksman
      pkgs.rumdl
    ];

    userTasks = [
      {
        label = taskName;
        command = lib.getExe paste-image;
        save = "current";
        reveal = "never";
        hide = "always"; # Fehler kommen als Benachrichtigung
      }
    ];

    userKeymaps = [
      {
        context = "VimControl && extension == md";
        bindings."space p i" = [
          "task::Spawn"
          { task_name = taskName; }
        ];
      }
    ];
  };
}

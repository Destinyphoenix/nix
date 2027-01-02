{
  config,
  lib,
  pkgs,
  ...
}:
# Quick reference for sway's modifier names:

# Mod1 = Alt
# Mod4 = Super/Windows key (your $mainMod)
# Shift = Shift (used as-is, no Mod number)
# Ctrl/Control = Ctrl (also used as-is)

# Sway – portiert aus der bestehenden hyprland.conf.
# Enthält zusätzlich Idle-Management (swayidle) und Screen-Lock (swaylock)
# als Ersatz für hypridle/hyprlock – bewusst gebündelt in diesem Modul.
let
  swaylock = lib.getExe config.programs.swaylock.package;
  swaymsg = "${pkgs.sway}/bin/swaymsg";
  makoctl = lib.getExe' config.services.mako.package "makoctl";
  systemctl = "${lib.getBin pkgs.systemd}/bin/systemctl";

  # Super+L: sperren, dann ohne Eingabe nach 5 s Bildschirm aus, nach 3 min
  # Suspend (nicht bei Wachhalten). Eigene swayidle-Instanz, die nur so lange lebt wie swaylock –
  # die normalen Idle-Zeiten aus swayidle.nix bleiben unberührt.
  lockScreen = pkgs.writeShellScript "lock-screen" ''
    # schon gesperrt -> nicht noch eine Instanz starten
    ${pkgs.procps}/bin/pgrep -x swaylock >/dev/null && exit 0

    ${lib.getExe config.services.swayidle.package} \
      timeout 5 "${swaymsg} 'output * power off'" \
      resume "${swaymsg} 'output * power on'" \
      timeout 180 "${systemctl} --user -q is-active keep-awake || ${systemctl} suspend" &
    idle=$!
    trap 'kill "$idle"' EXIT

    # ohne -f: blockiert bis zum Entsperren
    ${swaylock}
  '';

  # Alt+Tab: blättert durch alle Fenster der sichtbaren Workspaces, am Ende
  # eines Bildschirms weiter auf dem nächsten (links -> rechts). `focus next`
  # kann das nicht, es bleibt in der Tab-Gruppe. Argument: 1 vor, -1 zurück.
  cycleWindows = pkgs.writeShellScript "cycle-windows" ''
    id=$(${swaymsg} -t get_tree | ${lib.getExe pkgs.jq} --argjson step "$1" '
      [ [ .nodes[] | select(.current_workspace) ] | sort_by(.rect.x, .rect.y)[]
        | .current_workspace as $ws | .nodes[] | select(.name == $ws)
        | recurse(.nodes[], .floating_nodes[]) | select(.pid) ]
      | (map(.focused) | index(true)) as $i
      | if length == 0 then empty
        elif $i == null then .[0].id
        else .[($i + $step) % length].id end')
    [ -z "$id" ] || ${swaymsg} "[con_id=$id] focus"
  '';

  # Startet ein tofi-Menü und hält die Super-Leiste (swaybar.nix) solange
  # verborgen. Sonst verschwindet sie beim Loslassen von Super auf allen
  # Bildschirmen, und Sway 1.12 nimmt tofi dabei den Tastaturfokus weg
  # (arrange_layers setzt has_exclusive_layer für jeden Output zurück).
  menu = pkgs.writeShellScript "menu" ''
    trap '${swaymsg} bar bar-full mode hide' EXIT
    ${swaymsg} bar bar-full mode invisible
    "$@"
  '';

  # Leisten-Symbole für Wachhalten/Nicht stören sofort aktualisieren
  # (signal = 4 in swaybar.nix).
  refreshBar = "${pkgs.procps}/bin/pkill -RTMIN+4 i3status-rs";

  # Wachhalten an/aus: keep-awake.service und swayidle.service schließen sich
  # gegenseitig aus (Conflicts in swayidle.nix), der Start des einen beendet
  # den anderen.
  keepAwake = pkgs.writeShellScript "keep-awake" ''
    if ${systemctl} --user -q is-active keep-awake; then
      ${systemctl} --user start swayidle
    else
      ${systemctl} --user start keep-awake
    fi
    ${refreshBar}
  '';
  doNotDisturb = pkgs.writeShellScript "do-not-disturb" ''
    ${makoctl} mode -t do-not-disturb
    ${refreshBar}
  '';
in
{
  imports = [
    ./swayidle.nix
    ./swaylock.nix
    ./swaybar.nix
    ./mako.nix
    ./satty.nix
    ./wallpaper.nix
    ./../yazi.nix
  ];
  wayland.windowManager.sway = {
    enable = true;

    config = {
      modifier = "Mod4"; # SUPER als Haupt-Modifikator ($mainMod)
      terminal = "kitty";

      # Fenster mit SUPER + Maus verschieben (LMB) / vergrößern (RMB).
      # Entspricht deinen Hyprland-Binds  bindm mouse:272 / mouse:273.
      floating.modifier = "Mod4";

      # HM setzt sonst "no" -> Super+Pfeil bliebe am letzten Fenster stehen.
      focus.wrapping = "yes";

      window = {
        border = 2;
        titlebar = false;
      };
      gaps = {
        inner = 8; # 5
        outer = 4; # 20
      };

      input = {
        "type:keyboard" = {
          xkb_layout = "de";
          # Ohne Tottasten: "^" wird direkt getippt (nötig für tofi-calculator,
          # tofi kann keine Dead-Key-Sequenzen zusammensetzen)
          xkb_variant = "nodeadkeys";
          #xkb_options = "caps:swapescape";
        };
        "type:touchpad" = {
          natural_scroll = "disabled"; # natural_scroll = false
        };
      };

      # Bar (swaybar + i3status-rust) liegt in ./swaybar.nix.

      # exec-once aus der hyprland.conf.
      # hypridle entfällt -> läuft jetzt als services.swayidle (unten).
      # Falls waybar bei dir als systemd-user-Service läuft, hier entfernen.
      startup = [
        { command = "swaysome init"; }

        #{ command = "waybar"; }
        #  { command = "nm-applet --indicator"; }
      ];

      # Ersetzt die Sway-Standardbindings vollständig durch die
      # Hyprland-Belegung. (D.h. sway-Defaults wie reload/resize-mode/
      # split entfallen – deine hyprland.conf hatte diese ebenfalls nicht.
      # Mit lib.mkOptionDefault statt einer direkten Zuweisung ließen sie
      # sich zusätzlich behalten.)
      keybindings = {
        # --- Programme ---
        "Mod4+q" = "exec kitty"; # $terminal
        "Mod4+c" = "kill"; # killactive
        "Mod4+m" = "exit"; # exit
        "Mod4+e" = "exec nautilus"; # $fileManager
        #"Mod4+Shift+e" = "exec kitty --title yazi -e yazi"; # terminal Dateimanager
        "Mod4+Shift+e" = "exec kitty --class yazi --title yazi -e yazi"; # terminal Dateimanager, floatend
        "Mod4+v" = "floating toggle"; # togglefloating
        "Mod4+r" = "exec ${menu} tofi-drun --drun-launch=true"; # $menu
        "Mod4+b" = "exec brave"; # Flags (u. a. password-store) in hm-modules/brave.nix
        "Mod4+f" = "fullscreen"; # fullscreen, 0
        "Mod4+n" = "exec ${menu} networkmanager_dmenu"; # WLAN-Picker (tofi)
        # Mod4+p (pseudo, dwindle) hat kein Sway-Äquivalent -> entfällt

        # --- Fokus (deine Belegung: j = hoch, k = runter) ---
        "Mod4+Left" = "focus left";
        "Mod4+Right" = "focus right";
        "Mod4+Up" = "focus up";
        "Mod4+Down" = "focus down";

        # --- Super+Tab schaltet Tabs an/aus, Alt+Tab blättert durch Fenster ---
        "Mod4+Tab" = "layout toggle tabbed split";
        "Mod1+Tab" = "exec ${cycleWindows} 1";
        "Mod1+Shift+Tab" = "exec ${cycleWindows} -1";

        # --- Workspace wechseln (swaysome: pro Output namespaced) ---
        "Mod4+1" = "exec swaysome focus 1";
        "Mod4+2" = "exec swaysome focus 2";
        "Mod4+3" = "exec swaysome focus 3";
        "Mod4+4" = "exec swaysome focus 4";
        "Mod4+5" = "exec swaysome focus 5";
        "Mod4+6" = "exec swaysome focus 6";
        "Mod4+7" = "exec swaysome focus 7";
        "Mod4+8" = "exec swaysome focus 8";
        "Mod4+9" = "exec swaysome focus 9";
        "Mod4+0" = "exec swaysome focus 0";

        # --- Fenster auf Workspace verschieben (swaysome) ---
        "Mod4+Shift+1" = "exec swaysome move 1";
        "Mod4+Shift+2" = "exec swaysome move 2";
        "Mod4+Shift+3" = "exec swaysome move 3";
        "Mod4+Shift+4" = "exec swaysome move 4";
        "Mod4+Shift+5" = "exec swaysome move 5";
        "Mod4+Shift+6" = "exec swaysome move 6";
        "Mod4+Shift+7" = "exec swaysome move 7";
        "Mod4+Shift+8" = "exec swaysome move 8";
        "Mod4+Shift+9" = "exec swaysome move 9";
        "Mod4+Shift+0" = "exec swaysome move 0";

        # --- Multi-Monitor (swaysome) ---
        "Mod4+Mod1+1" = "exec swaysome focus-group 1";
        "Mod4+Mod1+2" = "exec swaysome focus-group 2";
        "Mod4+Mod1+3" = "exec swaysome focus-group 3";
        "Mod4+Mod1+o" = "exec swaysome workspace-group-next-output";
        # --- Fenster in andere Output-Gruppe verschieben (swaysome) ---
        "Mod4+Mod1+Shift+1" = "exec swaysome move-to-group 0";
        "Mod4+Mod1+Shift+2" = "exec swaysome move-to-group 1";
        "Mod4+Mod1+Shift+3" = "exec swaysome move-to-group 2";
        # --- Scratchpad (magic) ---
        "Mod4+s" = "scratchpad show"; # togglespecialworkspace magic
        "Mod4+Shift+s" = "move scratchpad"; # movetoworkspace special:magic

        # --- Durch Workspaces blättern ---
        "Mod4+Shift+l" = "workspace next"; # workspace e+1
        "Mod4+Shift+h" = "workspace prev"; # workspace e-1

        # --- Farbtemperatur (gammastep statt hyprsunset) ---
        "Mod4+F9" = "exec gammastep -x"; # identity / Filter aus
        "Mod4+F10" = "exec gammastep -O 4000"; # manuell warm

        "Mod4+l" = "exec ${lockScreen}";
        "Mod4+Shift+b" = "exec ${menu} tofi-bluetooth"; # Bluetooth-Picker (tofi)
        "Mod4+Shift+a" = "exec ${menu} tofi-audio-output";
        "Mod4+Shift+m" = "exec ${menu} tofi-audio-input";
        "Mod4+Shift+v" = "exec ${menu} tofi-video-input";
        "Mod4+Shift+c" = "exec ${menu} tofi-calculator";
        "Mod4+Shift+q" = "exec ${menu} tofi-websearch";
        "Mod4+t" = "exec ${menu} tofi-task"; # neuer Super-Productivity-Task

        # --- Benachrichtigungen (mako) ---
        "Mod4+x" = "exec ${makoctl} dismiss"; # oberste schließen
        "Mod4+Shift+x" = "exec ${makoctl} dismiss --all"; # alle schließen
        "Mod4+Ctrl+x" = "exec ${makoctl} restore"; # letzte wiederherstellen
        "Mod4+d" = "exec ${doNotDisturb}"; # Nicht stören an/aus

        "Mod4+Shift+i" = "exec ${keepAwake}"; # Wachhalten an/aus

        "Mod4+a" = "exec kitty --class claude  --directory ~/Documents/Info --title claude -e claude";
        #command = "${swaylock} -f";
      };
    };

    # Binds, die Sway-Flags (--locked) oder Shell-Pipes brauchen und sich
    # daher schlecht über das keybindings-Attribut abbilden lassen.
    # --locked bildet dein Hyprland-Flag "l" ab (wirkt auch im Sperrbild-
    # schirm); die Wiederholung beim Halten (Flag "e") ist in Sway Standard.
    extraConfig = ''
      # externe Monitor-Helligkeit (ddcutil), SUPER+ALT+Hoch/Runter
      bindsym --locked Mod4+Mod1+Up   exec ddcutil setvcp 10 +10
      bindsym --locked Mod4+Mod1+Down exec ddcutil setvcp 10 -10

      # Bildschirmhelligkeit (Laptop)
      bindsym --locked XF86MonBrightnessUp   exec brightnessctl s +5%
      bindsym --locked XF86MonBrightnessDown exec brightnessctl s 5%-

      # Lautstärke / Mikrofon
      bindsym --locked XF86AudioRaiseVolume exec wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+
      bindsym --locked XF86AudioLowerVolume exec wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-
      bindsym --locked XF86AudioMute        exec wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle
      bindsym --locked XF86AudioMicMute     exec wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle

      # Medientasten (playerctl), auch im Sperrbildschirm
      bindsym --locked XF86AudioNext  exec playerctl next
      bindsym --locked XF86AudioPause exec playerctl play-pause
      bindsym --locked XF86AudioPlay  exec playerctl play-pause
      bindsym --locked XF86AudioPrev  exec playerctl previous

      # Screenshot: Region -> Zwischenablage (ersetzt hyprshot -m region)
      bindsym Print exec grim -g "$(slurp)" - | wl-copy
      # Screenshot: Region -> Zeichnen in satty
      bindsym Shift+Print exec grim -g "$(slurp)" - | satty --filename -
      for_window [app_id="^com.gabm.satty$"] floating enable

      # yazi
      for_window [app_id="^yazi$"] floating enable
        for_window [app_id="^yazi$"] resize set 900 640
        for_window [app_id="^yazi$"] move position center
        for_window [app_id="^yazi$"] border pixel 2

      # claude
        for_window [app_id="^claude$"] floating enable
              for_window [app_id="^claude$"] resize set 1100 720
              for_window [app_id="^claude$"] move position center
    '';
  };
  # Werkzeuge, die die Bindings/Autostarts/Lock aufrufen.
  # kitty, nautilus, waybar, tofi und brave werden als bereits anderswo
  # verwaltet angenommen – falls nicht, hier ergänzen.
  home.packages = with pkgs; [
    grim
    slurp
    wl-clipboard
    gammastep
    brightnessctl
    ddcutil
    playerctl
    kitty
    nautilus
    tofi
    swaysome
    fastfetch

    # --- waylock (zum Testen als swaylock-Alternative) ---
    # waylock
    # Danach in services.swayidle oben die Lock-Befehle umstellen auf:
    #   "${pkgs.waylock}/bin/waylock -fork-on-lock"
    # und security.pam.services.waylock im NixOS-Modul aktivieren.
  ];

}

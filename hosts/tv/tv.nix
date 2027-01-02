# hosts/tv/tv.nix
#
# Multimedia-PC am Fernseher: startet nach dem Login in Plasma Bigscreen
# (große Kacheln), bedient wird alles mit dem Steam Controller (2026).
{ pkgs, lib, ... }:
let
  # Im Paket statt pro Kachel, damit auch Braves eigenes Symbol KWallet nutzt.
  bravePackage = pkgs.brave.override { commandLineArgs = "--password-store=kwallet6"; };
  brave = "${lib.getExe bravePackage} --start-fullscreen";

  # Web-Apps, die man in den Bigscreen-Einstellungen anlegt, starten unter diesem
  # Namen Bigscreens eigenen Mini-Browser. Hier stattdessen Brave (letztes
  # Argument = Adresse, evtl. ohne https://).
  webappInBrave = lib.hiPrio (
    pkgs.writeShellScriptBin "plasma-bigscreen-webapp" ''
      url="''${@: -1}"
      case "$url" in *://*) ;; *) url="https://$url" ;; esac
      exec ${brave} --app="$url"
    ''
  );

  # Streaming-Dienst als Brave-App-Fenster im Vollbild.
  streamingApp =
    {
      name,
      title,
      host,
      icon,
    }:
    {
      inherit name title icon;
      package = pkgs.makeDesktopItem {
        inherit name icon;
        desktopName = title;
        exec = "${brave} --app=https://${host}/";
        categories = [ "AudioVideo" ];
        # Fensterkennung von Brave – so holt die Kachel eine laufende App nach
        # vorn, statt sie doppelt zu öffnen.
        startupWMClass = "brave-${host}__-Default";
      };
    };

  # Stabiler Pfad statt Store-Pfad: Bigscreen kopiert ihn beim Ändern der
  # Favoriten nach ~/.config, wo ein Store-Pfad nach der GC ins Leere zeigt.
  papirus = "/run/current-system/sw/share/icons/Papirus/64x64/apps";

  # Kacheln in Anzeigereihenfolge; `name` = Name der .desktop-Datei.
  tiles = [
    {
      name = "steam-bigpicture";
      title = "Steam Big Picture";
      icon = "steam";
      package = pkgs.makeDesktopItem {
        name = "steam-bigpicture";
        desktopName = "Steam Big Picture";
        exec = "steam -gamepadui";
        icon = "steam";
        categories = [ "Game" ];
      };
    }
    (streamingApp {
      name = "netflix";
      title = "Netflix";
      host = "www.netflix.com";
      icon = "${papirus}/netflix.svg";
    })
    (streamingApp {
      name = "disney-plus";
      title = "Disney+";
      host = "www.disneyplus.com";
      icon = "video-television"; # Papirus hat kein Disney+-Logo
    })
    (streamingApp {
      name = "prime-video";
      title = "Prime Video";
      host = "www.primevideo.com";
      icon = "${papirus}/amazon.svg";
    })
    {
      name = "spotify";
      title = "Spotify";
      icon = "spotify-client";
      package = pkgs.spotify;
    }
  ];
in
{
  services.desktopManager.plasma6.enable = true;
  services.displayManager = {
    sddm = {
      enable = true;
      wayland.enable = true;
    };
    sessionPackages = [ pkgs.kdePackages.plasma-bigscreen ];
    # Ausweg bei Problemen mit Bigscreen: "plasma" (normaler Desktop)
    defaultSession = "plasma-bigscreen-wayland";
    # Kein Auto-Login: Erst das Login-Passwort entsperrt KWallet, sonst warten
    # z. B. Spotify und Brave auf dessen Passwort.
  };

  environment.systemPackages = [
    # Zusätzlich zu sessionPackages nötig, sonst bleibt der Bildschirm schwarz
    pkgs.kdePackages.plasma-bigscreen
    # Bigscreen lädt dessen QML-Modul; die Firewall bleibt zu
    pkgs.kdePackages.kdeconnect-kde
    bravePackage
    webappInBrave
    pkgs.papirus-icon-theme # Kachel-Logos
  ]
  ++ map (tile: tile.package) tiles;

  # Deutsche Tastatur am Login-Bildschirm; für die TV-Oberfläche siehe kxkbrc.
  services.xserver.xkb.layout = "de";

  # Brave ist der einzige Browser, damit auch Links dort landen.
  programs.firefox.enable = lib.mkForce false;

  # Brave nativ unter Wayland, sonst erscheint dort keine Bildschirmtastatur.
  environment.sessionVariables.NIXOS_OZONE_WL = "1";

  # Kein Autostart (Variante dafür unten): Bigscreen schaltet seine Controller-Steuerung
  # ab, solange ein anderes Programm (z. B. Steam) den Controller offen hat.
  programs.steam = {
    enable = true;
    extraCompatPackages = [ pkgs.proton-ge-bin ];
  };

  # Der Treiber für den Steam Controller (2026) kam erst mit Linux 7.3.
  boot.kernelPackages = pkgs.linuxPackages_latest;

  environment.etc = {
    # Vorgabe für die Favoriten-Zeile; am Fernseher änderbar, die Änderung
    # landet in ~/.config/bigscreen-favs und hat dann Vorrang.
    "xdg/bigscreen-favs".text = lib.concatStrings (
      lib.imap0 (i: tile: ''
        [Favs][${toString i}]
        storageId=${tile.name}.desktop
        name=${tile.title}
        icon=${tile.icon}

      '') tiles
    );

    # Deutsches Layout für angeschlossene Tastaturen ...
    "xdg/kxkbrc".text = ''
      [Layout]
      LayoutList=de
      Use=true
    '';
    # ... und für die Bildschirmtastatur
    "xdg/plasmakeyboardrc".text = ''
      [General]
      enabledLocales=de_DE
    '';
    # Bigscreen sucht die Bildschirmtastatur unter /usr/share, das gibt es auf
    # NixOS nicht. [$i] = von Bigscreen nicht überschreibbar.
    "xdg/kwinrc".text = ''
      [Wayland]
      InputMethod[$i]=/run/current-system/sw/share/applications/org.kde.plasma.keyboard.desktop
    '';

    # Keine Bildschirmsperre: Mit dem Controller lässt sich kein Passwort eingeben.
    "xdg/kscreenlockerrc".text = ''
      [Daemon]
      Autolock=false
      LockOnResume=false
    '';

    # Steam beim Login still starten: Dann gilt überall Steams Desktop-Belegung
    # (Trackpads als Maus) statt der von Bigscreen. Zum Aktivieren
    # einkommentieren und oben in der Steam-Kachel `steam -gamepadui` durch
    # `steam steam://open/bigpicture` ersetzen (Steam läuft dann ja schon).
    # "xdg/autostart/steam-silent.desktop".text = ''
    #   [Desktop Entry]
    #   Type=Application
    #   Name=Steam (Hintergrund)
    #   Exec=steam -silent
    # '';
  };
}

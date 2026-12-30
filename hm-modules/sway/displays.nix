# Display-Management — Monitor-Layout GUI (nwg-displays) + automatisches
# Profil-Switching (kanshi).
#
# nwg-displays: GTK-Oberfläche zum interaktiven Anordnen/Skalieren/Drehen
# von Outputs unter wlroots-Compositors (sway). Rein imperativ bedient,
# aber notwendig: Monitor-Positionen per Maus zu ziehen ist schneller als
# Koordinaten zu erraten. Schreibt beim Speichern automatisch ein
# kanshi-kompatibles Profil nach ~/.config/kanshi/config – das läuft dann
# wieder deklarativ über services.kanshi weiter.
#
# kanshi: wechselt automatisch zwischen den unten definierten Profilen,
# sobald sich die angeschlossenen Outputs ändern (z. B. Laptop-Deckel auf/
# zu, externer Monitor an-/abgesteckt). Output-Namen (eDP-1, DP-1, ...)
# und die Auflösung/Position sind Platzhalter — echte Werte per
#   swaymsg -t get_outputs
# ermitteln und hier eintragen, oder einfach nwg-displays einmal
# durchlaufen lassen und das generierte Profil übernehmen.
{
  config,
  pkgs,
  hostname,
  ...
}:

{
  home.packages = [
    pkgs.nwg-displays
  ];

  # Ein `swaymsg reload` (macht Home Manager automatisch, sobald sich die
  # sway-Config beim Switch ändert) setzt alle Outputs auf die sway-Defaults
  # zurück. kanshi merkt davon nichts, weil sich die angeschlossenen Outputs
  # nicht ändern – daher das Profil nach jedem (Re-)Load erneut anwenden.
  wayland.windowManager.sway.config.startup = [
    {
      command = "${config.services.kanshi.package}/bin/kanshictl reload";
      always = true;
    }
  ];

  services.kanshi = {
    enable = true;
    settings =
      if hostname == "laptop" then
        [
          {
            profile.name = "undocked";
            profile.outputs = [
              {
                criteria = "eDP-1";
                status = "enable";
                scale = 1.0;
              }
            ];
          }
          {
            # Lenovo-Dockingstation: nur der externe Monitor, Laptop-Panel
            # aus. Monitor per Name statt Port, da sich die DP-Nummer am
            # Dock ändern kann.
            profile.name = "dock";
            profile.outputs = [
              {
                criteria = "eDP-1";
                status = "disable";
              }
              {
                criteria = "iiyama Corporation PL2770H 0x00000027";
                status = "enable";
                position = "0,0";
              }
            ];
          }
          {
            # Dockingstation mit beiden Monitoren: iiyama links, ASUS
            # rechts, Laptop-Panel aus.
            profile.name = "dock-dual";
            profile.outputs = [
              {
                criteria = "eDP-1";
                status = "disable";
              }
              {
                criteria = "iiyama Corporation PL2770H 0x00000027";
                status = "enable";
                position = "0,0";
              }
              {
                criteria = "ASUSTek COMPUTER INC ASUS VP28U 0x0001A56B";
                status = "enable";
                # 4K@60 plus iiyama lehnt die Grafikkarte über das Dock ab (per
                # wlr-randr --dryrun geprüft); 4K ginge hier nur mit 30 Hz.
                mode = "2560x1440@59.951Hz";
                scale = 1.0;
                position = "1920,0"; # = Breite des iiyama
              }
            ];
          }
          {
            # Dockingstation nur mit dem ASUS: volle 4K-Auflösung.
            profile.name = "dock-asus";
            profile.outputs = [
              {
                criteria = "eDP-1";
                status = "disable";
              }
              {
                criteria = "ASUSTek COMPUTER INC ASUS VP28U 0x0001A56B";
                status = "enable";
                mode = "3840x2160@59.996Hz";
                scale = 2.0;
                position = "0,0";
              }
            ];
          }
          {
            # Wie dock-triple, aber der linke iiyama steckt am HDMI-Port des
            # Laptops: entlastet das Dock, der ASUS schafft so 1440p. Muss vor
            # dock-triple stehen, dessen "*" sonst auch HDMI-A-1 erfasst.
            profile.name = "dock-triple-hdmi";
            profile.outputs = [
              {
                criteria = "eDP-1";
                status = "disable";
              }
              {
                criteria = "HDMI-A-1";
                status = "enable";
                position = "0,0";
              }
              {
                criteria = "ASUSTek COMPUTER INC ASUS VP28U 0x0001A56B";
                status = "enable";
                mode = "2560x1440@59.951Hz"; # Grund siehe dock-dual
                scale = 1.0;
                position = "1920,0";
              }
              {
                criteria = "*"; # der iiyama am Dock
                status = "enable";
                position = "4480,0"; # = 1920 (iiyama) + 2560 (ASUS)
              }
            ];
          }
          {
            # Dockingstation mit drei Monitoren: iiyama links, ASUS mittig,
            # zweiter iiyama rechts, Laptop-Panel aus.
            profile.name = "dock-triple";
            profile.outputs = [
              {
                criteria = "eDP-1";
                status = "disable";
              }
              {
                criteria = "iiyama Corporation PL2770H 0x00000027";
                status = "enable";
                position = "0,0";
              }
              {
                criteria = "ASUSTek COMPUTER INC ASUS VP28U 0x0001A56B";
                status = "enable";
                # Mehr als 1080p lehnt die Grafikkarte mit zwei iiyamas am Dock ab;
                # der rechte Monitor fiel dann auf 1280x1024 zurück.
                mode = "1920x1080@60Hz";
                scale = 1.0;
                position = "1920,0";
              }
              {
                criteria = "*"; # dritter Monitor, egal an welchem Port
                status = "enable";
                position = "3840,0"; # = 1920 (iiyama) + 1920 (ASUS)
              }
            ];
          }
          {
            profile.name = "docked";
            profile.outputs = [
              {
                criteria = "eDP-1"; # Laptop-Panel, unten
                status = "enable";
                # Y = Höhe des externen Monitors (unten drunter platziert).
                # Falls der externe Monitor nicht 1080px hoch ist, hier
                # anpassen (siehe Kommentar unten bei DP-1).
                position = "0,1080";
              }
              {
                criteria = "DP-1"; # externer Monitor, oben, zentriert.
                # Platzhalter — echten Namen per `swaymsg -t get_outputs`
                # prüfen und anpassen.
                status = "enable";
                # Zentrierung: X-Offset = (eigene Breite − Panel-Breite) / 2.
                # Bei gleicher Breite (hier: beide 1920) ist der Offset 0.
                # Falls der externe Monitor breiter/schmäler als das
                # Laptop-Panel ist, X entsprechend anpassen, damit er
                # mittig über eDP-1 sitzt statt bündig links.
                position = "0,0";
              }
            ];
          }
        ]
      else if hostname == "desktop" then
        [
          {
            # Feste 3-Monitor-Anordnung: HDMI-A-1 (links) — DP-1 (mittig)
            # — DP-3 (rechts, hochkant). Namen per `swaymsg -t get_outputs`
            # verifiziert (ändern sich normalerweise nicht, solange die
            # Kabel an denselben Ports bleiben).
            profile.name = "desktop";
            profile.outputs = [
              {
                criteria = "HDMI-A-1";
                status = "enable";
                position = "0,0";
              }
              {
                criteria = "DP-1";
                status = "enable";
                position = "1920,0";
                scale = 2.0;
              }
              {
                criteria = "DP-3";
                status = "enable";
                # Hochkant, nach links (gegen den Uhrzeigersinn) gedreht.
                # Falls die Ausrichtung falsch rum ist: auf "90" wechseln
                # (dreht stattdessen nach rechts/im Uhrzeigersinn).
                transform = "270";
                # 3840 = Summe der logischen Breiten von HDMI-A-1 (1920)
                # + DP-1 (1920), damit DP-3 direkt rechts daran anschließt.
                position = "3840,0";
              }
            ];
          }
        ]
      else
        [
          {
            profile.name = "default";
            profile.outputs = [
              {
                criteria = "*";
                status = "enable";
              }
            ];
          }
        ];
  };
}

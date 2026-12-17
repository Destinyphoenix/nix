# hosts/<hostname>/hm-modules.nix
#
# NUR Ergänzungen zu defaultHomeModules – kein Ersatz! Wird in flake.nix
# per `hostHmModules ++ defaultHomeModules` (siehe mkHost,
# useDefaultValues) zusammengeführt.
#
# Bei useDefaultValues = true  (Standard): diese Liste kommt ZUSÄTZLICH
#   zu defaultHomeModules dazu.
# Bei useDefaultValues = false: nur diese Liste zählt, defaultHomeModules
#   fällt komplett weg – dann hier ggf. auch Basis-Module manuell
#   reinkopieren.
#
# Pfade sind relativ zu diesem Ordner (hosts/<hostname>/), daher ../../
# zurück zur Repo-Wurzel. Leere Liste [ ] ist ein gültiger Inhalt, falls
# ein Host gar keine Ergänzungen braucht.

[
  # Beispiel: zusätzliches HM-Modul nur für diesen Host
  # ../../hm-modules/dark-mode.nix

  # Inline-Overrides / enable-Regeln nur für diesen Host (nutzt z.B. das
  # options.terminal.enable-Pattern aus hm-modules/terminal.nix):
  # {
  #   terminal.enable = false;
  # }

  ../../hm-modules/sway/displays.nix
  # LaTeX: Zed + texlab + Zathura
  ../../hm-modules/zed/latex.nix

  # Präsentationen mit Presenter-Ansicht (pdfpc + Sway-Regeln)
  ../../hm-modules/pdfpc.nix

  # Neuer Super-Productivity-Task per tofi (Super+T)
  ../../hm-modules/tofi/task.nix

  # UML-Modellierung (Visual Paradigm CE)
  #../../hm-modules/visual-paradigm.nix

  # PlantUML mit Live-Vorschau (puml-watch)
  ../../hm-modules/zed/plantuml.nix

  (
    { pkgs, ... }:
    {
      # Akku-Benachrichtigungen über mako; nur hier, da batsignal ohne Akku abbricht.
      services.batsignal.enable = true;

      home.packages = with pkgs; [
        traceroute
        inetutils # telnet-Client (nur Client, kein telnetd)
        ncdu
        libreoffice
        #vivaldi
        #vscode-fhs
        super-productivity
      ];
    }
  )
]

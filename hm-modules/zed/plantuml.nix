# PlantUML mit Live-Vorschau (Zed-Begleiter): in Zed schreiben, `puml-watch datei.puml`
# im Terminal starten. entr rendert bei jedem Speichern neu, imv lädt das
# Bild bei Änderungen auf der Platte selbst nach.
{ pkgs, ... }:

let
  puml-watch = pkgs.writeShellApplication {
    name = "puml-watch";
    runtimeInputs = [
      pkgs.plantuml
      pkgs.entr
      pkgs.imv
    ];
    text = ''
      src="''${1:?Nutzung: puml-watch datei.puml}"
      # shortcut: PNG statt SVG, weil PlantUML-SVGs transparent sind und auf
      # imvs schwarzem Hintergrund unlesbar wären; bei Bedarf SVG + imv -b.
      # shortcut: Bildname = Dateiname; ein Name hinter @startuml wird ignoriert.
      out="''${src%.*}.png"

      plantuml -tpng "$src"
      imv "$out" &
      viewer=$!
      trap 'kill "$viewer" 2>/dev/null' EXIT

      # -p: nicht sofort rendern (ist oben schon passiert), nur bei Änderungen;
      # -n: ohne TTY lauffähig (z. B. aus einem Launcher heraus)
      echo "$src" | entr -np plantuml -tpng /_
    '';
  };
in
{
  home.packages = [
    pkgs.plantuml
    puml-watch
  ];
}

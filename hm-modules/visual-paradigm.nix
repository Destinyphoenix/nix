# Visual Paradigm Community Edition (UML-Modellierung).
#
# Zwei Workarounds per Wrapper in bin/:
# - Der install4j-Launcher löst relative Symlinks falsch auf (cd ins Leere,
#   falsche Edition, Abbruch) – der Wrapper ruft das Skript absolut auf.
#   Kann raus, sobald nixpkgs die Links selbst absolut setzt.
# - Java/AWT zeichnet unter Sway (nicht-reparentierender WM) nur ein weißes
#   Fenster, daher _JAVA_AWT_WM_NONREPARENTING=1.
{ pkgs, ... }:

{
  home.packages = [
    (pkgs.symlinkJoin {
      name = "visual-paradigm-ce";
      paths = [ pkgs.visual-paradigm-ce ];
      nativeBuildInputs = [ pkgs.makeWrapper ];
      postBuild = ''
        for f in $out/bin/*; do
          target="$(readlink -f "$f")"
          rm "$f"
          makeWrapper "$target" "$f" --set _JAVA_AWT_WM_NONREPARENTING 1
        done
      '';
    })
  ];
}

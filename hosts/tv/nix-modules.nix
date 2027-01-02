# hosts/tv/nix-modules.nix
#
# Vollständige Modulliste: tv nutzt die Defaults aus flake.nix nicht
# (useDefaultValues = false), weil Sway und tuigreet hier nicht passen.
[
  ../../configuration.nix
  ../../modules/network.nix
  ../../modules/terminal.nix
  ../../modules/cleanup.nix
  ../../modules/steam-user.nix
  ../../modules/extra-disks.nix
  ./tv.nix
]

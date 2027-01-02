{
  config,
  lib,
  pkgs,
  ...
}:

let
  swaylock = lib.getExe config.programs.swaylock.package;
  swaymsg = "${pkgs.sway}/bin/swaymsg";
  # Wichtig: swayidle läuft mit PATH=nur-bash (siehe HM-Modul-Source),
  # daher müssen ALLE Kommandos absolute Store-Pfade sein.
  brightnessctl = lib.getExe pkgs.brightnessctl;
  loginctl = "${lib.getBin pkgs.systemd}/bin/loginctl";
  systemctl = "${lib.getBin pkgs.systemd}/bin/systemctl";
  # Schutz gegen doppelt gestartetes swaylock (ersetzt "pidof hyprlock || hyprlock")
  lockCmd = "${pkgs.procps}/bin/pgrep -x swaylock || ${swaylock} -f";
in
{
  ##########################################################################
  ### Idle-Management (swayidle) – ersetzt hypridle
  ##########################################################################
  # Läuft als systemd-user-Service an graphical-session.target.
  # Timeouts 1:1 aus deiner hypridle.conf übernommen.
  services.swayidle = {
    enable = true;

    events = {
      before-sleep = lockCmd;
      lock = lockCmd;
      after-resume = "${swaymsg} 'output * power on'";
    };

    timeouts = [
      # 2.5 min: Monitor-Backlight dimmen (min. statt 0 wg. OLED)
      {
        timeout = 150;
        command = "${brightnessctl} -s set 10";
        resumeCommand = "${brightnessctl} -r";
      }
      # 2.5 min: Tastatur-Backlight aus
      {
        timeout = 150;
        command = "${brightnessctl} -sd rgb:kbd_backlight set 0";
        resumeCommand = "${brightnessctl} -rd rgb:kbd_backlight";
      }
      # 5 min: sperren (über loginctl -> löst das 'lock'-Event oben aus)
      {
        timeout = 300;
        command = "${loginctl} lock-session";
      }
      # 5.5 min: Bildschirm aus (ersetzt hyprctl dispatch dpms off)
      {
        timeout = 330;
        command = "${swaymsg} 'output * power off'";
        resumeCommand = "${swaymsg} 'output * power on' && ${brightnessctl} -r";
      }
      # 30 min: Suspend
      {
        timeout = 1800;
        command = "${systemctl} suspend";
      }
    ];
  };

  # Wachhalten (Super+Shift+I in hm-sway.nix): ersetzt swayidle durch eine
  # Instanz ohne Timeouts. Die Events bleiben, damit beim Zuklappen weiter
  # gesperrt wird. wlinhibit geht nicht: Sway 1.12 ignoriert Inhibitoren ohne
  # Fenster.
  systemd.user.services.keep-awake = {
    Unit = {
      Description = "Wachhalten (swayidle ohne Timeouts)";
      Conflicts = [ "swayidle.service" ];
      After = [
        "swayidle.service"
        "graphical-session.target"
      ];
      PartOf = [ "graphical-session.target" ];
    };
    Service = {
      Environment = [ "PATH=${lib.makeBinPath [ pkgs.bash ]}" ];
      ExecStart = pkgs.writeShellScript "keep-awake-idle" ''
        exec ${lib.getExe config.services.swayidle.package} -w ${
          lib.escapeShellArgs (
            lib.concatLists (
              lib.mapAttrsToList (event: command: [
                event
                command
              ]) (lib.filterAttrs (_: command: command != null && command != "") config.services.swayidle.events)
            )
          )
        }
      '';
      Restart = "on-failure";
      KillMode = "process"; # wie swayidle.service: laufendes swaylock nicht mitbeenden
    };
  };
}

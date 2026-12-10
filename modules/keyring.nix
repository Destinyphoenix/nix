# modules/keyring.nix
#
# gnome-keyring als einziger Secret-Service (org.freedesktop.secrets) für
# Brave (Cookie-/Passwort-Verschlüsselungsschlüssel, siehe
# hm-modules/brave.nix), ProtonVPN-CLI und nm-applet (eduroam).
# Nicht zusammen mit hm-modules/pass.nix (pass-secret-service) nutzen –
# nur ein Secret-Service pro User.
{ ... }:
{
  services.gnome.gnome-keyring.enable = true;

  # Entsperrt den Login-Keyring automatisch mit dem greetd-Passwort,
  # sonst fragt jede App nach dem Boot erneut nach dem Keyring-Passwort.
  security.pam.services.greetd.enableGnomeKeyring = true;
}

# TV host

A PC connected to the TV over HDMI and used with a Steam Controller (2026). After
login it opens [Plasma Bigscreen](https://plasma-bigscreen.org) with large tiles
for Steam Big Picture, Netflix, Disney+, Prime Video and Spotify.

There are two accounts:

| Account | Use |
| --- | --- |
| `steam` | Shown as "Gaming (eingeschränkt)" at login. Runs the TV interface. No sudo. |
| `phoenix` | Maintenance in a text console. |

Logging in needs a keyboard. Once `steam` is logged in, anyone at the device can
use the streaming accounts signed in there.

## Install

Installing replaces the current system, so **back up your data first**. You need
a keyboard.

1. Follow [steps 1 and 2 of the main README](../../README.md#1-before-you-start).
2. Generate the hardware config. The repo has none for this host, and the build
   fails without it:

   ```sh
   cd ~/nixos
   sudo nixos-generate-config --show-hardware-config > hosts/tv/hardware-configuration.nix
   git add -A
   ```

   With disk encryption, also do the LUKS part of
   [step 3](../../README.md#3-replace-the-hardware-config), using `hosts/tv`.
   You then need a keyboard at every boot to unlock the disk.
3. Build and reboot:

   ```sh
   sudo nixos-rebuild boot --flake .#tv
   reboot
   ```

4. Press `Ctrl+Alt+F3`, log in as `phoenix` and set the password for the TV
   account:

   ```sh
   sudo passwd steam
   ```

   Then press `Ctrl+Alt+F1` or `F2` and log in as "Gaming (eingeschränkt)".

Skip the remaining steps of the main README. They describe the Sway desktop.

## First start

Do these once, with a keyboard:

1. Choose resolution, scale and the HDMI audio output in the Bigscreen settings.
2. Open Netflix, Disney+ and Prime Video. Allow Widevine if Brave asks, then
   sign in.
3. Sign in to Steam and Spotify.

## Controller

Works out of the box, nothing is mapped in this repo. These are Bigscreen's
built-in defaults:

| Input | Action |
| --- | --- |
| D-pad / left stick | Navigate |
| `A` / `B` | Open / back |
| Right stick, move and press | Mouse and left click |
| Steam button, then `A` on "Home" | Back to the home screen. The same overlay switches and closes apps |

The streaming services are normal websites in Brave, so expect to use the mouse
there. Web apps added in the Bigscreen settings open in Brave too.

Bigscreen stops handling the controller while another program has it open. In
Steam, the Steam controls apply instead. Quit Steam completely to get the
Bigscreen controls back.

## Standby

Nothing is configured here, so the Plasma defaults apply: the screen dims after
5 minutes without input, turns off after 10, and the PC suspends after 15. There
is no lock screen, because the controller cannot type a password.

The controller's USB receiver may wake the PC. This also depends on the BIOS (USB wake).

## Change the tiles

The tiles are the `tiles` list in [`tv.nix`](tv.nix). To add a streaming service,
copy one of the `streamingApp` entries:

```nix
(streamingApp {
  name = "arte";
  title = "ARTE";
  host = "www.arte.tv";
  icon = "video-television";
})
```

You can also edit the favorites on the TV. From then on, the TV keeps its own
list and ignores changes to the favorites in `tv.nix`. To go back to the list
from `tv.nix`, run this and reboot:

```sh
sudo rm /home/steam/.config/bigscreen-favs
```

## Maintenance

Press `Ctrl+Alt+F3` and log in as `phoenix`. `Ctrl+Alt+F1` or `F2` returns to the
TV interface.

```sh
cd ~/nixos
git pull
nire
```

## Troubleshooting

| Problem | Try |
| --- | --- |
| A wallet password is requested after login | The wallet's password must match the login password. Change it in KWalletManager |
| Controller does nothing | Quit Steam, then unplug the receiver and plug it back in |
| Streaming is not sharp | Expected: browsers on Linux get 720p to 1080p at best, because 4K needs hardware DRM. Use the TV's own apps for 4K |
| No 4K at 120 Hz | Needs Linux 7.4 or later, plus an HDMI 2.1 graphics card, cable and TV port |
| A service refuses to play | Check that Widevine is enabled under `brave://settings/extensions` |
| Bigscreen does not start | Set `defaultSession = "plasma"` in [`tv.nix`](tv.nix) for the normal desktop, or pick an older generation in the boot menu |

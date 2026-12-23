# Nix config

NixOS + Home Manager flake with three hosts: `laptop`, `desktop` and `tv`
(TV PC, see [its README](hosts/tv/README.md)).

These steps take a fresh NixOS install to a working Sway desktop. Commands use
`laptop`; replace it with `desktop` where needed. New to Nix? Read
[Nix basics](#nix-basics) first.

## 1. Before you start

Check these in the NixOS installer:

- **Username is `phoenix`**, or matches the one you set in
  [Usernames](#usernames). Accounts the config does not define are removed on
  the first rebuild, so a mismatch can lock you out.
- **Boot mode is UEFI.** The config uses systemd-boot.
- **The keyboard layout is German**, or matches the one you set in
  [Keyboard layout](#keyboard-layout). Otherwise your password may come out
  differently at the login screen.

## 2. Clone the repo

Git is not installed yet, and neither is your SSH key, so use a temporary shell
and HTTPS:

```sh
nix-shell -p git
git clone https://github.com/Destinyphoenix/nix.git ~/nixos
cd ~/nixos
```

Keep the path `~/nixos`, because the `nire` shortcut expects it.

## 3. Replace the hardware config

**Do not skip this.** The committed file describes the disks of the previous
install. With it, the new system will not boot.

Generate the file for this machine:

```sh
sudo nixos-generate-config --show-hardware-config > hosts/laptop/hardware-configuration.nix
git add -A
```

**Did you turn on encryption in the installer?** If not, go to step 4.

### Only with disk encryption (LUKS)

At boot, NixOS has to know which partitions to unlock. Each encrypted partition
needs one line in the file you just generated. Some may be missing, most often
swap.

**a) Check for missing lines:**

```sh
for u in $(sudo blkid -t TYPE=crypto_LUKS -s UUID -o value); do
  if grep -q "$u" hosts/laptop/hardware-configuration.nix; then
    echo "ok: $u"
  else
    echo "MISSING, add this line:"
    echo "  boot.initrd.luks.devices.\"luks-$u\".device = \"/dev/disk/by-uuid/$u\";"
  fi
done
```

Only `ok`? You are done, go to step 4. Unplug USB drives first, as encrypted
ones would show up too.

**b) Add each missing line** just before the last `}` of the file:

```sh
nano hosts/laptop/hardware-configuration.nix
```

The end should look like this, with your own UUID:

```nix
  # ... existing content ...

  boot.initrd.luks.devices."luks-1111-aaaa".device = "/dev/disk/by-uuid/1111-aaaa";
}
```

Save with `Ctrl+O`, `Enter`, and exit with `Ctrl+X`.

**c) Run the check from a) again.** Once everything says `ok`, run:

```sh
git add -A
```

## 4. Build and reboot

```sh
sudo nixos-rebuild boot --flake .#laptop
reboot
```

Always include `#laptop` or `#desktop`. The machine's hostname becomes
`laptop-phoenix`, which does not match the flake name, so leaving it out fails.

If something breaks, pick an older generation in the boot menu.

## 5. First login

Log in at the text prompt and Sway starts. The essential keys:

| Key | Action |
| --- | --- |
| `Super+Q` | Terminal |
| `Super+R` | App launcher |
| `Super+N` | Wi-Fi |
| `Super+B` | Browser |
| `Super+C` | Close window |
| `Super+L` | Lock |

All others are in [`hm-sway.nix`](hm-modules/sway/hm-sway.nix).

## 6. Set up GitHub and commit signing

Commits are signed by default, so **they fail until you do A or B**.

### Option A: GPG key on a YubiKey

This is what the config is set up for:

```sh
gpg --import pubkey.asc   # your public key backup
gpg --card-status         # links the key on the YubiKey
ssh-add -L                # prints the SSH key; add it to GitHub if it is new
```

If the laptop does not detect the YubiKey, add `../../modules/yubikey.nix` to
`hosts/laptop/nix-modules.nix`; only the desktop loads it. Notes on creating a
new key are at the end of [`yubikey.nix`](modules/yubikey.nix).

### Option B: SSH key only, no GPG

1. Create a key. Press `Enter` to accept the default path, then choose a
   passphrase:

   ```sh
   ssh-keygen -t ed25519
   cat ~/.ssh/id_ed25519.pub
   ```

2. Add the printed line at [github.com/settings/keys](https://github.com/settings/keys)
   **twice**: once with type *Authentication Key* (for pushing) and once as
   *Signing Key* (for verified commits).

3. In [`hm-modules/git.nix`](hm-modules/git.nix), change the `signing` block to:

   ```nix
   signing = {
     key = "~/.ssh/id_ed25519.pub";
     format = "ssh";
     signByDefault = true;
   };
   ```

   This applies to both hosts, so each needs its own key.

4. Run `nire`.

### Then, for both options

Check the connection, switch to SSH and save your changes:

```sh
ssh -T git@github.com     # should greet you by your GitHub name
cd ~/nixos
git remote set-url origin git@github.com:Destinyphoenix/nix.git
git add -A
git commit -m "update hardware config"
git push
```

## 7. Sign in to apps

Do these once, as needed:

| What | How |
| --- | --- |
| Proton VPN | `protonvpn signin <proton-username>` |
| eduroam (laptop) | `nmcli --ask connection up eduroam` |
| Brave | Sign in to the Proton Pass extension |
| Claude Code | `mkdir -p ~/Documents/Info`, then `Super+A` |
| Zed | Status bar icon → "Sign in to Copilot" |
| YubiKey for login and sudo (desktop) | `mkdir -p ~/.config/Yubico`, then `nix shell nixpkgs#pam_u2f -c pamu2fcfg > ~/.config/Yubico/u2f_keys` |

## Usernames

The username is set per host at the bottom of [`flake.nix`](flake.nix):

```nix
laptop = mkHost {
  hostname = "laptop";           # must match the folder in hosts/
  username = "phoenix";          # login name and /home/<username>
  fullName = "phoenix";          # display name, also the Git author
  mail = "you@example.com";      # Git email, also the GPG signing key (option A)
  useDefaultValues = true;
};
```

If someone else will use eduroam on the laptop, also change `identity` in
[`modules/eduroam/default.nix`](modules/eduroam/default.nix).

### Change the username

**Fresh install:** edit `flake.nix` before step 4 and use the same name in the
NixOS installer. Nothing else is needed.

**Running system:** the rebuild removes the old account, and the new one has no
password yet. After editing `flake.nix`, do everything in one root shell and
keep it open until the end:

```sh
sudo -i
nixos-rebuild switch --flake /home/<old>/nixos#laptop
passwd <new>
cp -a /home/<old>/nixos /home/<new>/nixos
chown -R <new>:users /home/<new>/nixos
reboot
```

Your files stay in `/home/<old>`. Copy over what you need the same way.

### Add another user

Each host has one main user, who gets the full desktop. For an additional plain
account, create `modules/alice-user.nix`:

```nix
{
  users.users.alice = {
    isNormalUser = true;
    # extraGroups = [ "wheel" "networkmanager" ];  # sudo and Wi-Fi settings
  };
}
```

Add `../../modules/alice-user.nix` to `hosts/<host>/nix-modules.nix`, then:

```sh
git add -A
nire
sudo passwd alice
```

This account gets plain Sway, without the Home Manager setup (keybindings,
theme, app settings).

## Keyboard layout

The layout is German and set in two places:

| Where it applies | Setting |
| --- | --- |
| Login screen and text consoles | `console.keyMap` in [`configuration.nix`](configuration.nix) |
| Sway desktop | `xkb_layout` and `xkb_variant` in [`hm-sway.nix`](hm-modules/sway/hm-sway.nix) |

## Everyday use

Run these in `~/nixos`, after `git add -A` if you created files:

| Task | Command |
| --- | --- |
| Apply changes | `nire` |
| Update packages | `update`, then `nire` |

## Nix basics

- **This repo is the system.** Programs and settings are described in `.nix`
  files. You edit them, then rebuild to apply. `/etc/nixos` is no longer used.
- **Every file must be tracked by Git.** Nix ignores files Git does not know
  about, usually with a "path does not exist" error. Run `git add -A` after
  creating a file. You do not have to commit, and edits to files that are
  already tracked are picked up automatically.
- **A new module must also be listed.** Add its path to the host's
  `nix-modules.nix` (system) or `hm-modules.nix` (your user's apps and
  settings) in `hosts/`. Tracking it in Git alone does nothing. The difference is
  explained [below](#nixos-modules-and-home-manager-modules).
- **Never put passwords in a `.nix` file.** They would end up on GitHub and
  readable by every user on the machine.
- **You can always go back.** Each rebuild creates a new generation. Pick an
  older one in the boot menu, or run `sudo nixos-rebuild switch --rollback`.
- **Versions are pinned** in `flake.lock`. Rebuilding does not update anything
  until you run `update`.

The syntax in short:

```nix
{
  services.printing.enable = true;                  # every setting ends with ;
  users.users.phoenix.extraGroups = [ "a" "b" ];    # lists use spaces, no commas
}
```

### NixOS modules and Home Manager modules

Both are ordinary `.nix` files, and `nire` applies both. They differ in what
they control:

| | NixOS module | Home Manager module |
| --- | --- | --- |
| Controls | The whole machine | Your user account only |
| Folder | `modules/` | `hm-modules/` |
| Use it for | Services, hardware, users, network, login | App settings, themes, keybindings, dotfiles |
| Files end up in | `/etc` and the system | Your home folder, mostly `~/.config` |
| Examples | `bluetooth.nix`, `docker.nix` | `git.nix`, `brave.nix` |
| Add to one host | `hosts/<host>/nix-modules.nix` | `hosts/<host>/hm-modules.nix` |
| Add to both hosts | `defaultModules` in `flake.nix` | `defaultHomeModules` in `flake.nix` |
| Find options | [NixOS options](https://search.nixos.org/options) | [Home Manager options](https://home-manager-options.extranix.com) |

**Which one do I need?** If it needs root or affects every user, use a NixOS
module. If it only changes how a program looks or behaves for you, use a Home
Manager module.

Some programs need both. For fish, [`modules/terminal.nix`](modules/terminal.nix)
makes it the login shell, and [`hm-modules/terminal.nix`](hm-modules/terminal.nix)
sets up its shortcuts.

Two things to watch out for:

- **Options are not interchangeable.** In the wrong kind of file you get
  `The option ... does not exist`. Some names, such as `programs.fish.enable`,
  exist in both but do different things.
- **`theme` only works in Home Manager modules.** The colors and fonts from
  `theme.nix` are not passed to NixOS modules.

## Packages

### Find a package

Search on [search.nixos.org](https://search.nixos.org/packages) or in the
terminal:

```sh
nix search nixpkgs obsidian
```

Use the attribute name, such as `super-productivity`. It can differ from both
the program's title and the command it installs.

### Try it without installing

```sh
nix shell nixpkgs#ncdu
```

The program is available until you close that terminal.

### Install it

Add the name to one of these lists:

| Install on | File | List |
| --- | --- | --- |
| One host | `hosts/<host>/hm-modules.nix` | `home.packages` |
| Both hosts | [`configuration.nix`](configuration.nix) | `environment.systemPackages` |

For example:

```nix
home.packages = with pkgs; [
  libreoffice
  ncdu        # new
];
```

Then run `nire`. To uninstall, delete the line and run `nire` again.

### Programs with their own settings

Some programs need more than the package, such as a background service or
permissions (Steam, Docker). Others can be configured from Nix (Git, Brave).
Look for an `enable` option **before** adding the plain package:

| Search | Put the option in |
| --- | --- |
| [NixOS options](https://search.nixos.org/options) (system) | [`configuration.nix`](configuration.nix) |
| [Home Manager options](https://home-manager-options.extranix.com) (your user) | a file in `hm-modules/` |

If there is one, use it instead of the package list:

```nix
programs.steam.enable = true;
```

### If it fails

| Error | Fix |
| --- | --- |
| `undefined variable 'xyz'` | The name is wrong; search for it again |
| `has been removed` or `renamed` | Use the replacement named in the message |
| `syntax error` | Check the line shown and the one above, often a missing `;` |
| `path ... does not exist` | Run `git add -A` |

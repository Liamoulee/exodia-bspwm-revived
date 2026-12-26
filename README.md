# Exodia BSPWM — Updated & Maintained Fork

> [!IMPORTANT]
> The original ExodiaOS project is no longer continued and has not received any
> updates. This fork takes the original Exodia BSPWM X11 rice and updates and
> repairs everything for current Arch Linux and EndeavourOS systems — including
> a complete, fully automatic one-command installation.

An X11 BSPWM desktop with **22 complete themes**, Polybar, Rofi, Picom, Dunst,
kitty + fish + Starship, MPD/ncmpcpp and NetworkManager integration. Built for
fresh Arch/EndeavourOS installs, existing BSPWM setups, and existing
KDE/Plasma desktops without replacing Plasma.

![Exodia BSPWM themes preview](preview.png)

![Themed kitty + fish + Starship terminal](shell.png)

## Why this fork?

The original ExodiaOS BSPWM configuration was left unmaintained: packages,
scripts and assets had aged out, several tools no longer existed, some themes
were incomplete, and there was no reliable installation path for a fresh Arch
Linux system. This fork fixes all of that:

- **Every script, theme and dependency has been reviewed, updated and repaired**
  for current Arch Linux / EndeavourOS official repositories.
- **All 22 themes work end-to-end**: wallpaper, GTK theme, icons, cursor,
  Polybar, colors, 24-hour clock and live preview in the theme menu.
- **One command installs everything** — system packages, fonts, icons, cursors,
  helpers, session files, user configs, terminal theme and services.
- **Official repositories only** — no AUR, no `yay`, no unofficial helper.
- **Plasma stays untouched** when installed: BSPWM is added as a separate X11
  session and Plasma remains the default.
- **Fresh systems are supported**: with a login manager or with `startx` on a
  TTY through `~/.xinitrc`.

## Features and fixes

- **22 operational themes** (`theme.conf`, `colorScheme`, Polybar configs,
  preview images) with a Rofi theme menu whose preview follows the hovered entry.
- **Reliable multi-monitor support**: Polybar runs on the primary screen by
  default; set `multi-bar-monitors = true` in `~/.config/bspwm/exodia.conf` for
  a full set of bars on every monitor. Hotplug is handled by `bspbar-watch`.
- **Media block fixed**: shows artist + title + icon, scrolls long titles, and
  provides centered, individually clickable previous / play-pause / next
  controls. Works with MPRIS players (`playerctl`) and MPD (`mpc`).
- **Themed terminal**: `super + Return` opens **kitty + fish + Starship** with a
  Powerline prompt, 24-hour clock, active-theme colors, live recoloring of open
  kitty windows and `fastfetch` on interactive startup. Alacritty is kept as a
  fallback.
- **Cursor follows the active theme** — including `Black And Red` →
  `lightSaber-dark` and `Exodia` → `Rage-Purple-Cursor` — in GTK, xsettingsd,
  new terminals and the X11 session.
- **Cursor, theme and icon defaults** no longer leak into KDE/other X displays:
  `xsettingsd`, Polybar cleanup and watchers are scoped per `DISPLAY`.
- **Removed or replaced obsolete tools**: `betterlockscreen` → `i3lock` wrapper,
  `amixer`/`light`/`xbacklight` → `wpctl`/`brightnessctl`, `btop` instead of
  `bashtop`, `alacritty`/`kate`/rofi menus instead of missing helpers; `eww`,
  `ksuperkey`, `warp-terminal`, `stacer`, `duf` are guarded or replaced.
- **Polybar repaired**: backlight module, memory/heat/weather/update scripts,
  `cava` script, empty secondary bars, font aliases and logging support
  (`EXODIA_POLYBAR_LOG`).
- **Rofi scripts repaired** (power, network, MPD, screenshots, themes, asroot)
  and current `picom` config support.
- **Packaged assets included locally**: Qogir + Qogir-Dark icons, Exodia GTK
  themes, cursors, wallpapers, icon fonts, `xqp`, `nmd` and Fontconfig aliases
  so nothing depends on the old EndeavourOS-only icon package.
- **Music folder follows XDG** (`xdg-user-dir MUSIC`), including MPD, ncmpcpp and
  their scripts.
- **KDE/GTK files are backed up** once under `~/.config/exodia-backups/` before
  any theme change.

## One-command installation

### Requirements

- Arch Linux or EndeavourOS (x86_64) with network access.
- A normal desktop user with administrator rights (the installer asks for
  elevation only for the system step).
- **No manual package installation is required.** The installer upgrades the
  system, installs every missing dependency from the official `core`/`extra`
  repositories, deploys all assets and configures the user session.

### Install

```bash
git clone https://github.com/Liamoulee/exodia-bspwm-revived.git exodia-bspwm-revived && cd exodia-bspwm-revived && bash setup/install.sh
```

Or from an existing copy of this repository:

```bash
bash setup/install.sh
```

Do not run it with `sudo`: the script elevates by itself (tries `sudo`, `doas`,
`pkexec` in a graphical session, then falls back to `su`).

The single command automatically:

1. updates the system (`pacman -Syu --noconfirm`) and installs all required
   official packages (X11/BSPWM stack, Polybar/Rofi/Picom/Dunst, kitty, fish,
   Starship, fastfetch, MPD/ncmpcpp, PipeWire, NetworkManager, fonts, Firefox,
   CLI tools, etc.) — **no AUR**;
2. installs `xqp`, `nmd`, `/usr/local/bin/exodia-bspwm`,
   `/usr/share/xsessions/bspwm.desktop`, the local Exodia themes/icons/cursors/
   fonts/wallpapers and Fontconfig aliases;
3. refreshes font/icon caches and enables `NetworkManager`;
4. backs up KDE/GTK settings, deploys `~/.config/bspwm` (and all theme assets,
   terminal, shell, fastfetch, Xresources, jgmenu, MPD/ncmpcpp, NetworkManager
   dmenu configs) and creates `~/.xinitrc` only if absent;
5. enables the PipeWire/PipeWire-Pulse/WirePlumber user services.

To skip the automatic system upgrade (if you already updated manually), run:

```bash
EXODIA_SKIP_PACMAN_UPGRADE=1 bash setup/install.sh
```

## Launch the session

- **With a login manager (SDDM/GDM/LightDM):** log out completely, choose
  **BSPWM (Exodia)** with the **X11** session type, then log in.
- **Without a display manager:** run from a TTY:

  ```bash
  startx
  ```

  `~/.xinitrc` is created only when it does not already exist; an existing
  `.xinitrc` is preserved and the script tells you which line to add.
- **Direct command:** `/usr/local/bin/exodia-bspwm`.

KDE/Plasma (if installed) stays installed and remains the default session.

## Optional: Brave

The default `super + shift + w` shortcut opens Firefox (installed
automatically). `super + shift + b` targets Brave, which is not available in the
official repositories; to keep the installer AUR-free, Brave is **not**
installed. Install it separately if you want that shortcut, or edit
`~/.config/bspwm/keybinding/sxhkdrc`.

## Documentation and troubleshooting

- Full installation, theme, terminal, music, multi-screen, KDE restore and
  troubleshooting guide: [`setup/README.md`](setup/README.md)
- Original upstream layout and theme previews:
  [`exodia-bspwm-master/README.md`](exodia-bspwm-master/README.md)

## Credits and license

Based on the original [ExodiaOS BSPWM configuration](https://github.com/Exodia-OS/exodia-bspwm)
by the ExodiaOS authors. This fork updates, repairs and repackages the project
for current Arch Linux / EndeavourOS while preserving the original theme designs
and the GNU GPL-3.0 license (see [`exodia-bspwm-master/LICENSE`](exodia-bspwm-master/LICENSE)).

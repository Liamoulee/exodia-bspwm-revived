# Exodia BSPWM rice — installation and setup

> [!IMPORTANT]
> The original ExodiaOS project is no longer continued and has not received any
> updates. This fork updates and repairs the whole BSPWM rice for current Arch
> Linux and EndeavourOS, with a fully automatic one-command installer.

Self-contained installer for the Exodia BSPWM X11 session on Arch Linux and
EndeavourOS. It installs only packages from the official repositories (no AUR,
no helper such as `yay`), installs every dependency automatically, deploys the
bundled Exodia themes/icons/fonts, and works on both:

- an existing KDE/Plasma installation — Plasma stays installed and remains the
  default session; BSPWM is an additional X11 session in the login manager;
- a fresh Arch Linux system with BSPWM or no display manager at all — `startx`
  is supported through `~/.xinitrc`.

## Prerequisites

- Arch Linux or EndeavourOS (x86_64) with working network access and `pacman`.
- A normal desktop user. Root privileges are needed only for the system step;
  the installer uses `sudo`, `doas`, `pkexec` or falls back to `su`.
- **No manual package or dependency installation is needed.** The root step
  runs `pacman -Syu --noconfirm` and installs every required official package
  automatically. Set `EXODIA_SKIP_PACMAN_UPGRADE=1` to skip the system upgrade if
  the system is already up to date.
- Paths may contain spaces: always quote the project path in commands.

## Install

### Option A — one command (recommended)

Run as your normal user, never with `sudo`:

```bash
cd "/path/to/project"
bash setup/install.sh
```

`setup/install.sh` asks for elevation for step 1 (tries `sudo`, `doas`,
`pkexec` in a graphical session, then falls back to `su`), then runs step 2 as
your current user. The single command upgrades the system, installs all
dependencies and configures the session automatically. It does not change the
default systemd target or the default login-manager session.

To skip the automatic system upgrade:

```bash
EXODIA_SKIP_PACMAN_UPGRADE=1 bash setup/install.sh
```

### Option B — two explicit steps

1. **System packages and shared assets (root, official repositories only):**

   ```bash
   cd "/path/to/project"
   sudo bash setup/install-exodia-root.sh
   ```

   or, without `sudo`:

   ```bash
   su - root -c 'bash "/absolute/path/to/project/setup/install-exodia-root.sh"'
   ```

2. **Per-user configs and theme assets (normal user, NOT root):**

   ```bash
   cd "/path/to/project"
   bash setup/deploy-exodia-user.sh
   ```

### What the system step installs

`setup/install-exodia-root.sh` updates the system (`pacman -Syu --noconfirm`)
and installs all required official `core`/`extra` packages automatically,
including:

- X11/BSPWM session stack: `xorg-server`, `xorg-xinit`, `bspwm`, `sxhkd`,
  `polybar`, `rofi`, `picom`, `dunst`, `feh`, `xsettingsd`, RandR/X11 helpers;
- terminal and shell tools: `kitty`, `alacritty`, `fish`, `starship`, `git`,
  `fastfetch`, editors, file manager and CLI utilities;
- audio/video stack: `pipewire`, `pipewire-pulse`, `pipewire-alsa`,
  `wireplumber`, `pavucontrol`, `pulsemixer`, `playerctl`, `ffmpeg`, MPD/ncmpcpp;
- networking and desktop integration: `networkmanager`,
  `network-manager-applet`, `nm-connection-editor`, `polkit`,
  `xfce4-power-manager`, XDG tools, portals, notifications, screenshot and
  image viewer helpers (`viewnior`), etc.;
- fonts used by the themes and fallbacks: `fontconfig`, `ttf-dejavu`,
  `noto-fonts`, `noto-fonts-emoji`, `otf-font-awesome` and `ttf-meslo-nerd`;
- `firefox` for the default `super + shift + w` shortcut.

It also:

- installs `/usr/local/bin/xqp`, `/usr/local/bin/nmd`,
  `/usr/local/bin/exodia-bspwm` and `/usr/share/xsessions/bspwm.desktop`;
- copies the official Exodia assets from `setup/assets/ref/`:
  `Tokyonight-Dark-B`, `Green-Icons`, `Rage-Purple-Cursor`, `Qogir` and
  `Qogir-Dark` (bundled, so `eos-qogir-icons` from the EndeavourOS repository
  is not required), `dunst`, `MenuIcons`, the Exodia fonts and
  `/usr/share/backgrounds/wolf.jpeg`;
- installs `/etc/fonts/conf.d/99-exodia-fonts.conf`, mapping the legacy font
  names used by some themes to the fonts actually installed:
  `Material Design Icons Desktop` / `Material Design Icons` → bundled
  `google-mdi`, `Font Awesome 6 Free Solid` → Font Awesome 7, `MesloLGS NF` →
  MesloLGS Nerd Font Mono, `unifont` → DejaVu Sans Mono;
- refreshes fontconfig and GTK icon caches;
- enables and starts `NetworkManager.service` when systemd is running.

Neither step removes KDE/Plasma, edits `/etc/sddm.conf*`, changes the default
systemd target, or replaces the default login-manager session.

### What the user step deploys

`setup/deploy-exodia-user.sh` runs checks to ensure the root step was done, then:

- runs `xdg-user-dirs-update` so `Music`, `Pictures`, etc. match the current
  locale, and uses that XDG music directory for MPD, ncmpcpp and their scripts;
- backs up existing KDE/GTK settings once under `~/.config/exodia-backups/`
  before any theme change (`settings.ini` for GTK 3/4, `~/.gtkrc-2.0`);
- backs up an existing `~/.config/bspwm` as a timestamped tarball, then deploys
  the patched `~/.config/bspwm` tree;
- deploys the bundled GTK themes, icon/cursor themes and wallpapers used by all
  22 themes into `~/.themes`, `~/.icons` and
  `~/.local/share/backgrounds/exodia`;
- deploys `~/.Xresources` + `~/.Xresources.d/`, jgmenu, NetworkManager-dmenu
  (`nmd`), `~/.config/fastfetch/config.jsonc`, MPD/ncmpcpp and the marked
  `EXODIA_SHELL_THEME` block in `~/.bashrc`;
- deploys the themed terminal: `~/.config/kitty/kitty.conf`,
  `~/.config/fish/config.fish`, and generates
  `~/.config/kitty/exodia-theme.conf` + `~/.config/starship.toml` from the
  active theme's `colorScheme`. If `kitty`, `fish` or `starship` is missing,
  `setup/install-exodia-terminal-local.sh` can install the official packages
  under `~/.local` (no root, no AUR);
- creates `~/.xinitrc` **only if none exists**, containing
  `exec /usr/local/bin/exodia-bspwm`, so `startx` works on a fresh system with
  no display manager;
- enables the PipeWire/PipeWire-Pulse sockets and WirePlumber user service when
  the systemd user bus is available.

Set `EXODIA_SKIP_LOCAL_TERMINAL=1` to skip the local terminal fallback, or
`EXODIA_SKIP_SYSTEMD=1` to skip user-service activation (useful for tests).

## First launch

- **With a login manager (SDDM/GDM/LightDM):** log out completely, select
  **BSPWM (Exodia)** with the **X11** session type, and log in. If the entry is
  not visible, verify `/usr/share/xsessions/bspwm.desktop` exists.
- **On a TTY without a display manager:** run `startx`. It uses the generated
  `~/.xinitrc`. Existing custom `~/.xinitrc` files are never overwritten; add
  `exec /usr/local/bin/exodia-bspwm` to yours if needed.
- **Direct session command:** `/usr/local/bin/exodia-bspwm`.

Useful first checks:

```bash
systemctl is-active NetworkManager
systemctl --user is-active pipewire.socket pipewire-pulse.socket wireplumber.service
fc-match "Material Design Icons Desktop"
fc-match "Font Awesome 6 Free Solid"
fc-match "MesloLGS NF"
wpctl status
```

If the systemd user services could not be activated during deployment, run:

```bash
systemctl --user enable --now pipewire.socket pipewire-pulse.socket wireplumber.service
```

## Theme menu and theme switching

- `rofi/bin/themes` builds each menu entry as `theme\0icon\x1f<preview.png>` and
  `rofi/themes/themes.rasi` uses `show-icons`, `hover-select` and the
  `icon-current-entry` widget. The preview at the top of the menu follows the
  hovered theme (fallback: `Exodia/preview.png`).
- All 22 themes configure wallpaper, GTK theme, icons, cursor, Polybar, colors
  and the 24-hour clock; `apply-theme` is idempotent, non-blocking for
  notifications, and reloads BSPWM/Polybar for the current display only.
- `apply-theme` keeps the `xsettingsd` instance scoped to the BSPWM session and
  writes GTK files with a one-time backup under `~/.config/exodia-backups/`.
  Plasma's own `xsettingsd` and other X displays are left untouched.

## Shell theme and fastfetch

- Every interactive BSPWM bash shell shows `fastfetch` once at startup with
  modules grouped by system / hardware and the default auto-detected logo. Its
  config is `~/.config/fastfetch/config.jsonc` and its colors are named ANSI
  colors, so it follows the existing terminal palette without changing any color
  file.
- The bash prompt comes from `~/.config/bspwm/shell/exodia.bash` (sourced from
  the `EXODIA_SHELL_THEME` block in `~/.bashrc`): two-line prompt with
  `user@host`, current directory, git branch when inside a repository and a
  `❯` cursor. It uses ANSI colors 35/34/36 already mapped by the current palette;
  `alacritty/colors.toml`, `Xresources` and all Exodia theme colors stay
  untouched.
- Non-interactive shells and scripts are unaffected. The original `.bashrc` is
  backed up once as `~/.config/exodia-backups/.bashrc.bak`; remove the marked
  block from `~/.bashrc` to disable the shell theme/fastfetch.
- `fastfetch --config ~/.config/fastfetch/config.jsonc` can also be run manually.

## Terminal: kitty + fish + starship (powerline prompt)

- `super + Return` runs `bin/bspterm`, which launches **kitty + fish + starship**
  (falling back to Alacritty only if kitty or its config is unavailable).
  `bin/bspterm` also exports the active theme's `XCURSOR_THEME` and `GTK_THEME`
  (read from `exodia.conf` + `themes/<Theme>/theme.conf`) so every new terminal
  uses the current cursor theme even if launched from an older environment.
  `super + shift + Return` opens the floating `kitty-float` window,
  `super + t` the fullscreen `Fullscreen` kitty window; both classes are
  registered in `bin/bsprules`.
- `~/.config/kitty/kitty.conf` uses `JetBrainsMono Nerd Font` (13 pt), runs
  `fish`, includes the generated `~/.config/kitty/exodia-theme.conf`, and uses
  `background_opacity 0.85` (needs the session compositor, e.g. picom) so the
  theme wallpaper shows through subtly.
- `~/.config/fish/config.fish` shows `fastfetch` once on interactive fish
  startup (same config/logo as bash) and initializes the Starship prompt.
- The Starship prompt reproduces the `shell.png` reference on a single line:
  powerline segments with the Arch/EndeavourOS icon (``) → current path with
  tree-style truncation (`…/`, last 3 components, `truncate_to_repo = false`) →
  green git branch (` branch`, only inside a git repository) → `❯` prompt glyph;
  the dark mauve clock pill (` HH:MM`, 24-hour) is flush right via
  `right_format`. Segment colors follow the active theme (Exodia is calibrated
  to the reference violet / night-blue / mauve palette); `add_newline = false`.
- `bin/bspterm-theme` is the single generator: it parses the active theme's
  `themes/<Theme>/colorScheme` (the 22 themes stay the source of truth) and
  writes `~/.config/kitty/exodia-theme.conf` (background, foreground, cursor,
  selection, borders, tab bar and ANSI `color0`–`color15`) plus
  `~/.config/starship.toml` (per-theme role palette from
  `terminal/starship.toml.template`). It runs from `bspwmrc` at session start
  and from the `apply-theme` hook on every theme change, so terminal colors
  follow Exodia (violet), VALORANT (red), etc. Existing palette files are not
  modified.
- Open kitty windows are recolored live on every theme change: `kitty.conf`
  enables `allow_remote_control socket-only` with a per-PID socket under
  `$XDG_RUNTIME_DIR/exodia-kitty-*`; after regenerating the palette,
  `bin/bspterm-theme` sends `kitten @ set-colors --all --configured` to each
  live socket (the Starship prompt picks up the new `starship.toml` on its next
  render). The socket is local to the runtime directory and cannot be reached
  from TTY/SSH; temporary-HOME tests skip the live reload.
- Prompt roles are derived from each theme's accent color while keeping the git
  branch green; all 22 themes are validated with readable text contrast (at
  least 3.3:1) and distinct distro/path/time segment colors.
- Root install includes `kitty`, `fish` and `starship` from the official repos.
  If root installation is not possible, `setup/install-exodia-terminal-local.sh`
  downloads the same official packages and extracts them under `~/.local`
  (`~/.local/bin/{kitty,fish,starship}`, `~/.local/lib/kitty`), leaving the
  system untouched. Inside BSPWM, `~/.local/bin` is already in `PATH`.
- No shell palette is changed: fish/starship only read the generated theme.

## Music block (Spotify / videos / MPD)

- `bin/media` provides the music module used by all 22 themes. It reads MPRIS
  players through a single `playerctl -a metadata` call (active/playing player
  first, then paused, then first available) and falls back to MPD via `mpc`.
- The block shows **artist + title** (with an icon on the left) in a fixed-width
  scrolling window that restarts whenever the track changes; long names scroll
  while playing and stay readable while paused.
- Controls: previous / play-pause / next, each individually clickable. Clicking
  the track title toggles play-pause; scrolling up/down on the title goes to
  previous/next track.
- Themes with separate `song` and `mpd` modules keep their original positions:
  `song` renders the scrolling title, `mpd` renders the three controls. Themes
  with only an `mpd` block get the title and controls together. MacOS Dark/Light
  include the media block before the date; Acer Predator keeps controls before
  the title as in its preview.
- MPD, ncmpcpp and their scripts use the XDG music directory
  (`xdg-user-dir MUSIC`, e.g. `~/Music` or `~/Musique`) created during user
  deployment. Put music files there (or edit `~/.config/mpd/mpd.conf`).

## Second screen / hotplug

- By default Polybar runs on the **primary monitor only** (RandR primary, then
  BSPWM primary, then first connected monitor). BSPWM still uses the second
  screen normally; bars are never duplicated or lost when it is plugged in.
- `MONITOR=<output>` (for example `MONITOR=HDMI-1`) overrides the bar monitor
  when it is connected; an obsolete value is ignored safely.
- Set `multi-bar-monitors = true` in `~/.config/bspwm/exodia.conf` to run a
  complete set of bars on every connected monitor.
- `bin/bspbar-watch` watches `xrandr --listmonitors` on the current display,
  recreates missing workspaces, restarts the bars (`bin/bspbar`) and refreshes
  the wallpaper after a monitor is plugged/unplugged. One watcher per display
  replaces the previous one cleanly; reloads and hotplug events are debounced.
- Polybar stop/cleanup, watcher replacement and `xsettingsd` management are
  scoped by `DISPLAY` (and PID files live in `$XDG_RUNTIME_DIR`), so a nested
  test session never kills the physical session's bars or helpers.

## Reliability changes

- `betterlockscreen` → `bin/exodia-lock` wrapper around `i3lock` (dimmed/blurred
  wallpaper); `eww`, `ksuperkey`, `warp-terminal`, `bashtop`, `stacer`, `duf`
  removed/guarded or replaced with `btop`, `df`, `kate`, `alacritty`, rofi menus.
- `amixer`/`light`/`xbacklight` helpers → `wpctl` (PipeWire) and `brightnessctl`
  with `/sys` fallbacks.
- Polybar: `internal/xbacklight` → `internal/backlight`; old memory/heat/weather/
  GitHub scripts rewritten and guarded; the animated `cava` script parses numbers
  robustly, cleans its temporary config and tolerates EOF; Polybar bars without
  modules (MacOS Dark/Light secondary bar) are skipped.
- `picom` obsolete `experimental-backends` removed; config parses on current picom.
- `rofi` powermenu/network/mpd/screenshot/themes/asroot scripts fixed (empty
  args, missing commands, quoted command handling, theme update idempotency).
- `jgmenu`, `mpd`/`ncmpcpp` and NetworkManager-dmenu deployed with adapted
  configs; `ncmpcpp-art`/`album-art` fall back gracefully without `ueberzug`.
- Polybar log capture for debugging: `EXODIA_POLYBAR_LOG=/path/to/log`.

## Restore KDE GTK settings (if desired)

The original KDE files are preserved in `~/.config/exodia-backups/`:

```bash
cp -a ~/.config/exodia-backups/.config__gtk-3.0__settings.ini.bak ~/.config/gtk-3.0/settings.ini
cp -a ~/.config/exodia-backups/.config__gtk-4.0__settings.ini.bak ~/.config/gtk-4.0/settings.ini
cp -a ~/.config/exodia-backups/.gtkrc-2.0.bak ~/.gtkrc-2.0
cp -a ~/.config/exodia-backups/.icons__default__index.theme.bak ~/.icons/default/index.theme
```

Only restore the files that exist in `~/.config/exodia-backups/`. The previous
BSPWM config tree, when present, is also saved as
`~/.config/exodia-backups/config__bspwm-<date>.tar.gz`.

`apply-theme` updates the GTK files (with backups) when switching themes. The
BSPWM session itself uses `~/.config/bspwm/xsettingsd` and
`XCURSOR_*`/`GTK_THEME` environment variables; restoring the files above only
affects non-BSPWM sessions (Plasma).

## Troubleshooting

- **`Unavailable official packages: ...`** — refresh/upgrade the system and
  retry (`sudo pacman -Syu`), or re-run without
  `EXODIA_SKIP_PACMAN_UPGRADE=1`. The installer intentionally uses only
  official repositories; it does not fall back to the AUR.
- **`System installation is incomplete`** during the user step — run
  `setup/install-exodia-root.sh` as root first (or just use
  `setup/install.sh`). Missing commands are listed by the script.
- **No network icon / `nmd` fails** — NetworkManager must be running:
  `sudo systemctl enable --now NetworkManager`, then check `nmcli general status`.
  The root installer enables it when systemd is active.
- **No sound** — check `wpctl status`; enable the user services with
  `systemctl --user enable --now pipewire.socket pipewire-pulse.socket wireplumber.service`
  and retry. A full re-login is needed if PipeWire was just started.
- **BSPWM entry missing in the login manager** — check
  `/usr/share/xsessions/bspwm.desktop` and `/usr/local/bin/exodia-bspwm`; a full
  logout/restart of the display manager is required after the first install.
- **No display manager on a fresh Arch install** — run `startx` from a TTY. If
  you had a custom `~/.xinitrc`, add `exec /usr/local/bin/exodia-bspwm` to it;
  the installer never overwrites an existing one.
- **Terminal missing on a no-root install** — run
  `bash setup/install-exodia-terminal-local.sh` as your user; it downloads
  official packages into `~/.local` and requires no AUR or root access.
- **`super + shift + b` does nothing** — that shortcut targets `brave`, which
  is not available in the official repositories and is therefore not installed
  by the no-AUR installer. `firefox` (`super + shift + w`) is installed; edit
  `~/.config/bspwm/keybinding/sxhkdrc` if you want another browser.
- **Fonts/icons missing in Polybar** — verify the installed aliases with
  `fc-match "Material Design Icons Desktop"` and `fc-list`; run `fc-cache -f`
  after the root step. The alias file is
  `/etc/fonts/conf.d/99-exodia-fonts.conf`.
- **Polybar debugging** — start a BSPWM session with
  `EXODIA_POLYBAR_LOG=/tmp/polybar.log`, or inspect
  `~/.config/bspwm/exodia.conf` for `multi-bar-monitors`.
- **Re-running the installer** — both steps are safe to re-run. The user step
  creates a timestamped `~/.config/bspwm` backup and refreshes same-named
  assets; KDE files are backed up only once.

#!/usr/bin/env bash
#
# Exodia BSPWM rice - system-wide installer (run as root via sudo/pkexec/su)
#
# - Updates the system and installs every dependency from official Arch/EndeavourOS
#   repositories (core/extra; no AUR)
# - Copies the official Exodia reference themes / icons / cursors / fonts
# - Installs xqp, nmd, the session wrapper and /usr/share/xsessions/bspwm.desktop
# - Adds fontconfig aliases so the 22 themes keep their intended icon fonts
# - Leaves an existing KDE/Plasma session, its settings and its default session untouched
#
set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
	echo "This script must be run as root (for example: sudo bash '$0')." >&2
	exit 1
fi
if ! command -v pacman >/dev/null 2>&1; then
	echo "This installer targets Arch Linux / EndeavourOS and requires pacman." >&2
	exit 1
fi

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ASSETS="${EXODIA_ASSETS_DIR:-${SCRIPT_DIR}/assets}"
REF="${EXODIA_REF_DIR:-${ASSETS}/ref}"
WALLPAPER_SRC="${EXODIA_WALLPAPER:-${ASSETS}/wolf.jpeg}"

log() { printf '\033[1;35m[exodia]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[exodia][warn]\033[0m %s\n' "$*" >&2; }
die() { printf '\033[1;31m[exodia][error]\033[0m %s\n' "$*" >&2; exit 1; }

# ---------------------------------------------------------------------------
# Validate bundled assets
# ---------------------------------------------------------------------------
for required in \
	"${REF}/Tokyonight-Dark-B" \
	"${REF}/Green-Icons" \
	"${REF}/Rage-Purple-Cursor" \
	"${REF}/Qogir" \
	"${REF}/Qogir-Dark/index.theme" \
	"${REF}/dunst" \
	"${REF}/fonts" \
	"${REF}/MenuIcons" \
	"${REF}/user-themes" \
	"${REF}/user-icons" \
	"${REF}/backgrounds" \
	"${ASSETS}/xqp" \
	"${ASSETS}/nmd" \
	"${ASSETS}/Xresources" \
	"${ASSETS}/Xresources.d/fonts" \
	"${ASSETS}/Xresources.d/rxvt-unicode" \
	"${ASSETS}/fastfetch/config.jsonc" \
	"${ASSETS}/jgmenu/jgmenurc" \
	"${ASSETS}/jgmenu/prepend.csv" \
	"${ASSETS}/mpd/mpd.conf" \
	"${ASSETS}/ncmpcpp/config" \
	"${ASSETS}/ncmpcpp/config-art" \
	"${ASSETS}/ncmpcpp/scripts/notify" \
	"${ASSETS}/ncmpcpp/scripts/album-art" \
	"${ASSETS}/ncmpcpp/scripts/ncmpcpp-art" \
	"${ASSETS}/networkmanager-dmenu/nmd.ini" \
	"${ASSETS}/networkmanager-dmenu/config.ini" \
	"${WALLPAPER_SRC}"; do
	[[ -e "${required}" ]] || die "Missing required asset: ${required}"
done

# ---------------------------------------------------------------------------
# Refresh/upgrade the system first (Arch rule: never partially upgrade)
# ---------------------------------------------------------------------------
if [[ "${EXODIA_SKIP_PACMAN_UPGRADE:-0}" == "1" ]]; then
	log "Skipping system upgrade (EXODIA_SKIP_PACMAN_UPGRADE=1)."
else
	log "Updating package databases and upgrading installed packages..."
	if ! pacman -Syu --noconfirm; then
		# A fresh ISO can carry an outdated keyring; refresh it and retry.
		warn "Initial upgrade failed; refreshing archlinux-keyring and retrying..."
		pacman -Sy --needed --noconfirm archlinux-keyring \
			|| die "Could not refresh archlinux-keyring. Fix the package manager issue and re-run the installer."
		pacman -Su --noconfirm \
			|| die "System upgrade failed. Fix the package manager issue and re-run the installer."
	fi
fi

# ---------------------------------------------------------------------------
# Official repository packages only (core/extra; no AUR, no distro-specific repo)
# ---------------------------------------------------------------------------
PACKAGES=(
	# X11 / window manager / session
	bspwm sxhkd xorg-server xorg-xinit xorg-xrandr xorg-xrdb xorg-setxkbmap
	xorg-xsetroot xorg-xset xorg-xwininfo xorg-xkill xorg-xprop xorg-xmodmap
	xorg-xinput xdo xsettingsd xclip numlockx wmctrl wmname
	# bars, launchers, notifications, compositor, wallpaper
	polybar rofi picom dunst feh jgmenu
	# terminal, shells, CLI tools and scripting runtimes
	kitty alacritty fish starship fastfetch git neovim vim nano tmux htop btop lsd
	jq curl wget python python-gobject openssh
	# file manager, editors, viewers and helpers
	thunar gvfs tumbler ranger geany viewnior yad
	# audio / video / music stack
	alsa-utils pipewire pipewire-pulse pipewire-alsa wireplumber
	pavucontrol pulsemixer playerctl ffmpeg flac mpd mpc ncmpcpp cava
	# brightness, lock, screenshots, color tools
	brightnessctl i3lock maim slop imagemagick xdotool gpick xcolor xsensors
	# desktop integration, network and system services
	polkit polkit-gnome xfce4-power-manager upower dbus libnotify
	networkmanager network-manager-applet nm-connection-editor
	wireless_tools iw wpa_supplicant bmon
	xdg-utils xdg-user-dirs xdg-user-dirs-gtk xdg-desktop-portal-gtk
	pciutils usbutils lm_sensors iproute2 iputils tar unzip
	pacman-contrib sudo
	# base fonts + fonts referenced by specific Exodia themes
	fontconfig ttf-dejavu noto-fonts noto-fonts-emoji otf-font-awesome ttf-meslo-nerd
	# browser used by the default super+shift+w shortcut
	firefox
)

log "Checking official repository packages..."
missing_packages=()
for package in "${PACKAGES[@]}"; do
	if ! pacman -Si "${package}" >/dev/null 2>&1; then
		missing_packages+=("${package}")
	fi
done
if (( ${#missing_packages[@]} > 0 )); then
	die "Unavailable official packages: ${missing_packages[*]}. Refresh/update the system first (sudo pacman -Syu), then re-run this installer."
fi

log "Installing packages from the official repositories..."
pacman -S --needed --noconfirm "${PACKAGES[@]}"

# ---------------------------------------------------------------------------
# Helpers and local binaries
# ---------------------------------------------------------------------------
log "Installing xqp and nmd helpers..."
install -d /usr/local/bin
install -m755 "${ASSETS}/xqp" /usr/local/bin/xqp
install -m755 "${ASSETS}/nmd" /usr/local/bin/nmd
if [[ -x /usr/lib/jgmenu/jgmenu-pmenu.py ]]; then
	ln -sfn /usr/lib/jgmenu/jgmenu-pmenu.py /usr/local/bin/pmenu
fi

log "Installing BSPWM session launcher..."
cat > /usr/local/bin/exodia-bspwm <<'EOF'
#!/usr/bin/env bash
# Launch the Exodia BSPWM X11 session with the user's config.
# A D-Bus session bus is created only when the display manager did not provide one.
set -u

export XDG_CURRENT_DESKTOP="${XDG_CURRENT_DESKTOP:-bspwm}"
export XDG_SESSION_TYPE=x11

CONFIG="${BSPWM_CONFIG:-$HOME/.config/bspwm/bspwmrc}"
if [[ ! -r "${CONFIG}" ]]; then
	echo "exodia-bspwm: missing ${CONFIG}; run setup/deploy-exodia-user.sh first." >&2
	exit 1
fi

if [[ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ]] && command -v dbus-run-session >/dev/null 2>&1; then
	exec dbus-run-session -- bspwm -c "${CONFIG}"
else
	exec bspwm -c "${CONFIG}"
fi
EOF
chmod 755 /usr/local/bin/exodia-bspwm

install -d /usr/share/xsessions
if [[ -f /usr/share/xsessions/bspwm.desktop ]] && ! grep -q '^Exec=/usr/local/bin/exodia-bspwm' /usr/share/xsessions/bspwm.desktop; then
	cp -a /usr/share/xsessions/bspwm.desktop "/usr/share/xsessions/bspwm.desktop.orig.$(date +%Y%m%d%H%M%S)"
fi
cat > /usr/share/xsessions/bspwm.desktop <<'EOF'
[Desktop Entry]
Name=BSPWM (Exodia)
Comment=Exodia BSPWM X11 session
Exec=/usr/local/bin/exodia-bspwm
TryExec=/usr/local/bin/exodia-bspwm
Type=Application
DesktopNames=bspwm
EOF

# ---------------------------------------------------------------------------
# Reference assets (official Exodia theming / icons / cursors / fonts)
# ---------------------------------------------------------------------------
log "Installing Exodia theme, icons, cursor, fonts and wallpaper..."
install -d /usr/share/themes /usr/share/icons /usr/share/fonts /usr/share/backgrounds \
	/usr/share/exodia/jgmenu /usr/share/xsessions

install_asset_dir() {
	local source="$1" destination="$2"
	rm -rf -- "${destination}"
	cp -a -- "${source}" "${destination}"
}

install_asset_dir "${REF}/Tokyonight-Dark-B" /usr/share/themes/Tokyonight-Dark-B
install_asset_dir "${REF}/Green-Icons" /usr/share/icons/Green-Icons
install_asset_dir "${REF}/Rage-Purple-Cursor" /usr/share/icons/Rage-Purple-Cursor
install_asset_dir "${REF}/dunst" /usr/share/icons/dunst
# Qogir-Dark reuses files from Qogir through relative symlinks, so both are required.
# Keep an existing package-managed Qogir pair (for example eos-qogir-icons) untouched.
if [[ -r /usr/share/icons/Qogir/index.theme && -r /usr/share/icons/Qogir-Dark/index.theme ]]; then
	log "Existing Qogir and Qogir-Dark icon themes kept."
else
	install_asset_dir "${REF}/Qogir" /usr/share/icons/Qogir
	install_asset_dir "${REF}/Qogir-Dark" /usr/share/icons/Qogir-Dark
fi

rm -rf -- /usr/share/fonts/exodia
install -d /usr/share/fonts/exodia
cp -a "${REF}/fonts/." /usr/share/fonts/exodia/

install_asset_dir "${REF}/MenuIcons" /usr/share/exodia/jgmenu/MenuIcons

install -m644 -- "${WALLPAPER_SRC}" /usr/share/backgrounds/wolf.jpeg

# ---------------------------------------------------------------------------
# Font aliases for names used by the upstream Polybar themes
# ---------------------------------------------------------------------------
log "Installing Exodia fontconfig aliases..."
install -d /etc/fonts/conf.d
FONT_ALIAS_CONF="/etc/fonts/conf.d/99-exodia-fonts.conf"
FONT_ALIAS_TMP="$(mktemp "${TMPDIR:-/tmp}/exodia-fonts.XXXXXX")"
cat > "${FONT_ALIAS_TMP}" <<'EOF'
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
<!-- Exodia BSPWM theme font aliases -->
<fontconfig>
	<!-- Bundled google-mdi.ttf provides the Material Design Icons used by Polybar -->
	<match target="pattern">
		<test qual="any" name="family"><string>Material Design Icons Desktop</string></test>
		<edit name="family" mode="assign" binding="strong"><string>google-mdi</string></edit>
	</match>
	<match target="pattern">
		<test qual="any" name="family"><string>Material Design Icons</string></test>
		<edit name="family" mode="assign" binding="strong"><string>google-mdi</string></edit>
	</match>
	<!-- Official otf-font-awesome now ships Font Awesome 7 -->
	<match target="pattern">
		<test qual="any" name="family"><string>Font Awesome 6 Free Solid</string></test>
		<edit name="family" mode="assign" binding="strong"><string>Font Awesome 7 Free Solid</string></edit>
	</match>
	<match target="pattern">
		<test qual="any" name="family"><string>Font Awesome 6 Free</string></test>
		<edit name="family" mode="assign" binding="strong"><string>Font Awesome 7 Free</string></edit>
	</match>
	<!-- Official ttf-meslo-nerd uses the current Nerd Font family name -->
	<match target="pattern">
		<test qual="any" name="family"><string>MesloLGS NF</string></test>
		<edit name="family" mode="assign" binding="strong"><string>MesloLGS Nerd Font Mono</string></edit>
	</match>
	<!-- Keep unifont fallbacks readable with a font available in official repos -->
	<match target="pattern">
		<test qual="any" name="family"><string>unifont</string></test>
		<edit name="family" mode="assign" binding="strong"><string>DejaVu Sans Mono</string></edit>
	</match>
</fontconfig>
EOF
if [[ -f "${FONT_ALIAS_CONF}" ]] && ! cmp -s "${FONT_ALIAS_TMP}" "${FONT_ALIAS_CONF}"; then
	cp -a "${FONT_ALIAS_CONF}" "${FONT_ALIAS_CONF}.orig.$(date +%Y%m%d%H%M%S)"
fi
install -m644 "${FONT_ALIAS_TMP}" "${FONT_ALIAS_CONF}"
rm -f "${FONT_ALIAS_TMP}"

log "Refreshing font and icon caches..."
fc-cache -f >/dev/null 2>&1 || warn "fc-cache failed; run 'fc-cache -f' manually"
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
	for icon_theme in Green-Icons Qogir Qogir-Dark; do
		gtk-update-icon-cache -f "/usr/share/icons/${icon_theme}" >/dev/null 2>&1 || true
	done
fi

# ---------------------------------------------------------------------------
# Services (do not change the default systemd target or the default session)
# ---------------------------------------------------------------------------
if command -v systemctl >/dev/null 2>&1 && [[ -d /run/systemd/system ]]; then
	if systemctl enable --now NetworkManager.service >/dev/null 2>&1; then
		log "NetworkManager enabled and started."
	else
		warn "Could not enable/start NetworkManager. Run: sudo systemctl enable --now NetworkManager"
	fi
else
	warn "systemd is not running; after booting the system run: sudo systemctl enable --now NetworkManager"
fi

# ---------------------------------------------------------------------------
# Report
# ---------------------------------------------------------------------------
log "System installation complete."
printf '\nInstalled session: /usr/share/xsessions/bspwm.desktop\n'
printf 'Session launcher:   /usr/local/bin/exodia-bspwm\n'
printf 'Wallpaper:          /usr/share/backgrounds/wolf.jpeg\n'
printf 'Theme:              /usr/share/themes/Tokyonight-Dark-B\n'
printf 'Icons / cursor:     /usr/share/icons/{Qogir,Qogir-Dark,Green-Icons,Rage-Purple-Cursor}\n\n'
printf 'Next: run setup/deploy-exodia-user.sh as your normal user (not root), then\n'
printf 'log out and pick "BSPWM (Exodia)" in the login manager, or run "startx"\n'
printf 'from a TTY on a machine without a display manager. Plasma (if installed)\n'
printf 'remains the default session.\n'
printf 'The per-user deploy script also installs the extra GTK themes, icons/cursors,\n'
printf 'wallpapers, terminal configs and music/MPD configs used by the 22 BSPWM themes.\n'

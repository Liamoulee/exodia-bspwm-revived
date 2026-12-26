#!/usr/bin/env bash
#
# Exodia BSPWM rice - per-user deployment (run as the desktop user, NOT root)
#
# - Checks that the system-wide installer has run
# - Backs up existing GTK/KDE settings and any replaced files
# - Copies the patched BSPWM config tree to ~/.config/bspwm
# - Deploys Xresources, jgmenu, NetworkManager-dmenu, mpd/ncmpcpp configs
# - Creates ~/.xinitrc for startx only when no ~/.xinitrc exists
# - Does not touch Plasma's session, default session or running display services
#
set -euo pipefail

if [[ "${EUID}" -eq 0 ]]; then
	echo "Run this script as your normal user, not root." >&2
	exit 1
fi

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "${SCRIPT_DIR}/.." && pwd)"
if [[ -n "${EXODIA_SRC:-}" ]]; then
	SRC="${EXODIA_SRC}"
elif [[ -d "${REPO_ROOT}/src/config/bspwm" ]]; then
	# GitHub fork layout: repository root contains src/config/bspwm and setup/
	SRC="${REPO_ROOT}/src/config/bspwm"
else
	# Development/export layout: exodia-bspwm-master/src/config/bspwm
	SRC="${REPO_ROOT}/exodia-bspwm-master/src/config/bspwm"
fi
ASSETS="${EXODIA_ASSETS_DIR:-${SCRIPT_DIR}/assets}"
BACKUP_DIR="${XDG_CONFIG_HOME:-${HOME}/.config}/exodia-backups"

log() { printf '\033[1;35m[exodia]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[exodia][warn]\033[0m %s\n' "$*" >&2; }
die() { printf '\033[1;31m[exodia][error]\033[0m %s\n' "$*" >&2; exit 1; }

[[ -d "${SRC}" && -r "${SRC}/bspwmrc" ]] || die "Missing BSPWM config source at ${SRC}"
for required in \
	"${ASSETS}/Xresources" \
	"${ASSETS}/Xresources.d/fonts" \
	"${ASSETS}/Xresources.d/rxvt-unicode" \
	"${ASSETS}/jgmenu/jgmenurc" \
	"${ASSETS}/jgmenu/prepend.csv" \
	"${ASSETS}/fastfetch/config.jsonc" \
	"${ASSETS}/mpd/mpd.conf" \
	"${ASSETS}/ncmpcpp/config" \
	"${ASSETS}/ncmpcpp/config-art" \
	"${ASSETS}/ncmpcpp/scripts/notify" \
	"${ASSETS}/ncmpcpp/scripts/album-art" \
	"${ASSETS}/ncmpcpp/scripts/ncmpcpp-art" \
	"${ASSETS}/networkmanager-dmenu/nmd.ini" \
	"${ASSETS}/networkmanager-dmenu/config.ini" \
	"${ASSETS}/nmd" \
	"${ASSETS}/ref/user-themes" \
	"${ASSETS}/ref/user-icons" \
	"${ASSETS}/ref/backgrounds" \
	"${SRC}/shell/exodia.bash" \
	"${SRC}/terminal/kitty.conf" \
	"${SRC}/terminal/fish-config.fish" \
	"${SRC}/terminal/starship.toml.template" \
	"${SRC}/themes/Exodia/colorScheme"; do
	[[ -e "${required}" ]] || die "Missing asset: ${required}"
done

# Fail early with an actionable message when the root installer was skipped.
missing_commands=()
for command_name in \
	bspwm sxhkd polybar rofi picom dunst feh jq curl xrdb xrandr setxkbmap \
	xsetroot wmname nmcli python3 git xsettingsd i3lock; do
	if ! command -v "${command_name}" >/dev/null 2>&1; then
		missing_commands+=("${command_name}")
	fi
done
missing_paths=()
for required_path in \
	/usr/local/bin/xqp \
	/usr/local/bin/exodia-bspwm \
	/usr/share/xsessions/bspwm.desktop \
	/usr/share/icons/Green-Icons/index.theme \
	/usr/share/icons/Rage-Purple-Cursor \
	/usr/share/icons/Qogir/index.theme \
	/usr/share/icons/Qogir-Dark/index.theme \
	/usr/share/themes/Tokyonight-Dark-B \
	/usr/share/backgrounds/wolf.jpeg; do
	if [[ ! -e "${required_path}" ]]; then
		missing_paths+=("${required_path}")
	fi
done
if (( ${#missing_commands[@]} > 0 || ${#missing_paths[@]} > 0 )); then
	[[ ${#missing_commands[@]} -eq 0 ]] || warn "Missing commands: ${missing_commands[*]}"
	[[ ${#missing_paths[@]} -eq 0 ]] || warn "Missing system files: ${missing_paths[*]}"
	die "System installation is incomplete. Run setup/install-exodia-root.sh as root first."
fi

mkdir -p "${BACKUP_DIR}"

# XDG user directories (Music, Pictures, ...) for the current locale.
if command -v xdg-user-dirs-update >/dev/null 2>&1; then
	xdg-user-dirs-update >/dev/null 2>&1 || warn "xdg-user-dirs-update failed; using fallback directories"
fi
MUSIC_DIR=""
if command -v xdg-user-dir >/dev/null 2>&1; then
	MUSIC_DIR="$(xdg-user-dir MUSIC 2>/dev/null || true)"
fi
if [[ -z "${MUSIC_DIR}" || "${MUSIC_DIR}" == "${HOME}" ]]; then
	MUSIC_DIR="${HOME}/Music"
fi

escape_sed_replacement() {
	printf '%s' "$1" | sed -e 's/[\\&|]/\\&/g'
}
MUSIC_DIR_SED="$(escape_sed_replacement "${MUSIC_DIR}")"
HOME_SED="$(escape_sed_replacement "${HOME}")"

# Back up a file once (preserve the original KDE/user version for later restore)
backup_once() {
	local file="$1" rel safe backup
	[[ -e "${file}" ]] || return 0
	rel="${file#"${HOME}/"}"
	safe="${rel//\//__}"
	backup="${BACKUP_DIR}/${safe}.bak"
	if [[ ! -e "${backup}" ]]; then
		cp -a -- "${file}" "${backup}"
	fi
}

install_file() {
	# install_file <src> <dest> <mode>
	local src="$1" dest="$2" mode="${3:-644}"
	mkdir -p "$(dirname -- "${dest}")"
	backup_once "${dest}"
	install -m "${mode}" -- "${src}" "${dest}"
}

install_rendered_file() {
	# install_rendered_file <src> <dest> <mode>
	# Replaces @MUSIC_DIR@ with the current XDG music directory.
	local src="$1" dest="$2" mode="${3:-644}" tmp
	mkdir -p "$(dirname -- "${dest}")"
	backup_once "${dest}"
	tmp="$(mktemp "${dest}.exodia.XXXXXX")"
	if ! sed "s|@MUSIC_DIR@|${MUSIC_DIR_SED}|g" -- "${src}" > "${tmp}"; then
		rm -f -- "${tmp}"
		return 1
	fi
	chmod "${mode}" -- "${tmp}"
	mv -f -- "${tmp}" "${dest}"
}

# ---------------------------------------------------------------------------
# 1. Preserve KDE GTK settings before apply-theme can ever edit them
# ---------------------------------------------------------------------------
log "Backing up existing KDE/GTK settings to ${BACKUP_DIR}..."
for f in \
	"${HOME}/.config/gtk-3.0/settings.ini" \
	"${HOME}/.config/gtk-4.0/settings.ini" \
	"${HOME}/.gtkrc-2.0"; do
	backup_once "${f}"
done

# ---------------------------------------------------------------------------
# 2. Deploy BSPWM configuration tree
# ---------------------------------------------------------------------------
log "Deploying BSPWM config to ${HOME}/.config/bspwm..."
mkdir -p "${HOME}/.config"
if [[ -d "${HOME}/.config/bspwm" ]]; then
	tarball="${BACKUP_DIR}/config__bspwm-$(date +%Y%m%d-%H%M%S).tar.gz"
	tar -czf "${tarball}" -C "${HOME}/.config" bspwm || true
	rm -rf "${HOME}/.config/bspwm"
fi
cp -a -- "${SRC}" "${HOME}/.config/bspwm"
find "${HOME}/.config/bspwm" -type d -name '__pycache__' -prune -exec rm -rf {} + 2>/dev/null || true

chmod +x "${HOME}/.config/bspwm/bspwmrc"
find "${HOME}/.config/bspwm/bin" "${HOME}/.config/bspwm/rofi/bin" -type f -exec chmod +x {} + 2>/dev/null || true
find "${HOME}/.config/bspwm/themes" -path '*/polybar/scripts/*' -type f -exec chmod +x {} + 2>/dev/null || true
find "${HOME}/.config/bspwm/themes" -type f \( -name 'apply-theme' -o -name 'launch.sh' \) -exec chmod +x {} + 2>/dev/null || true

# ---------------------------------------------------------------------------
# 2b. Official Exodia theme assets used by the 22 BSPWM themes
#     (extra GTK themes, icon/cursor themes and wallpapers).
#     Existing KDE/user files are not removed; same-named assets are refreshed.
# ---------------------------------------------------------------------------
log "Deploying GTK themes, icons/cursors and wallpapers..."
install -d "${HOME}/.themes" "${HOME}/.icons" "${HOME}/.local/share/backgrounds/exodia"
cp -a -- "${ASSETS}/ref/user-themes/." "${HOME}/.themes/"
cp -a -- "${ASSETS}/ref/user-icons/." "${HOME}/.icons/"
cp -a -- "${ASSETS}/ref/backgrounds/." "${HOME}/.local/share/backgrounds/exodia/"
# Keep the default cursor theme backup untouched if it already exists.
if [[ ! -e "${HOME}/.icons/default/index.theme" && -e "${ASSETS}/ref/Rage-Purple-Cursor" ]]; then
	install -d "${HOME}/.icons/default"
	printf '[Icon Theme]\nName=Default\nInherits=Rage-Purple-Cursor\n' > "${HOME}/.icons/default/index.theme"
fi

# ---------------------------------------------------------------------------
# 3. X resources (colors are refreshed by bspwmrc/bspcolors at session start)
# ---------------------------------------------------------------------------
log "Deploying Xresources..."
if [[ -e "${HOME}/.Xresources" ]]; then backup_once "${HOME}/.Xresources"; fi
sed "s|@HOME@|${HOME_SED}|g" "${ASSETS}/Xresources" > "${HOME}/.Xresources"
mkdir -p "${HOME}/.Xresources.d"
install_file "${ASSETS}/Xresources.d/fonts" "${HOME}/.Xresources.d/fonts"
install_file "${ASSETS}/Xresources.d/rxvt-unicode" "${HOME}/.Xresources.d/rxvt-unicode"
install_file "${SRC}/themes/Exodia/colorScheme" "${HOME}/.Xresources.d/colors"

# ---------------------------------------------------------------------------
# 4. jgmenu (context menu) assets
# ---------------------------------------------------------------------------
log "Deploying jgmenu config..."
mkdir -p "${HOME}/.config/jgmenu" "${HOME}/.local/bin" "${HOME}/.local/share/applications"
install_file "${ASSETS}/jgmenu/jgmenurc" "${HOME}/.config/jgmenu/jgmenurc"
install_file "${ASSETS}/jgmenu/prepend.csv" "${HOME}/.config/jgmenu/prepend.csv"
# jgmenurc uses csv_cmd = pmenu; provide it when the distro only ships jgmenu-pmenu.py
if [[ -x /usr/lib/jgmenu/jgmenu-pmenu.py ]]; then
	ln -sfn /usr/lib/jgmenu/jgmenu-pmenu.py "${HOME}/.local/bin/pmenu"
fi
# hp-uiscan.desktop hardcodes a non-installed Humanity icon path; override it for pmenu/jgmenu
if [[ -r /usr/share/applications/hp-uiscan.desktop ]] && grep -q 'Humanity/devices/48/printer.svg' /usr/share/applications/hp-uiscan.desktop; then
	sed 's#^Icon=.*#Icon=/usr/share/icons/Green-Icons/scalable/apps/printer.svg#' \
		/usr/share/applications/hp-uiscan.desktop > "${HOME}/.local/share/applications/hp-uiscan.desktop"
fi

# ---------------------------------------------------------------------------
# 4c. Terminal: kitty + fish + starship (powerline prompt, themed)
# ---------------------------------------------------------------------------
export PATH="${HOME}/.local/bin:${PATH}"
log "Deploying terminal (kitty + fish + starship)..."
if [[ "${EXODIA_SKIP_LOCAL_TERMINAL:-0}" != "1" ]]; then
	if ! command -v kitty >/dev/null 2>&1 || ! command -v fish >/dev/null 2>&1 || ! command -v starship >/dev/null 2>&1; then
		if [[ -x "${SCRIPT_DIR}/install-exodia-terminal-local.sh" ]]; then
			bash "${SCRIPT_DIR}/install-exodia-terminal-local.sh"
		fi
	fi
fi
install_file "${SRC}/terminal/kitty.conf" "${HOME}/.config/kitty/kitty.conf"
install_file "${SRC}/terminal/fish-config.fish" "${HOME}/.config/fish/config.fish"
if [[ -e "${HOME}/.config/starship.toml" ]]; then
	backup_once "${HOME}/.config/starship.toml"
fi
if [[ -x "${HOME}/.config/bspwm/bin/bspterm-theme" ]]; then
	"${HOME}/.config/bspwm/bin/bspterm-theme" || warn "Could not generate terminal theme files"
fi

# ---------------------------------------------------------------------------
# 4b. Shell theme + fastfetch (interactive bash only; palette untouched)
# ---------------------------------------------------------------------------
log "Deploying shell theme and fastfetch config..."
mkdir -p "${HOME}/.config/fastfetch"
install_file "${ASSETS}/fastfetch/config.jsonc" "${HOME}/.config/fastfetch/config.jsonc"
# ~/.config/bspwm/shell/exodia.bash is deployed with the BSPWM config tree.
BASHRC_FILE="${HOME}/.bashrc"
[[ -e "${BASHRC_FILE}" ]] || touch "${BASHRC_FILE}"
if ! grep -qF '>>> EXODIA_SHELL_THEME >>>' "${BASHRC_FILE}"; then
	backup_once "${BASHRC_FILE}"
	cat >> "${BASHRC_FILE}" <<'EOF'

# >>> EXODIA_SHELL_THEME >>>
# Interactive shell prompt + fastfetch (uses the current palette, changes no colors)
if [[ $- == *i* && -r "${HOME}/.config/bspwm/shell/exodia.bash" ]]; then
	. "${HOME}/.config/bspwm/shell/exodia.bash"
fi
# <<< EXODIA_SHELL_THEME <<<
EOF
fi

# ---------------------------------------------------------------------------
# 5. NetworkManager dmenu helper + configs
# ---------------------------------------------------------------------------
log "Deploying NetworkManager dmenu helper..."
install -Dm755 "${ASSETS}/nmd" "${HOME}/.local/bin/nmd"
mkdir -p "${HOME}/.config/networkmanager-dmenu"
install_file "${ASSETS}/networkmanager-dmenu/nmd.ini" "${HOME}/.config/networkmanager-dmenu/nmd.ini"
install_file "${ASSETS}/networkmanager-dmenu/config.ini" "${HOME}/.config/networkmanager-dmenu/config.ini"

# ---------------------------------------------------------------------------
# 6. mpd + ncmpcpp (music directory follows the XDG user dir)
# ---------------------------------------------------------------------------
log "Deploying mpd/ncmpcpp configs (music directory: ${MUSIC_DIR})..."
mkdir -p "${MUSIC_DIR}" \
	"${HOME}/.config/mpd/playlists" \
	"${HOME}/.ncmpcpp/scripts" \
	"${HOME}/.ncmpcpp/lyrics"
install_rendered_file "${ASSETS}/mpd/mpd.conf" "${HOME}/.config/mpd/mpd.conf"
install_rendered_file "${ASSETS}/ncmpcpp/config" "${HOME}/.ncmpcpp/config"
install_rendered_file "${ASSETS}/ncmpcpp/config-art" "${HOME}/.ncmpcpp/config-art"
for script in notify album-art ncmpcpp-art; do
	install_rendered_file "${ASSETS}/ncmpcpp/scripts/${script}" "${HOME}/.ncmpcpp/scripts/${script}" 755
done
if [[ -f "${ASSETS}/ncmpcpp/scripts/cover.jpg" ]]; then
	install_file "${ASSETS}/ncmpcpp/scripts/cover.jpg" "${HOME}/.ncmpcpp/scripts/cover.jpg"
fi

# Optional fallback avatar used by rofi's powermenu theme
if [[ -f "${ASSETS}/face" && ! -e "${HOME}/.face" ]]; then
	install -m644 "${ASSETS}/face" "${HOME}/.face"
fi

# ---------------------------------------------------------------------------
# 7. startx support (never overwrite an existing ~/.xinitrc)
# ---------------------------------------------------------------------------
XINITRC="${HOME}/.xinitrc"
if [[ ! -e "${XINITRC}" && ! -L "${XINITRC}" ]]; then
	cat > "${XINITRC}" <<'EOF'
#!/bin/sh
# Launch the Exodia BSPWM X11 session from startx/TTY
exec /usr/local/bin/exodia-bspwm
EOF
	chmod 755 "${XINITRC}"
	log "Created ${XINITRC} for startx."
elif ! grep -q '/usr/local/bin/exodia-bspwm' "${XINITRC}"; then
	warn "Existing ${XINITRC} kept unchanged; add 'exec /usr/local/bin/exodia-bspwm' to use startx."
fi

# ---------------------------------------------------------------------------
# 8. PipeWire / WirePlumber user services
# ---------------------------------------------------------------------------
if [[ "${EXODIA_SKIP_SYSTEMD:-0}" == "1" ]]; then
	log "Skipping user systemd service setup (EXODIA_SKIP_SYSTEMD=1)."
elif command -v systemctl >/dev/null 2>&1 && [[ -n "${XDG_RUNTIME_DIR:-}" && -S "${XDG_RUNTIME_DIR}/bus" ]]; then
	if systemctl --user enable --now pipewire.socket pipewire-pulse.socket wireplumber.service >/dev/null 2>&1; then
		log "PipeWire, PipeWire-Pulse and WirePlumber user services enabled."
	else
		warn "Could not enable PipeWire user services. Run: systemctl --user enable --now pipewire.socket pipewire-pulse.socket wireplumber.service"
	fi
else
	warn "systemd user bus not available. After logging in, run: systemctl --user enable --now pipewire.socket pipewire-pulse.socket wireplumber.service"
fi

# ---------------------------------------------------------------------------
# Report
# ---------------------------------------------------------------------------
log "User deployment complete."
printf '\nConfig:      %s/.config/bspwm\n' "${HOME}"
printf 'Backups:     %s\n' "${BACKUP_DIR}"
printf 'Music dir:   %s\n' "${MUSIC_DIR}"
printf '\nLaunch the session:\n'
printf '  - Display manager: log out and choose "BSPWM (Exodia)" (X11 session).\n'
printf '  - TTY without a display manager: run "startx" (uses %s).\n' "${XINITRC}"
printf 'Plasma (if installed) remains installed; its session and default session are unchanged.\n'

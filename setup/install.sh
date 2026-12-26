#!/usr/bin/env bash
#
# Exodia BSPWM rice - one-command installer.
#
# Run this script as your normal user (never with sudo):
#   bash /path/to/setup/install.sh
#
# It runs the system-wide installer as root (sudo, doas, pkexec or su), then
# runs the per-user deployment as the current user.
#
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
ROOT_SCRIPT="${SCRIPT_DIR}/install-exodia-root.sh"
USER_SCRIPT="${SCRIPT_DIR}/deploy-exodia-user.sh"

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
	cat <<EOF
Usage: bash "$0"

Runs:
  1. ${ROOT_SCRIPT} (as root, official repository packages only)
  2. ${USER_SCRIPT} (as your normal user)

Do not run this wrapper with sudo; it asks for elevation only for step 1.
EOF
	exit 0
fi
if [[ $# -gt 0 ]]; then
	echo "Unknown argument: $1" >&2
	exit 2
fi

if [[ "${EUID}" -eq 0 ]]; then
	echo "Run this installer as your normal desktop user, not as root." >&2
	echo "It will request root privileges for the system package step." >&2
	exit 1
fi

for file in "${ROOT_SCRIPT}" "${USER_SCRIPT}"; do
	[[ -r "${file}" ]] || { echo "Missing installer script: ${file}" >&2; exit 1; }
done

if ! command -v pacman >/dev/null 2>&1; then
	echo "This installer targets Arch Linux / EndeavourOS and requires pacman." >&2
	exit 1
fi

printf '\033[1;35m[exodia]\033[0m Step 1/2: system packages and shared assets (root)\n'

run_root_installer() {
	# Forward the supported overrides through the elevation boundary.
	local name env_bin root_command
	local -a root_env=() root_cmd=()
	for name in \
		EXODIA_SKIP_PACMAN_UPGRADE \
		EXODIA_ASSETS_DIR \
		EXODIA_REF_DIR \
		EXODIA_WALLPAPER; do
		if [[ -n "${!name+x}" ]]; then
			root_env+=("${name}=${!name}")
		fi
	done
	env_bin="$(command -v env || printf '/usr/bin/env')"
	root_cmd=("${env_bin}" "${root_env[@]}" bash "${ROOT_SCRIPT}")

	# Try each elevation method until one authenticates and starts the script.
	# Only elevation failures fall through; if the installer itself runs and
	# fails, its non-zero status is propagated by set -e.
	if command -v sudo >/dev/null 2>&1 && sudo -v; then
		sudo -- "${root_cmd[@]}"
		return
	fi
	if command -v doas >/dev/null 2>&1; then
		if doas -- true; then
			doas -- "${root_cmd[@]}"
			return
		fi
	fi
	if [[ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]] && command -v pkexec >/dev/null 2>&1; then
		pkexec "${root_cmd[@]}"
		return
	fi
	printf -v root_command '%q ' "${root_cmd[@]}"
	su - root -c "${root_command% }"
}

run_root_installer

printf '\033[1;35m[exodia]\033[0m Step 2/2: per-user configuration (current user)\n'
bash "${USER_SCRIPT}"

printf '\n\033[1;35m[exodia]\033[0m Installation finished.\n'
printf 'Log out and choose "BSPWM (Exodia)" (X11), or run "startx" from a TTY.\n'

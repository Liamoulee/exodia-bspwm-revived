#!/usr/bin/env bash
#
# Exodia BSPWM rice - no-root local terminal install (kitty + fish + starship)
#
# Use this only when the root system install cannot be run. It downloads the
# official repository packages (never AUR) with pacman and extracts them under
# ~/.local, keeping the system untouched:
#   ~/.local/bin/{kitty,kitten,fish,starship}
#   ~/.local/lib/kitty/... (kitty's embedded Python, fonts, terminfo, kittens)
#
# Running setup/install-exodia-root.sh installs the same packages system-wide.
set -euo pipefail

if [[ "${EUID}" -eq 0 ]]; then
	echo "Run this script as your normal user, not root." >&2
	exit 1
fi

FORCE=0
if [[ "${1:-}" == "--force" ]]; then
	FORCE=1
fi

BIN_DIR="${HOME}/.local/bin"
LIB_DIR="${HOME}/.local/lib"
FISH_COMPLETIONS="${HOME}/.config/fish/completions"

log() { printf '\033[1;35m[exodia-terminal]\033[0m %s\n' "$*"; }

declare -a packages=()
for package in kitty fish starship; do
	if [[ -x "/usr/bin/${package}" ]]; then
		continue
	fi
	if [[ "${FORCE}" -eq 0 && -x "${BIN_DIR}/${package}" ]]; then
		continue
	fi
	packages+=("${package}")
done

if [[ ${#packages[@]} -eq 0 ]]; then
	log "kitty, fish and starship are already available."
	exit 0
fi

for tool in pacman bsdtar curl; do
	if ! command -v "${tool}" >/dev/null 2>&1; then
		echo "Missing required tool: ${tool}" >&2
		exit 1
	fi
done

TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/exodia-terminal.XXXXXX")"
trap 'rm -rf "${TMP_DIR}"' EXIT

log "Resolving official repository packages: ${packages[*]}"
mapfile -t urls < <(pacman -Sp "${packages[@]}" 2>/dev/null | grep -E '^https?://' || true)
if [[ ${#urls[@]} -eq 0 ]]; then
	echo "Unable to resolve official package URLs with pacman -Sp." >&2
	exit 1
fi

mkdir -p "${TMP_DIR}/pkg" "${TMP_DIR}/root"
for url in "${urls[@]}"; do
	file_name="$(basename "${url}")"
	log "Downloading ${file_name}"
	curl -fL --retry 3 --connect-timeout 20 --max-time 600 -o "${TMP_DIR}/pkg/${file_name}" "${url}"
	if ! bsdtar -tf "${TMP_DIR}/pkg/${file_name}" >/dev/null 2>&1; then
		echo "Downloaded file is not a valid package archive: ${file_name}" >&2
		exit 1
	fi
	bsdtar -xf "${TMP_DIR}/pkg/${file_name}" -C "${TMP_DIR}/root"
done

mkdir -p "${BIN_DIR}" "${LIB_DIR}" "${FISH_COMPLETIONS}"

if [[ -x "${TMP_DIR}/root/usr/bin/kitty" ]]; then
	log "Installing kitty under ${HOME}/.local (Python runtime, fonts, terminfo, kittens)..."
	rm -rf "${LIB_DIR}/kitty"
	cp -a "${TMP_DIR}/root/usr/lib/kitty" "${LIB_DIR}/kitty"
	find "${LIB_DIR}/kitty" -type d -name '__pycache__' -prune -exec rm -rf {} + 2>/dev/null || true
	install -m755 "${TMP_DIR}/root/usr/bin/kitty" "${BIN_DIR}/kitty"
	install -m755 "${TMP_DIR}/root/usr/bin/kitten" "${BIN_DIR}/kitten"
	for completion in "${TMP_DIR}/root/usr/lib/kitty/shell-integration/fish/vendor_completions.d/"*.fish; do
		[[ -r "${completion}" ]] || continue
		install -m644 "${completion}" "${FISH_COMPLETIONS}/$(basename "${completion}")"
	done
fi

if [[ -x "${TMP_DIR}/root/usr/bin/fish" ]]; then
	log "Installing fish under ${HOME}/.local/bin..."
	install -m755 "${TMP_DIR}/root/usr/bin/fish" "${BIN_DIR}/fish"
fi

if [[ -x "${TMP_DIR}/root/usr/bin/starship" ]]; then
	log "Installing starship under ${HOME}/.local/bin..."
	install -m755 "${TMP_DIR}/root/usr/bin/starship" "${BIN_DIR}/starship"
	completion="${TMP_DIR}/root/usr/share/fish/vendor_completions.d/starship.fish"
	if [[ -r "${completion}" ]]; then
		install -m644 "${completion}" "${FISH_COMPLETIONS}/starship.fish"
	fi
fi

# Verify every requested tool is now executable (system or user install).
for package in kitty fish starship; do
	if [[ -x "${BIN_DIR}/${package}" ]]; then
		"${BIN_DIR}/${package}" --version >/dev/null
		log "OK: ${BIN_DIR}/${package} ($("${BIN_DIR}/${package}" --version 2>/dev/null | tr '\n' ' ' | cut -c1-60))"
	elif [[ -x "/usr/bin/${package}" ]]; then
		"/usr/bin/${package}" --version >/dev/null
		log "OK: /usr/bin/${package} (system package)"
	else
		echo "Installation failed for ${package}." >&2
		exit 1
	fi
done

log "Local terminal install complete."
if [[ ! ":${PATH}:" == *":${BIN_DIR}:"* ]]; then
	log "Add ${BIN_DIR} to PATH for shells outside BSPWM."
fi

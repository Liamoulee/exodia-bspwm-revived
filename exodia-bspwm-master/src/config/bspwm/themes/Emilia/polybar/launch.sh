#!/usr/bin/env bash

#####################################
#                                   #
#  @author      : 00xWolf           #
#    GitHub    : @mmsaeed509       #
#    Developer : Mahmoud Mohamed   #
#  﫥  Copyright : Exodia OS         #
#                                   #
#####################################

# Files and Directories #
DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )"
CONFIG_FILE="$HOME/.config/bspwm/exodia.conf"

conf_get() {
	sed -n "s/^[[:space:]]*$1[[:space:]]*=[[:space:]]*//p" "${CONFIG_FILE}" 2>/dev/null | head -n1 | sed 's/[[:space:]]*$//'
}

BAR=$(conf_get polybar); BAR=${BAR:-Exodia}
POLYBAR_DIR="$HOME/.config/bspwm/themes/${BAR}/polybar"
# Prefer the theme directory this script belongs to (used by bspbar for the selected theme) #
if [[ -r "${DIR}/config" ]]; then
	POLYBAR_DIR="${DIR}"
fi
SFILE="${POLYBAR_DIR}/system"
CONFIG="${POLYBAR_DIR}/config"
MONITORS=$(conf_get multi-bar-monitors); MONITORS=${MONITORS:-false}
POLYBAR_LOG="${EXODIA_POLYBAR_LOG:-}"

command -v polybar >/dev/null 2>&1 || exit 0
[[ -r "${CONFIG}" ]] || exit 0

# Detect system variable values for polybar modules #
CARD=""
if [[ -d /sys/class/backlight ]]; then
	CARD=$(ls /sys/class/backlight 2>/dev/null | head -n 1)
elif [[ -d /sys/class/leds ]]; then
	CARD=$(ls /sys/class/leds 2>/dev/null | grep -m1 'backlight' || true)
fi

BATTERY=""
ADAPTER=""
if [[ -d /sys/class/power_supply ]]; then
	for ps in /sys/class/power_supply/*; do
		[[ -d "$ps" ]] || continue
		name=$(basename "$ps")
		type=$(cat "${ps}/type" 2>/dev/null || true)
		if [[ "$type" == "Battery" && -z "$BATTERY" ]]; then
			BATTERY="$name"
		elif [[ "$type" == "Mains" && -z "$ADAPTER" ]]; then
			ADAPTER="$name"
		fi
	done
fi

INTERFACE="$(ip route show default 2>/dev/null | awk '{print $5; exit}')"
if [[ -z "$INTERFACE" ]]; then
	INTERFACE=$(ip -o link show up 2>/dev/null | awk -F': ' '$2 != "lo" {print $2; exit}')
fi

GET_VALUES() {
	[[ -r "${SFILE}" ]] || return 0
	[[ -n "${ADAPTER}" ]] && sed -i -E "s/^adapter[[:space:]]*=.*/adapter = ${ADAPTER}/" "${SFILE}" 2>/dev/null || true
	[[ -n "${BATTERY}" ]] && sed -i -E "s/^battery[[:space:]]*=.*/battery = ${BATTERY}/" "${SFILE}" 2>/dev/null || true
	[[ -n "${CARD}" ]] && sed -i -E "s/^graphics_card[[:space:]]*=.*/graphics_card = ${CARD}/" "${SFILE}" 2>/dev/null || true
	[[ -n "${INTERFACE}" ]] && sed -i -E "s/^network_interface[[:space:]]*=.*/network_interface = ${INTERFACE}/" "${SFILE}" 2>/dev/null || true
}

display_key() {
	printf '%s' "${DISPLAY:-:0}" | tr -c 'A-Za-z0-9_.-' '_'
}

polybar_pidfile() {
	printf '%s/exodia-polybar-%s.pids' "${XDG_RUNTIME_DIR:-/tmp}" "$(display_key)"
}

proc_display() {
	[[ -r "/proc/$1/environ" ]] || return 0
	tr '\0' '\n' < "/proc/$1/environ" 2>/dev/null | sed -n 's/^DISPLAY=//p' | head -n1
}

list_monitors() {
	polybar --list-monitors 2>/dev/null \
		| sed -n 's/^[[:space:]]*\([^:]*\):.*/\1/p' \
		| sed 's/^[[:space:]]*//;s/[[:space:]]*$//' \
		| awk 'NF && !seen[$0]++'
}

primary_monitor() {
	local -a all
	local m primary candidate
	mapfile -t all < <(list_monitors)
	(( ${#all[@]} )) || return 0

	# Respect an explicit MONITOR if it is still connected.
	if [[ -n "${MONITOR:-}" ]]; then
		for m in "${all[@]}"; do
			if [[ "$m" == "${MONITOR}" ]]; then
				printf '%s\n' "${MONITOR}"
				return 0
			fi
		done
	fi

	# Prefer the RandR primary monitor, then the first connected monitor.
	primary=$(xrandr --query 2>/dev/null | awk '/ connected primary/{print $1; exit}')
	if [[ -n "${primary}" ]]; then
		for m in "${all[@]}"; do
			if [[ "$m" == "${primary}" ]]; then
				printf '%s\n' "${primary}"
				return 0
			fi
		done
	fi

	# BSPWM's primary monitor, if set, otherwise the first listed monitor.
	if command -v bspc >/dev/null 2>&1; then
		candidate=$(bspc query -M -m --names 2>/dev/null | head -n1)
		if [[ -n "${candidate}" ]]; then
			for m in "${all[@]}"; do
				if [[ "$m" == "${candidate}" ]]; then
					printf '%s\n' "${candidate}"
					return 0
				fi
			done
		fi
	fi
	printf '%s\n' "${all[0]}"
}

stop_polybar() {
	local pid_file pid dpy alive
	pid_file=$(polybar_pidfile)
	if [[ -r "${pid_file}" ]]; then
		for pid in $(cat "${pid_file}" 2>/dev/null); do
			kill "${pid}" 2>/dev/null || true
		done
		rm -f "${pid_file}" 2>/dev/null || true
	fi

	# Only stop Polybar instances attached to this X display; other X sessions
	# (Plasma, another BSPWM display, nested test display) must keep their bars.
	local current="${DISPLAY:-:0}"
	for pid in $(pgrep -u "$UID" -x polybar 2>/dev/null); do
		dpy=$(proc_display "${pid}")
		[[ "${dpy}" == "${current}" ]] || continue
		kill "${pid}" 2>/dev/null || true
	done

	for _ in {1..20}; do
		alive=0
		for pid in $(pgrep -u "$UID" -x polybar 2>/dev/null); do
			dpy=$(proc_display "${pid}")
			[[ "${dpy}" == "${current}" ]] && { alive=1; break; }
		done
		(( alive )) || break
		sleep 0.2
	done
	for pid in $(pgrep -u "$UID" -x polybar 2>/dev/null); do
		dpy=$(proc_display "${pid}")
		[[ "${dpy}" == "${current}" ]] || continue
		kill -9 "${pid}" 2>/dev/null || true
	done

	# Stop leftover Polybar helper scripts (cava, weather, check-network, ...)
	# on this display before starting the next theme's bars.
	for pid in $(pgrep -u "$UID" -f '/polybar/scripts/' 2>/dev/null); do
		[[ "${pid}" == "$$" ]] && continue
		dpy=$(proc_display "${pid}")
		[[ "${dpy}" == "${current}" ]] || continue
		kill "${pid}" 2>/dev/null || true
	done
	sleep 0.2
	for pid in $(pgrep -u "$UID" -f '/polybar/scripts/' 2>/dev/null); do
		[[ "${pid}" == "$$" ]] && continue
		dpy=$(proc_display "${pid}")
		[[ "${dpy}" == "${current}" ]] || continue
		kill -9 "${pid}" 2>/dev/null || true
	done
}

bar_has_modules() {
	local bar="$1" cfg="$2"
	awk -v bar="${bar}" '
		BEGIN { inbar = 0; found = 0 }
		/^[[:space:]]*\[bar\// {
			line = $0
			sub(/^[[:space:]]*\[bar\//, "", line)
			sub(/\].*$/, "", line)
			inbar = (line == bar)
			next
		}
		/^[[:space:]]*\[/ { inbar = 0; next }
		inbar && /^[[:space:]]*modules-(left|center|right)[[:space:]]*=/ {
			sub(/^[^=]*=[[:space:]]*/, "")
			sub(/[[:space:]]+$/, "")
			if (length($0) > 0) found = 1
		}
		END { exit !found }
	' "${cfg}"
}

launch_bars() {
	local pid_file bar
	pid_file=$(polybar_pidfile)
	mapfile -t BAR_NAMES < <(sed -n 's/^[[:space:]]*\[bar\/\([^]]*\)\].*/\1/p' "${CONFIG}" | awk '!seen[$0]++')
	if [[ ${#BAR_NAMES[@]} -eq 0 ]]; then
		BAR_NAMES=(main)
	fi
	for bar in "${BAR_NAMES[@]}"; do
		bar_has_modules "${bar}" "${CONFIG}" || continue
		if [[ -n "${POLYBAR_LOG}" ]]; then
			mkdir -p "$(dirname -- "${POLYBAR_LOG}")" 2>/dev/null || true
			polybar -q "${bar}" -c "${CONFIG}" >>"${POLYBAR_LOG}" 2>&1 &
		else
			polybar -q "${bar}" -c "${CONFIG}" >/dev/null 2>&1 &
		fi
		printf '%s\n' "$!" >> "${pid_file}"
	done
}

# Launch selected polybar theme #
GET_VALUES
stop_polybar
: > "$(polybar_pidfile)" 2>/dev/null || true

mapfile -t CONNECTED_MONITORS < <(list_monitors)
if [[ ${#CONNECTED_MONITORS[@]} -eq 0 ]]; then
	echo "exodia: no monitor detected for Polybar" >&2
	exit 0
fi

if [[ "${MONITORS}" == "true" ]]; then
	# One complete bar set on every connected monitor.
	TARGET_MONITORS=("${CONNECTED_MONITORS[@]}")
else
	# Default: one clean bar set on the primary monitor only. A second screen
	# remains fully usable by BSPWM without duplicating/detaching the bars.
	PRIMARY_MONITOR=$(primary_monitor)
	if [[ -n "${PRIMARY_MONITOR}" ]]; then
		TARGET_MONITORS=("${PRIMARY_MONITOR}")
	else
		TARGET_MONITORS=("${CONNECTED_MONITORS[0]}")
	fi
fi

for MON in "${TARGET_MONITORS[@]}"; do
	[[ -n "${MON}" ]] || continue
	export MONITOR="${MON}"
	launch_bars
done

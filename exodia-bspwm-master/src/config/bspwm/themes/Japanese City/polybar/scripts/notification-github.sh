#!/usr/bin/env bash

# GitHub unread notifications module for polybar #
BSPWM_DIR="$HOME/.config/bspwm"

conf_get() {
	sed -n "s/^[[:space:]]*$1[[:space:]]*=[[:space:]]*//p" "${BSPWM_DIR}/exodia.conf" 2>/dev/null | head -n1 | sed 's/[[:space:]]*$//'
}

USERNAME=$(conf_get github-username)
ACCESS_TOKEN=$(conf_get github-access-token)

notifications=0
if [[ -n "$USERNAME" && -n "$ACCESS_TOKEN" ]] && command -v jq >/dev/null 2>&1; then
	json=$(curl -sf --max-time 8 -u "${USERNAME}:${ACCESS_TOKEN}" \
		-H 'Accept: application/vnd.github+json' \
		https://api.github.com/notifications 2>/dev/null || true)
	if [[ -n "$json" ]]; then
		n=$(jq '[.[] | select(.unread == true)] | length' <<<"$json" 2>/dev/null || echo 0)
		[[ "$n" =~ ^[0-9]+$ ]] && notifications="$n"
	fi
fi

printf '%%{T3} %s' "$notifications"

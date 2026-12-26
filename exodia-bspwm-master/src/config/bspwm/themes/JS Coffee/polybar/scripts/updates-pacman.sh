#!/usr/bin/env bash

if command -v checkupdates >/dev/null 2>&1; then
	updates=$(timeout 20 checkupdates 2>/dev/null | wc -l)
else
	updates=0
fi

if [[ "${updates:-0}" -gt 0 ]]; then
	echo "$updates"
else
	echo "0"
fi

# Exodia BSPWM shell theme (bash)
#
# Sourced from ~/.bashrc for interactive shells. It only customizes the shell:
#   - shows fastfetch once when the shell opens
#   - renders a two-line prompt with user@host, directory and git branch
# All colors are the ANSI colors already mapped by the current terminal palette;
# no palette, terminal theme or Exodia color file is modified here.

if [[ -z "${_EXODIA_SHELL_THEME_LOADED:-}" ]]; then
	_EXODIA_SHELL_THEME_LOADED=1

	# Fastfetch on every interactive terminal shell.
	if [[ $- == *i* && -t 1 ]] && command -v fastfetch >/dev/null 2>&1; then
		if [[ -r "${HOME}/.config/fastfetch/config.jsonc" ]]; then
			fastfetch --config "${HOME}/.config/fastfetch/config.jsonc"
		else
			fastfetch
		fi
	fi

	# Prompt colors: existing terminal palette only (magenta / blue / cyan / dim white).
	__exodia_c_reset='\[\e[0m\]'
	__exodia_c_magenta='\[\e[1;35m\]'
	__exodia_c_blue='\[\e[1;34m\]'
	__exodia_c_cyan='\[\e[1;36m\]'
	__exodia_c_dim='\[\e[2;37m\]'

	__exodia_set_prompt() {
		local branch=''
		local git_segment=''

		if command -v git >/dev/null 2>&1; then
			branch=$(GIT_OPTIONAL_LOCKS=0 git rev-parse --abbrev-ref HEAD 2>/dev/null) || branch=''
			if [[ "${branch}" == "HEAD" ]]; then
				branch=$(GIT_OPTIONAL_LOCKS=0 git rev-parse --short HEAD 2>/dev/null) || branch=''
			fi
			if [[ -n "${branch}" ]]; then
				git_segment=" ${__exodia_c_blue} ${branch}${__exodia_c_reset}"
			fi
		fi

		PS1="${__exodia_c_magenta}╭─${__exodia_c_reset} ${__exodia_c_blue} \u@\h${__exodia_c_reset} ${__exodia_c_dim}${__exodia_c_reset} ${__exodia_c_cyan}\w${__exodia_c_reset}${git_segment}"$'\n'"${__exodia_c_magenta}╰─${__exodia_c_reset}${__exodia_c_cyan}❯${__exodia_c_reset} "
	}

	# Keep any existing PROMPT_COMMAND entries and prepend the prompt refresh.
	if [[ "$(declare -p PROMPT_COMMAND 2>/dev/null)" == "declare -a"* ]]; then
		PROMPT_COMMAND=(__exodia_set_prompt "${PROMPT_COMMAND[@]}")
	else
		PROMPT_COMMAND="__exodia_set_prompt${PROMPT_COMMAND:+; ${PROMPT_COMMAND}}"
	fi
	__exodia_set_prompt
fi

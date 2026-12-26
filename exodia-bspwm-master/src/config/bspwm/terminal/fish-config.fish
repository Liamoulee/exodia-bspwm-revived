# Exodia fish shell configuration
# Deployed as ~/.config/fish/config.fish by setup/deploy-exodia-user.sh.
#
# Interactive fish shells show fastfetch once at startup and use the Starship
# powerline prompt whose colors are generated from the active Exodia theme.

# Per-user installs (kitty, fish, starship) live in ~/.local/bin.
if test -d "$HOME/.local/bin"
    fish_add_path "$HOME/.local/bin"
end

if status is-interactive
    set -g fish_greeting

    if command -q fastfetch
        if test -r "$HOME/.config/fastfetch/config.jsonc"
            fastfetch --config "$HOME/.config/fastfetch/config.jsonc"
        else
            fastfetch
        end
    end

    if command -q starship
        starship init fish | source
    end
end

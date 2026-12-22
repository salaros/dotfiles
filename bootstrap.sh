#!/bin/bash
# Clones (or updates) the dotfiles and runs the installer.
#
#   curl -fsSL https://raw.githubusercontent.com/salaros/dotfiles/master/bootstrap.sh | bash
#
# DOTFILES_DIR   where the checkout lives (default: ~/.dotfiles)
# DOTFILES_REPO  what to clone (default: https://github.com/salaros/dotfiles)
# Arguments are passed on to install.sh:  ... | bash -s -- --no-reload

# Everything runs from main, called on the last line, so a download that was
# cut off half way runs nothing
main() {
    local dir="${DOTFILES_DIR:-$HOME/.dotfiles}"
    local repo="${DOTFILES_REPO:-https://github.com/salaros/dotfiles}"

    if ! command -v git > /dev/null 2>&1; then
        echo "git is required" >&2
        return 1
    fi

    if [ -d "$dir/.git" ]; then
        git -C "$dir" pull --ff-only || return 1
    elif [ -e "$dir" ]; then
        echo "$dir exists and is not a git checkout" >&2
        return 1
    else
        git clone "$repo" "$dir" || return 1
    fi

    bash "$dir/install.sh" "$@"
}

main "$@"

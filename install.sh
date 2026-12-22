#!/bin/bash
# Links this repo's dotfiles into $HOME:
#   home/<name>          ->  ~/.<name>
#   bin/                 ->  ~/.bin   (when the repo has a bin/ folder)
#   config/<app>/<file>  ->  ~/.config/<app>/<file>
# Real files that are in the way are moved to ~/.var/backup first, except a real
# ~/.gitconfig, which is kept as ~/.gitconfig.local when that is free.
#
# Usage: bash install.sh [--no-reload]
#   --no-reload   do not replace the current shell with a fresh one at the end

cd "$(dirname "$0")" || exit 1
repo="$(pwd)"

reload=true
for arg in "$@"; do
    case "$arg" in
        --no-reload) reload=false ;;
        *) echo "Unknown option: $arg" >&2; exit 2 ;;
    esac
done

# Links $1 at $2. A real file at $2 is first moved into the backup folder $3;
# a real folder at $2 is left alone.
link_dotfile() {
    local source="$1" dotfile="$2" backup="$3"
    if [ -d "$dotfile" ] && [ ! -L "$dotfile" ]; then
        echo "Skipping $dotfile: a real folder is in the way"
        return
    fi
    if [ -e "$dotfile" ] && [ ! -L "$dotfile" ]; then
        mkdir -pv "$backup"
        mv -v --backup=numbered "$dotfile" "$backup/" || return
    fi
    ln -sfnv "$source" "$dotfile"
}

mkdir -pv ~/.var/backup/dotfiles ~/.local/bin

# Retire links that point into this repo at something it no longer ships
echo "Retiring links to files this repo no longer ships"
in_git=false
git rev-parse --is-inside-work-tree > /dev/null 2>&1 && in_git=true
for dotfile in "$HOME"/.[!.]* "$HOME"/.config/*/*; do
    # Only symlinks pointing into this repo are ours to touch
    [ -L "$dotfile" ] || continue
    target="$(readlink "$dotfile")"
    [[ "$target" == "$repo"/* ]] || continue
    if [ ! -e "$target" ]; then
        rm -fv "$dotfile"
    elif $in_git \
        && ! git ls-files --error-unmatch -- "$target" > /dev/null 2>&1 \
        && [ -n "$(git log --no-renames --diff-filter=D --format=%h -1 -- "$target" 2> /dev/null)" ]; then
        # The repo deleted this path, and a program that saved through the link
        # recreated it inside the checkout: hand it back as a real file
        rm -fv "$dotfile" && mv -v "$target" "$dotfile"
        echo "Handed back $dotfile: the repo deleted it. To ship it again, put it back and \"git add\" it"
    fi
done

# A real ~/.gitconfig holds the user's name, email and credentials, and the
# shipped one reads ~/.gitconfig.local last: keep theirs there instead of in the
# backup folder. Not when that name is taken, and not when their file includes
# it, which would make it include itself.
gitconfig="$HOME/.gitconfig"
if [ -f "$repo/home/gitconfig" ] && [ -f "$gitconfig" ] && [ ! -L "$gitconfig" ] \
    && [ ! -e "$gitconfig.local" ] && [ ! -L "$gitconfig.local" ] \
    && ! grep -qF ".gitconfig.local" "$gitconfig"; then
    echo
    mv -v "$gitconfig" "$gitconfig.local" \
        && echo "Kept your git settings as $gitconfig.local: they override the ones from this repo"
fi

# Everything in home/ is linked as ~/.<name>
echo
echo "Linking dotfiles"
for file in "$repo"/home/*; do
    [ -e "$file" ] || continue
    link_dotfile "$file" "$HOME/.$(basename "$file")" "$HOME/.var/backup/dotfiles"
done

# bin/, when the repo has one, is linked as ~/.bin for executables
if [ -d "$repo/bin" ]; then
    echo
    echo "Linking ~/.bin"
    if [ -L "$HOME/.bin" ] && [ "$(readlink "$HOME/.bin")" != "$repo/bin" ]; then
        # A ~/.bin link of the user's own stays as it is
        echo "Keeping $HOME/.bin: it already links to $(readlink "$HOME/.bin")"
    else
        link_dotfile "$repo/bin" "$HOME/.bin" "$HOME/.var/backup/dotfiles"
    fi
fi

# Every file in config/<app>/ is linked into ~/.config/<app>/
echo
echo "Linking app configs into ~/.config"
for folder in "$repo"/config/*/; do
    [ -d "$folder" ] || continue
    app="$(basename "$folder")"
    mkdir -pv "$HOME/.config/$app"
    for file in "$folder"*; do
        [ -e "$file" ] || continue
        link_dotfile "$file" "$HOME/.config/$app/$(basename "$file")" "$HOME/.var/backup/.config/$app"
    done
done

# Reload Bash with the new settings, unless told not to, nobody is at the
# terminal (piped install), or this runs inside an Ansible playbook
if $reload && [ -t 0 ] && [ -z "$(find "$HOME/.ansible/tmp" -mindepth 1 -print -quit 2> /dev/null)" ]; then
    # shellcheck source=/dev/null
    source ~/.profile && echo "Reloading Bash with the new settings."
    exec bash
else
    echo
    echo "Open a new shell to pick up the new settings."
fi

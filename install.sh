#!/bin/bash
# Links this repo's dotfiles into $HOME:
#   home/<name>          ->  ~/.<name>
#   bin/                 ->  ~/.bin
#   config/<app>/<file>  ->  ~/.config/<app>/<file>
# Real files that are in the way are moved to ~/.var/backup first.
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

nocolor=$'\e[0m'
bold=$(tput bold)                         # make colors bold/bright
red="$bold$(tput setaf 1)"                # bright red text
yellow="$bold$(tput setaf 3)"             # bright yellow text
purple=$(tput setaf 5)                    # magenta text
pink="$bold$purple"                       # bright magenta text
darkcyan=$(tput setaf 6)                  # dim cyan text
cyan="$bold$darkcyan"                     # bright cyan text
white="$bold$(tput setaf 7)"              # bright white text

# Prints the "Done" line that closes each step
step_done() {
    printf '%s[\u2713] Done!\n\n%s' "$white" "$nocolor"
}

# Links $1 at $2. A real file at $2 is first moved into the backup folder $3;
# a real folder at $2 is left alone.
link_dotfile() {
    local source="$1" dotfile="$2" backup="$3"
    if [ -d "$dotfile" ] && [ ! -L "$dotfile" ]; then
        printf '%sSkipping %s: a real folder is in the way%s\n' "$red" "$dotfile" "$nocolor"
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
printf '%sRetiring links to files this repo no longer ships\n\n' "$red"
autostart="$HOME/.config/autostart"
in_git=false
git rev-parse --is-inside-work-tree > /dev/null 2>&1 && in_git=true
for dotfile in "$HOME"/.[!.]* "$HOME"/.config/*/*; do
    # Only symlinks pointing into this repo are ours to touch
    [ -L "$dotfile" ] || continue
    target="$(readlink "$dotfile")"
    [[ "$target" == "$repo"/* ]] || continue
    if [ ! -e "$target" ]; then
        rm -fv "$dotfile"
        # Devilspie was started at login only to apply the rules from that folder
        if [ "$dotfile" = "$HOME/.devilspie" ] && grep -qsF "Exec=/usr/bin/devilspie" "$autostart/devilspie.desktop"; then
            rm -fv "$autostart/devilspie.desktop"
        fi
    elif $in_git \
        && ! git ls-files --error-unmatch -- "$target" > /dev/null 2>&1 \
        && [ -n "$(git log --no-renames --diff-filter=D --format=%h -1 -- "$target" 2> /dev/null)" ]; then
        # The repo deleted this path, and a program that saved through the link
        # recreated it inside the checkout: hand it back as a real file
        rm -fv "$dotfile" && mv -v "$target" "$dotfile"
        printf '%sHanded back %s: the repo deleted it. To ship it again, put it back and "git add" it%s\n' "$red" "$dotfile" "$nocolor"
    fi
done
for entry in headphones-fix gnome-wallpaper-changer; do
    # Autostart entries whose script is gone from ~/.bin
    if [ ! -e "$HOME/.bin/$entry" ] && grep -qsF "Exec=$HOME/.bin/$entry" "$autostart/$entry.desktop"; then
        rm -fv "$autostart/$entry.desktop"
    fi
done
step_done

# Everything in home/ is linked as ~/.<name>
printf '%sDotfiles\n\n' "$purple"
for file in "$repo"/home/*; do
    [ -e "$file" ] || continue
    link_dotfile "$file" "$HOME/.$(basename "$file")" "$HOME/.var/backup/dotfiles"
done
step_done

# ~/.bin holds some useful executables
printf '%s~/.bin folder for executables\n\n' "$cyan"
if [ -L "$HOME/.bin" ] && [ "$(readlink "$HOME/.bin")" != "$repo/bin" ]; then
    # A ~/.bin link of the user's own stays as it is
    printf '%sKeeping %s: it already links to %s%s\n' "$red" "$HOME/.bin" "$(readlink "$HOME/.bin")" "$nocolor"
else
    link_dotfile "$repo/bin" "$HOME/.bin" "$HOME/.var/backup/dotfiles"
fi
step_done

# Every file in config/<app>/ is linked into ~/.config/<app>/
printf '%s~/.config folder for app configs\n\n' "$darkcyan"
for folder in "$repo"/config/*/; do
    [ -d "$folder" ] || continue
    app="$(basename "$folder")"
    mkdir -pv "$HOME/.config/$app"
    for file in "$folder"*; do
        [ -e "$file" ] || continue
        link_dotfile "$file" "$HOME/.config/$app/$(basename "$file")" "$HOME/.var/backup/.config/$app"
    done
done
step_done

# Reload Bash with the new settings, unless told not to, nobody is at the
# terminal (piped install), or this runs inside an Ansible playbook
if $reload && [ -t 0 ] && [ -z "$(find "$HOME/.ansible/tmp" -mindepth 1 -print -quit 2> /dev/null)" ]; then
    # shellcheck source=/dev/null
    source ~/.profile && echo "${yellow}Reloading the ${pink}Bash${yellow} with new settings!${nocolor}"
    exec bash
else
    echo "${yellow}Open a new shell to pick up the new settings.${nocolor}"
fi

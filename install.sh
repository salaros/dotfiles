#!/bin/bash
# Links this repo's dotfiles into $HOME:
#   home/<name>          ->  ~/.<name>
#   bin/                 ->  ~/.bin   (when the repo has a bin/ folder)
#   config/<app>/<file>  ->  ~/.config/<app>/<file>, or under $XDG_CONFIG_HOME
#   ssh/config           ->  ~/.ssh/config
# Real files that are in the way are moved to ~/.var/backup first, except a real
# ~/.gitconfig or ~/.ssh/config, which is kept as ~/.gitconfig.local or
# ~/.ssh/config.local when that name is free.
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

# Programs look for their settings in $XDG_CONFIG_HOME when it is set to an
# absolute path, and in ~/.config otherwise
confdir="$HOME/.config"
[[ "${XDG_CONFIG_HOME:-}" == /* ]] && confdir="${XDG_CONFIG_HOME%/}"

mkdir -pv ~/.var/backup/dotfiles ~/.local/bin

# Retire links that point into this repo at something it no longer ships
echo "Retiring links to files this repo no longer ships"
in_git=false
git rev-parse --is-inside-work-tree > /dev/null 2>&1 && in_git=true
# ~/.config is checked too when settings live elsewhere now: an earlier run
# without XDG_CONFIG_HOME linked there
candidates=("$HOME"/.[!.]* "$confdir"/*/* "$HOME/.ssh/config")
[ "$confdir" = "$HOME/.config" ] || candidates+=("$HOME"/.config/*/*)
for dotfile in "${candidates[@]}"; do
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

# Every file in config/<app>/ is linked into <settings folder>/<app>/
echo
echo "Linking app configs into $confdir"
for folder in "$repo"/config/*/; do
    [ -d "$folder" ] || continue
    app="$(basename "$folder")"
    mkdir -pv "$confdir/$app"
    for file in "$folder"*; do
        [ -e "$file" ] || continue
        link_dotfile "$file" "$confdir/$app/$(basename "$file")" "$HOME/.var/backup/.config/$app"
    done
done

# ssh/config is linked as ~/.ssh/config. A real one holds the user's hosts, and
# the shipped one reads ~/.ssh/config.local first: keep theirs there, under the
# same conditions as the git settings above. ssh refuses a config file that
# others can write to, which is how a checkout on a Windows drive looks.
if [ -f "$repo/ssh/config" ]; then
    echo
    echo "Linking ~/.ssh/config"
    sshconfig="$HOME/.ssh/config"
    if [ -n "$(find "$repo/ssh/config" -perm /022)" ]; then
        echo "Skipping $sshconfig: others can write to $repo/ssh/config, so ssh would refuse it (chmod go-w fixes that)"
    else
        [ -d "$HOME/.ssh" ] || mkdir -v -m 700 "$HOME/.ssh"
        if [ -f "$sshconfig" ] && [ ! -L "$sshconfig" ] \
            && [ ! -e "$sshconfig.local" ] && [ ! -L "$sshconfig.local" ] \
            && ! grep -qF "config.local" "$sshconfig"; then
            mv -v "$sshconfig" "$sshconfig.local" \
                && echo "Kept your ssh settings as $sshconfig.local: they override the ones from this repo"
        fi
        link_dotfile "$repo/ssh/config" "$sshconfig" "$HOME/.var/backup/.ssh"
    fi
fi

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

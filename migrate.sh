#!/bin/bash
# One-time clean-up for a machine that used this repo before the home/ layout, then a normal
# install. It removes the login entries that started programs whose scripts and
# rules this repo no longer ships. A machine set up after that needs install.sh
# only.
#
# Usage: bash migrate.sh [install.sh options]

cd "$(dirname "$0")" || exit 1
repo="$(pwd)"
autostart="$HOME/.config/autostart"

# Devilspie was started at login only to apply the rules from ~/.devilspie,
# which linked into this repo. The link may be dangling or, after an earlier
# install.sh, already gone; rules of the user's own in a real folder stay.
if [ ! -e "$HOME/.devilspie" ] && grep -qsF "Exec=/usr/bin/devilspie" "$autostart/devilspie.desktop"; then
    rm -fv "$autostart/devilspie.desktop"
fi

# Login entries whose script is gone from ~/.bin
for entry in headphones-fix gnome-wallpaper-changer; do
    if [ ! -e "$HOME/.bin/$entry" ] && grep -qsF "Exec=$HOME/.bin/$entry" "$autostart/$entry.desktop"; then
        rm -fv "$autostart/$entry.desktop"
    fi
done

exec bash "$repo/install.sh" "$@"

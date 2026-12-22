#!/bin/bash
# Runs install.sh and bootstrap.sh against throwaway homes and checks what they
# leave behind. Nothing outside a temporary folder is touched.
#
# Usage: bash tests/install.sh

# Each check is a command or a [ test ] followed by "ok $?": the status of the
# test is exactly what is meant, so the warning about it does not apply.
# shellcheck disable=SC2319

root="$(cd "$(dirname "$0")/.." && pwd)" || exit 1
base="$(mktemp -d)" || exit 1
trap 'rm -rf "$base"' EXIT

# The installer colours its output with tput, which needs a terminal type
export TERM=xterm
unset DOTFILES_DIR DOTFILES_REPO

# Git hooks and "git rebase --exec" export these, and they override "git -C":
# without this the scratch commits below would land in the real repository
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR GIT_PREFIX

# From here on git must not read the caller's own ~/.gitconfig (commit signing,
# hooks, templates); every test below replaces this home with its own
HOME="$base/home of setup"
export HOME
mkdir -p "$HOME"

failures=0

# ok <exit status> <description>: records one check
ok() {
    if [ "$1" -eq 0 ]; then
        echo "  ok    $2"
    else
        echo "  FAIL  $2"
        failures=$((failures + 1))
    fi
}

links_to() { [ -L "$1" ] && [ "$(readlink "$1")" = "$2" ]; }
real_file() { [ -f "$1" ] && [ ! -L "$1" ]; }
absent() { [ ! -e "$1" ] && [ ! -L "$1" ]; }

# Git in the scratch checkout, with an identity so commits work anywhere
g() { git -C "$repo" -c user.name=test -c user.email=test@example.com "$@"; }

# Starts a test with an empty home; the paths have spaces on purpose
new_home() {
    echo "$1"
    HOME="$base/home of $1"
    export HOME
    mkdir -p "$HOME"
}

# Runs the installer the way a pipe or a script would: no terminal on stdin
run_install() {
    (cd / && bash "$repo/install.sh" "$@" < /dev/null > "$base/out" 2> "$base/err")
}

# A scratch checkout whose history deleted two files, like the real repo's
repo="$base/dot files"
mkdir -p "$repo"
cp -R "$root"/. "$repo"
rm -rf "$repo/.git"
g init -q
echo "old" > "$repo/xinputrc"
echo "old" > "$repo/config/gtk-3.0/bookmarks"
g add -A
g commit -q -m "Old layout"
g rm -q xinputrc config/gtk-3.0/bookmarks
g commit -q -m "Current layout"

# ---------------------------------------------------------------------------
new_home "fresh home"
run_install
ok $? "exits 0"
[ ! -s "$base/err" ]
ok $? "prints nothing on stderr"
missing=0
for file in "$repo"/home/*; do
    links_to "$HOME/.$(basename "$file")" "$file" || missing=$((missing + 1))
done
ok "$missing" "links every file in home/ as ~/.<name>"
links_to "$HOME/.bin" "$repo/bin"
ok $? "links ~/.bin"
links_to "$HOME/.config/gtk-3.0/settings.ini" "$repo/config/gtk-3.0/settings.ini"
ok $? "links config/<app>/<file> into ~/.config/<app>/"
grep -q "Open a new shell" "$base/out"
ok $? "says to open a new shell when it does not reload"

# ---------------------------------------------------------------------------
new_home "old layout"
mkdir -p "$HOME/.config/gtk-3.0"
ln -s "$repo/bashrc" "$HOME/.bashrc"                 # old root path, dangling now
ln -s "$repo/xbindkeysrc" "$HOME/.xbindkeysrc"       # retired, dangling
ln -s "$repo/xinputrc" "$HOME/.xinputrc"             # retired ...
echo "saved" > "$repo/xinputrc"                      # ... and recreated through the link
ln -s "$repo/config/gtk-3.0/bookmarks" "$HOME/.config/gtk-3.0/bookmarks"
echo "saved" > "$repo/config/gtk-3.0/bookmarks"
echo "mine" > "$HOME/.gitconfig"                     # real files in the way
echo "mine" > "$HOME/.config/gtk-3.0/settings.ini"
ln -s /elsewhere "$HOME/.foreign"                    # somebody else's link
mkdir "$HOME/.screenrc"                              # a real folder in the way
run_install
ok $? "exits 0"
[ ! -s "$base/err" ]
ok $? "prints nothing on stderr"
links_to "$HOME/.bashrc" "$repo/home/bashrc"
ok $? "re-points a link to an old root path into home/"
absent "$HOME/.xbindkeysrc"
ok $? "removes a dangling link to a retired file"
real_file "$HOME/.xinputrc" && [ "$(cat "$HOME/.xinputrc")" = "saved" ]
ok $? "hands a recreated retired dotfile back as a real file"
real_file "$HOME/.config/gtk-3.0/bookmarks"
ok $? "hands a recreated retired config file back as a real file"
[ -z "$(g status --porcelain)" ]
ok $? "leaves the checkout clean"
links_to "$HOME/.gitconfig" "$repo/home/gitconfig" && [ "$(cat "$HOME/.var/backup/dotfiles/.gitconfig")" = "mine" ]
ok $? "backs up a real dotfile, then links"
[ "$(cat "$HOME/.var/backup/.config/gtk-3.0/settings.ini")" = "mine" ]
ok $? "backs up a real config file"
links_to "$HOME/.foreign" /elsewhere
ok $? "leaves a link that points elsewhere alone"
[ -d "$HOME/.screenrc" ] && [ ! -L "$HOME/.screenrc" ] && absent "$HOME/.screenrc/screenrc"
ok $? "skips a real folder that is in the way"

echo "old layout, second run"
backups_before="$(find "$HOME/.var" -type f | wc -l)"
echo "new" > "$repo/home/newthing"
run_install
run_install
ok $? "exits 0"
[ "$(find "$HOME/.var" -type f | wc -l)" -eq "$backups_before" ]
ok $? "adds no backups"
links_to "$HOME/.newthing" "$repo/home/newthing" && real_file "$repo/home/newthing"
ok $? "links a new untracked file in home/ and keeps it in the checkout"
rm "$repo/home/newthing"

# ---------------------------------------------------------------------------
new_home "own bin link"
mkdir "$base/own bin"
ln -s "$base/own bin" "$HOME/.bin"
run_install
links_to "$HOME/.bin" "$base/own bin"
ok $? "keeps a ~/.bin link that points somewhere else"

# ---------------------------------------------------------------------------
new_home "options"
run_install --nonsense
status=$?
[ "$status" -eq 2 ] && absent "$HOME/.bashrc"
ok $? "rejects an unknown option with exit 2 and installs nothing"
run_install --no-reload
ok $? "accepts --no-reload"

# ---------------------------------------------------------------------------
new_home "bootstrap"
export DOTFILES_REPO="$repo" DOTFILES_DIR="$HOME/my dotfiles"
(cd / && bash > "$base/out" 2> "$base/err" < "$repo/bootstrap.sh")
ok $? "piped into bash, exits 0"
links_to "$HOME/.bashrc" "$DOTFILES_DIR/home/bashrc"
ok $? "clones and links from the clone"
(cd / && bash > "$base/out" 2> "$base/err" < "$repo/bootstrap.sh")
ok $? "run again, updates the clone and exits 0"

new_home "bootstrap refusal"
export DOTFILES_DIR="$HOME/not a checkout"
mkdir "$DOTFILES_DIR"
(cd / && bash > "$base/out" 2> "$base/err" < "$repo/bootstrap.sh")
status=$?
[ "$status" -eq 1 ] && absent "$HOME/.bashrc"
ok $? "refuses a folder that is not a git checkout"

echo
if [ "$failures" -gt 0 ]; then
    echo "$failures check(s) failed. Output of the last run:"
    cat "$base/out" "$base/err"
    exit 1
fi
echo "All checks passed."

#!/bin/bash
# Runs install.sh and bootstrap.sh against throwaway homes and checks what they
# leave behind. Nothing outside a temporary folder is touched.
#
# Usage: bash tests/install.sh

# Each check is a command or a [ test ] followed by "ok $?": the status of the
# test is exactly what is meant, so the warning about it does not apply.
# shellcheck disable=SC2319

# Start again with an empty environment, so nothing the caller exported can
# steer git or the installer. Git hooks and "git rebase --exec" export GIT_DIR
# and its relatives, which override "git -C" and would land the scratch commits
# below in the real repository; GitHub's runners set XDG_CONFIG_HOME, which
# sends git past the ~/.config of each test home. The second start is marked
# by an argument and not by a variable, which a caller could have exported.
if [ "${1:-}" != "--clean-environment" ]; then
    exec env -i PATH="$PATH" TERM="${TERM:-dumb}" bash "$0" --clean-environment
fi

root="$(cd "$(dirname "$0")/.." && pwd)" || exit 1
base="$(mktemp -d)" || exit 1
trap 'rm -rf "$base"' EXIT

# Git must not read the caller's own ~/.gitconfig either (commit signing, hooks,
# templates); every test below replaces this home with its own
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
chmod 644 "$repo/ssh/config"                         # as a checkout on a Linux drive has it
mkdir -p "$repo/bin"                                 # the real repo ships no bin/ right now
echo "#!/bin/sh" > "$repo/bin/tool"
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
links_to "$HOME/.ssh/config" "$repo/ssh/config" && [ "$(stat -c %a "$HOME/.ssh")" = "700" ]
ok $? "links ~/.ssh/config and makes ~/.ssh private"
echo "*.ignored-everywhere" >> "$repo/config/git/ignore"
mkdir "$HOME/work" && git -C "$HOME/work" init -q && touch "$HOME/work/a.ignored-everywhere"
[ -z "$(git -C "$HOME/work" status --porcelain)" ]
ok $? "git reads the global ignore list from ~/.config/git/ignore"
g checkout -q -- config/git/ignore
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
echo "mine" > "$HOME/.curlrc"                        # real files in the way
printf '[user]\n\tname = Mine\n' > "$HOME/.gitconfig" # the user's own git settings
echo "mine" > "$HOME/.config/gtk-3.0/settings.ini"
ln -s /elsewhere "$HOME/.foreign"                    # somebody else's link
mkdir "$HOME/.screenrc"                              # a real folder in the way
echo "mine" > "$HOME/.bashrc.local"                  # this machine's own settings
ln -s "$repo/home/gitignore" "$HOME/.gitignore"      # moved to config/git/ignore, dangling
mkdir -m 700 "$HOME/.ssh"
printf 'Host mine\n    HostName example.com\n' > "$HOME/.ssh/config" # the user's own hosts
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
links_to "$HOME/.curlrc" "$repo/home/curlrc" && [ "$(cat "$HOME/.var/backup/dotfiles/.curlrc")" = "mine" ]
ok $? "backs up a real dotfile, then links"
links_to "$HOME/.gitconfig" "$repo/home/gitconfig" && real_file "$HOME/.gitconfig.local" && absent "$HOME/.var/backup/dotfiles/.gitconfig"
ok $? "keeps a real ~/.gitconfig as ~/.gitconfig.local, then links"
[ "$(cd / && git config --get user.name)" = "Mine" ]
ok $? "git still reads the user's own settings"
[ "$(cat "$HOME/.var/backup/.config/gtk-3.0/settings.ini")" = "mine" ]
ok $? "backs up a real config file"
links_to "$HOME/.foreign" /elsewhere
ok $? "leaves a link that points elsewhere alone"
[ -d "$HOME/.screenrc" ] && [ ! -L "$HOME/.screenrc" ] && absent "$HOME/.screenrc/screenrc"
ok $? "skips a real folder that is in the way"
real_file "$HOME/.bashrc.local" && [ "$(cat "$HOME/.bashrc.local")" = "mine" ]
ok $? "leaves ~/.bashrc.local alone"
absent "$HOME/.gitignore" && links_to "$HOME/.config/git/ignore" "$repo/config/git/ignore"
ok $? "replaces the old ~/.gitignore link with ~/.config/git/ignore"
links_to "$HOME/.ssh/config" "$repo/ssh/config" && real_file "$HOME/.ssh/config.local" && absent "$HOME/.var/backup/.ssh/config"
ok $? "keeps a real ~/.ssh/config as ~/.ssh/config.local, then links"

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
new_home "git settings, local file taken"
echo "[user]" > "$HOME/.gitconfig"
echo "[alias]" > "$HOME/.gitconfig.local"
run_install
[ "$(cat "$HOME/.gitconfig.local")" = "[alias]" ] && [ "$(cat "$HOME/.var/backup/dotfiles/.gitconfig")" = "[user]" ]
ok $? "backs ~/.gitconfig up when ~/.gitconfig.local exists, and leaves that alone"

new_home "git settings that include the local file"
printf '[include]\n\tpath = ~/.gitconfig.local\n' > "$HOME/.gitconfig"
run_install
absent "$HOME/.gitconfig.local" && real_file "$HOME/.var/backup/dotfiles/.gitconfig"
ok $? "backs ~/.gitconfig up when it includes ~/.gitconfig.local itself"

# ---------------------------------------------------------------------------
new_home "ssh settings, local file taken"
mkdir -m 700 "$HOME/.ssh"
echo "Host mine" > "$HOME/.ssh/config"
echo "Host local" > "$HOME/.ssh/config.local"
run_install
links_to "$HOME/.ssh/config" "$repo/ssh/config" && [ "$(cat "$HOME/.var/backup/.ssh/config")" = "Host mine" ] && [ "$(cat "$HOME/.ssh/config.local")" = "Host local" ]
ok $? "backs ~/.ssh/config up when ~/.ssh/config.local exists, and leaves that alone"

new_home "ssh settings others can write to"
chmod 666 "$repo/ssh/config"
echo "Host mine" > "$base/mine"
mkdir -m 700 "$HOME/.ssh" && cp "$base/mine" "$HOME/.ssh/config"
run_install
status=$?
chmod 644 "$repo/ssh/config"
[ "$status" -eq 0 ] && real_file "$HOME/.ssh/config" && absent "$HOME/.ssh/config.local" && grep -q "Skipping .*ssh/config" "$base/out"
ok $? "skips ~/.ssh/config when ssh would refuse the shipped file"

# ---------------------------------------------------------------------------
new_home "settings folder set by XDG_CONFIG_HOME"
xdg="$HOME/my settings"
mkdir -p "$xdg/gtk-3.0" "$HOME/.config/gtk-3.0"
ln -s "$repo/config/gtk-3.0/gone" "$xdg/gtk-3.0/gone"            # dangling, in the folder in use
ln -s "$repo/config/gtk-3.0/gone" "$HOME/.config/gtk-3.0/gone"   # dangling, left by a run without it
XDG_CONFIG_HOME="$xdg/" run_install
links_to "$xdg/git/ignore" "$repo/config/git/ignore" && absent "$HOME/.config/git"
ok $? "links config/<app>/<file> into \$XDG_CONFIG_HOME/<app>/ and not into ~/.config"
absent "$xdg/gtk-3.0/gone" && absent "$HOME/.config/gtk-3.0/gone"
ok $? "retires dangling links in both settings folders"
echo "*.ignored-everywhere" >> "$repo/config/git/ignore"
mkdir "$HOME/work" && git -C "$HOME/work" init -q && touch "$HOME/work/a.ignored-everywhere"
[ -z "$(XDG_CONFIG_HOME="$xdg" git -C "$HOME/work" status --porcelain)" ]
ok $? "git reads the global ignore list from there"
g checkout -q -- config/git/ignore

new_home "settings folder, relative XDG_CONFIG_HOME"
XDG_CONFIG_HOME="relative/settings" run_install
links_to "$HOME/.config/git/ignore" "$repo/config/git/ignore" && absent "/relative" && absent "$repo/relative"
ok $? "ignores a relative XDG_CONFIG_HOME and links into ~/.config"

new_home "no bin folder"
ln -s "$repo/bin" "$HOME/.bin"                       # left by an earlier install
mv "$repo/bin" "$base/bin aside"
run_install
status=$?
mv "$base/bin aside" "$repo/bin"
[ "$status" -eq 0 ] && absent "$HOME/.bin"
ok $? "without bin/ in the repo, links no ~/.bin and retires an old one"

# ---------------------------------------------------------------------------
new_home "options"
run_install --nonsense
status=$?
[ "$status" -eq 2 ] && absent "$HOME/.bashrc"
ok $? "rejects an unknown option with exit 2 and installs nothing"
run_install --no-reload
ok $? "accepts --no-reload"

# ---------------------------------------------------------------------------
new_home "migration"
mkdir -p "$HOME/.config/autostart"
ln -s "$repo/devilspie" "$HOME/.devilspie"           # retired rules folder, dangling
ln -s "$repo/bin" "$HOME/.bin"
echo "Exec=/usr/bin/devilspie" > "$HOME/.config/autostart/devilspie.desktop"
echo "Exec=$HOME/.bin/headphones-fix" > "$HOME/.config/autostart/headphones-fix.desktop"
echo "Exec=/usr/bin/other" > "$HOME/.config/autostart/other.desktop"
(cd / && bash "$repo/migrate.sh" --no-reload < /dev/null > "$base/out" 2> "$base/err")
ok $? "migrate.sh exits 0"
absent "$HOME/.config/autostart/devilspie.desktop" && absent "$HOME/.config/autostart/headphones-fix.desktop"
ok $? "removes the login entries of retired programs"
real_file "$HOME/.config/autostart/other.desktop"
ok $? "keeps other login entries"
absent "$HOME/.devilspie" && links_to "$HOME/.bashrc" "$repo/home/bashrc"
ok $? "then installs as usual"

new_home "install without migration"
mkdir -p "$HOME/.config/autostart"
ln -s "$repo/devilspie" "$HOME/.devilspie"
echo "Exec=/usr/bin/devilspie" > "$HOME/.config/autostart/devilspie.desktop"
run_install
real_file "$HOME/.config/autostart/devilspie.desktop"
ok $? "install.sh alone leaves login entries alone"
(cd / && bash "$repo/migrate.sh" --no-reload < /dev/null > "$base/out" 2> "$base/err")
absent "$HOME/.config/autostart/devilspie.desktop"
ok $? "migrate.sh still removes them after install.sh ran first"

new_home "migration, own devilspie rules"
mkdir -p "$HOME/.config/autostart" "$HOME/.devilspie"
echo "Exec=/usr/bin/devilspie" > "$HOME/.config/autostart/devilspie.desktop"
(cd / && bash "$repo/migrate.sh" --no-reload < /dev/null > "$base/out" 2> "$base/err")
real_file "$HOME/.config/autostart/devilspie.desktop"
ok $? "keeps the devilspie entry of somebody with rules of their own"

# ---------------------------------------------------------------------------
# Only .bashrc is linked here, so the shell below starts no ssh-agent
new_home "local settings"
ln -s "$repo/home/bashrc" "$HOME/.bashrc"
echo 'echo "local settings loaded"' > "$HOME/.bashrc.local"
bash -i -c true < /dev/null 2> /dev/null | grep -q "local settings loaded"
ok $? "an interactive shell reads ~/.bashrc.local"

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

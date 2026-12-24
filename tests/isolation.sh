#!/bin/bash
# Checks that tests/install.sh stays inside its temporary folder even when the
# caller's git setup is hostile: it runs the installer tests the way a git hook
# would, with git pointed at another repository and at a home whose git config
# makes every commit fail. It does so once with the variables a hook sets, once
# for each git variable on its own, and once with XDG_CONFIG_HOME pointing at a
# settings folder that breaks commits too.
#
# Usage: bash tests/isolation.sh

root="$(cd "$(dirname "$0")/.." && pwd)" || exit 1
base="$(mktemp -d)" || exit 1
trap 'rm -rf "$base"' EXIT

# This script's own git calls must not depend on the caller's setup either
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR GIT_PREFIX
HOME="$base/empty home"
export HOME
mkdir -p "$HOME"

failures=0
pass() { echo "  ok    $1"; }
fail() {
    echo "  FAIL  $1"
    failures=$((failures + 1))
}

# A decoy standing in for the repository a hook would be running in
decoy="$base/decoy repo"

# Every file of the decoy with a checksum: new objects, moved refs and changed
# files all show up here. The index is left out, because "git status" may
# rewrite it without changing what it holds; its entries are compared instead.
decoy_files() {
    find "$decoy" -type f ! -path "$decoy/.git/index" -exec cksum {} + | sort
}

# Builds the decoy afresh, so that damage done in one run cannot hide or fake
# damage in the next, and records what it looks like
new_decoy() {
    rm -rf "$decoy"
    mkdir -p "$decoy/sub"
    git -C "$decoy" init -q || exit 1
    echo "tracked" > "$decoy/file"
    echo "tracked" > "$decoy/sub/file"
    git -C "$decoy" add file sub/file || exit 1
    git -C "$decoy" -c user.name=test -c user.email=test@example.com commit -q -m "Decoy" || exit 1
    head_before="$(git -C "$decoy" rev-parse HEAD)" || exit 1
    index_before="$(git -C "$decoy" ls-files -s)" || exit 1
    files_before="$(decoy_files)"
}

# A git command that fails here means the decoy is broken, not that it is clean
decoy_intact() {
    local head index status
    head="$(git -C "$decoy" rev-parse HEAD 2> /dev/null)" || return 1
    index="$(git -C "$decoy" ls-files -s 2> /dev/null)" || return 1
    status="$(git -C "$decoy" status --porcelain 2> /dev/null)" || return 1
    [ "$head" = "$head_before" ] && [ "$index" = "$index_before" ] &&
        [ -z "$status" ] && [ "$(decoy_files)" = "$files_before" ]
}

new_decoy

# A home whose git config signs every commit with a key that does not exist
hostile="$base/hostile home"
mkdir -p "$hostile"
printf '[commit]\n\tgpgsign = true\n[user]\n\tsigningkey = NOSUCHKEY\n' > "$hostile/.gitconfig"
# The same settings where git looks when XDG_CONFIG_HOME is set
mkdir -p "$hostile/settings/git"
cp "$hostile/.gitconfig" "$hostile/settings/git/config"

echo "hostile git setup"

# Control: the hostile home really does break commits, or the runs below prove nothing
if HOME="$hostile" git -C "$decoy" -c user.name=test -c user.email=test@example.com \
    commit -q --allow-empty -m "Must not be created" > /dev/null 2>&1; then
    fail "the hostile home blocks commits (control)"
else
    pass "the hostile home blocks commits (control)"
fi

# hook_run <label> <VARIABLE=value>...: runs the installer tests in the hostile
# home with those variables set, then checks the tests and a fresh decoy
hook_run() {
    local label="$1"
    shift

    new_decoy
    echo "== $label ==" >> "$base/out"
    if env HOME="$hostile" "$@" bash "$root/tests/install.sh" >> "$base/out" 2>&1; then
        pass "$label: the installer tests pass"
    else
        fail "$label: the installer tests pass"
    fi

    if decoy_intact; then
        pass "$label: the other repository is untouched"
    else
        fail "$label: the other repository is untouched"
    fi
}

hook_run "as a git hook" "GIT_DIR=$decoy/.git" "GIT_INDEX_FILE=$decoy/.git/index"
hook_run "GIT_DIR" "GIT_DIR=$decoy/.git"
hook_run "GIT_WORK_TREE" "GIT_WORK_TREE=$decoy"
hook_run "GIT_INDEX_FILE" "GIT_INDEX_FILE=$decoy/.git/index"
hook_run "GIT_OBJECT_DIRECTORY" "GIT_OBJECT_DIRECTORY=$decoy/.git/objects"
hook_run "GIT_COMMON_DIR" "GIT_COMMON_DIR=$decoy/.git"
hook_run "GIT_PREFIX" "GIT_PREFIX=sub/"
hook_run "XDG_CONFIG_HOME" "XDG_CONFIG_HOME=$hostile/settings"

# gpg may leave a folder of its own there, so only links count
if [ "$(find "$hostile" -type l | wc -l)" -eq 0 ]; then
    pass "nothing was installed into the caller's home"
else
    fail "nothing was installed into the caller's home"
fi

echo
if [ "$failures" -gt 0 ]; then
    echo "$failures check(s) failed. Output of the installer tests:"
    cat "$base/out"
    exit 1
fi
echo "All checks passed."

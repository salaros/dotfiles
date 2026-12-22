#!/bin/bash
# Checks that tests/install.sh stays inside its temporary folder even when the
# caller's git setup is hostile: it runs the installer tests the way a git hook
# would, with git pointed at another repository and at a home whose git config
# makes every commit fail.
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
mkdir -p "$decoy"
git -C "$decoy" init -q || exit 1
echo "tracked" > "$decoy/file"
git -C "$decoy" add file || exit 1
git -C "$decoy" -c user.name=test -c user.email=test@example.com commit -q -m "Decoy" || exit 1
head_before="$(git -C "$decoy" rev-parse HEAD)" || exit 1

# A home whose git config signs every commit with a key that does not exist
hostile="$base/hostile home"
mkdir -p "$hostile"
printf '[commit]\n\tgpgsign = true\n[user]\n\tsigningkey = NOSUCHKEY\n' > "$hostile/.gitconfig"

echo "hostile git setup"

# Control: the hostile home really does break commits, or the run below proves nothing
if HOME="$hostile" git -C "$decoy" -c user.name=test -c user.email=test@example.com \
    commit -q --allow-empty -m "Must not be created" > /dev/null 2>&1; then
    fail "the hostile home blocks commits (control)"
else
    pass "the hostile home blocks commits (control)"
fi

# The installer tests, run the way a git hook would run them
if HOME="$hostile" GIT_DIR="$decoy/.git" GIT_INDEX_FILE="$decoy/.git/index" \
    bash "$root/tests/install.sh" > "$base/out" 2>&1; then
    pass "the installer tests pass"
else
    fail "the installer tests pass"
fi

if [ "$(git -C "$decoy" rev-parse HEAD)" = "$head_before" ]; then
    pass "the other repository gained no commit"
else
    fail "the other repository gained no commit"
fi

if [ -z "$(git -C "$decoy" status --porcelain)" ]; then
    pass "the other repository's index and files are untouched"
else
    fail "the other repository's index and files are untouched"
fi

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

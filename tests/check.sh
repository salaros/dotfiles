#!/bin/bash
# Runs every check the CI workflow runs, which calls this script too.
#
# Usage: bash tests/check.sh

cd "$(dirname "$0")/.." || exit 1

failed=()

# step <name> <command>...: runs one check and remembers a failure
step() {
    local name="$1"
    shift
    echo
    echo "== $name"
    "$@" || failed+=("$name")
}

# Scripts that are run, and the files in home/ that a shell sources
scripts=(install.sh bootstrap.sh migrate.sh tests/*.sh)
sourced=(home/bash* home/profile home/exports home/aliases)
# bin/ may be missing or empty, and only the files in it are scripts
for file in bin/*; do
    [ -f "$file" ] && scripts+=("$file")
done

syntax() {
    local file status=0
    for file in "${scripts[@]}" "${sourced[@]}"; do
        if [ ! -f "$file" ]; then
            echo "$file is missing: update the lists in tests/check.sh"
            status=1
        else
            bash -n "$file" || status=1
        fi
    done
    return "$status"
}

lint() {
    if ! command -v shellcheck > /dev/null; then
        echo "shellcheck is not installed (Debian and Ubuntu: sudo apt install shellcheck)"
        return 1
    fi
    shellcheck install.sh bootstrap.sh migrate.sh tests/*.sh
}

step "Syntax of every shell file" syntax
step "ShellCheck" lint
step "Installer tests" bash tests/install.sh
step "Isolation of the installer tests" bash tests/isolation.sh

echo
if [ "${#failed[@]}" -gt 0 ]; then
    echo "Failed:"
    printf '  %s\n' "${failed[@]}"
    exit 1
fi
echo "Every check passed."

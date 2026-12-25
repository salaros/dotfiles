# Working in this repo

- **Checks:** `bash tests/check.sh` runs everything CI runs. It needs Linux and ShellCheck.
- **On Windows:** run it in WSL from a copy on the Linux drive (`cp -r` the checkout into `mktemp -d`); under `/mnt/c` the tests take minutes and every file looks writable by others, which the ssh rule in `install.sh` refuses.
- **Reviewing:** apply [CODING_STANDARDS.md](CODING_STANDARDS.md).
- **Layout and installer rules:** the header of [install.sh](install.sh) and the README's layout table.
- **ssh in tests:** `ssh` takes the home folder from the password database, so a fake `$HOME` cannot show what it reads. Use `ssh -G -F <file>`.
- **Branches:** `master` is the default. Pull requests are merged with a merge commit, and a pushed branch is merged into, never rebased.

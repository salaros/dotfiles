# Coding standards

Read these when reviewing a change. `bash tests/check.sh` covers syntax, ShellCheck and the installer's behaviour, so nothing here repeats what it enforces.

## Shipped settings are passive defaults

A file in `home/`, `config/` or `ssh/` holds defaults that suit any machine and any person. Accounts, names, email addresses, hosts, registries, tokens and keys belong in the per-machine files: `~/.bashrc.local`, `~/.gitconfig.local`, `~/.ssh/config.local`.

## Somebody's own settings survive an install

- A real file in the way is moved to `~/.var/backup`. Where the program can read a second file, it is kept as that program's `.local` file instead, and the shipped file reads it so that it wins.
- The installer touches a link only when the link points into this checkout.
- A file or folder the installer cannot place safely is skipped with a message that says why.

## A shipped file has been run with its program

The pull request names each new or changed settings file that was loaded by its program, and each one that was not, with the reason.

## Installer behaviour comes with a test

A new rule in `install.sh`, `migrate.sh` or `bootstrap.sh` gets a check in `tests/install.sh` that fails without it. The tests run in throwaway homes under an empty environment; a test that needs a variable passes it to that one command.

## Comments and messages

- A comment says why the line exists, in a full sentence.
- A message the installer prints names the path it acted on and, when it skipped something, what the person can do about it.

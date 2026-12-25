Salaros' Linux dotfiles
============

This is a collection of dotfiles and scripts I use for customizing Linux (mostly Debian and Debian-based distros)

## Installation

Requires `git` and `bash`

```bash
curl -fsSL https://raw.githubusercontent.com/salaros/dotfiles/master/bootstrap.sh | bash
```

This clones the repo to `~/.dotfiles` and runs the installer. Running the same line again updates an existing install. Open a new shell afterwards to pick up the settings.

Or by hand:

```bash
git clone https://github.com/salaros/dotfiles .dotfiles && cd .dotfiles && bash install.sh
```

## Layout

| In the repo | Linked as |
| --- | --- |
| `home/<name>` | `~/.<name>` |
| `bin/` (if present) | `~/.bin` |
| `config/<app>/<file>` | `~/.config/<app>/<file>`, or `$XDG_CONFIG_HOME/<app>/<file>` when that is set |
| `ssh/config` | `~/.ssh/config` |

To add a dotfile, put it in `home/` (or `config/<app>/`) and run `install.sh` again. Real files that are in the way are moved to `~/.var/backup`. A real `~/.gitconfig` is kept as `~/.gitconfig.local` instead, so your name, email and credentials keep working, and a real `~/.ssh/config` as `~/.ssh/config.local`, so your hosts do. Links to files the repo no longer ships are removed.

## Settings for one machine

Put anything that belongs to one machine only, or that should stay out of git, into `~/.bashrc.local`. `~/.bashrc` reads it if it exists, after the aliases and the prompt, and the installer never touches it. Git has the same in `~/.gitconfig.local`, and ssh in `~/.ssh/config.local`.

## Checks

`bash tests/check.sh` runs what CI runs: a syntax check of every shell file, ShellCheck, the installer tests and a test that those tests stay inside their temporary folder. It needs Linux and ShellCheck. [CODING_STANDARDS.md](CODING_STANDARDS.md) holds the rules a change is reviewed against.

## Coming from the old layout

A machine that used this repo before the `home/` layout runs `bash migrate.sh` once instead of `install.sh`. It removes the login entries of programs the repo no longer ships, then installs as usual.

## License

[MIT](LICENSE)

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
| `bin/` | `~/.bin` |
| `config/<app>/<file>` | `~/.config/<app>/<file>` |

To add a dotfile, put it in `home/` (or `config/<app>/`) and run `install.sh` again. Real files that are in the way are moved to `~/.var/backup`. Links to files the repo no longer ships are removed.

## License

[MIT](LICENSE)

#!/bin/bash
cd "$(dirname "$0")"

nocolor=$'\e[0m'
bold=$(tput bold)                         # make colors bold/bright
red="$bold$(tput setaf 1)"                # bright red text
green=$(tput setaf 2)                     # dim green text
fawn=$(tput setaf 3); beige="$fawn"       # dark yellow text
yellow="$bold$fawn"                       # bright yellow text
darkblue=$(tput setaf 4)                  # dim blue text
blue="$bold$darkblue"                     # bright blue text
purple=$(tput setaf 5); magenta="$purple" # magenta text
pink="$bold$purple"                       # bright magenta text
darkcyan=$(tput setaf 6)                  # dim cyan text
cyan="$bold$darkcyan"                     # bright cyan text
gray=$(tput setaf 7)                      # dim white text
darkgray="$bold"$(tput setaf 0)           # bold black = dark gray text
white="$bold$gray"                        # bright white text

# Create a backup folder for existing configs
if [ ! -d ~/.var/backup ]; then
        mkdir -pv ~/.var/backup/dotfiles
fi

if [ ! -d ~/.local/bin ]; then
        mkdir -pv ~/.local/bin
fi

# Backuping existing and ${pink}REAL${red} dotfiles and removing symlinked dotfiles
printf "${red}Backuping existing and ${pink}REAL${red} dotfiles (and removing symlinked dotfiles)\n\n"
shopt -u dotglob
for file in *; do
    dotfile="$HOME/.$(basename $file)"
    # If file exists and it's a symlink it will be REMOVED
    if [ -f $dotfile ] && [ -L $dotfile ]; then
        printf "";
    # Otherwise (if it's a real file) it will be moved to backups
    elif [ -f $dotfile ]; then
        mv -v $dotfile ~/.var/backup/dotfiles
    # Treating a special case below: a symlink pointing to inexistent file
    elif [ ! -d $dotfile ]; then
        rm -fv $dotfile
    fi
done;


# Backup all non-symlinked files in subfolders of ~/.config
for folder in `find ./config/* -maxdepth 1 -type d`
do
    dotfolder="$HOME/.config/$(basename $folder)"
    mkdir -pv $dotfolder
    for filename in $folder/*; do
        dotfile=$dotfolder/$(basename $filename)
        if [ -f $dotfile ] && [ ! -L $dotfile ]; then
            mkdir -pv ~/.var/backup/.config/$(basename $folder)
            cp -rfva --backup=numbered $dotfile ~/.var/backup/.config/$(basename $folder)/$(basename $filename) && rm -rfv $dotfile
        fi
    done
done

# Remove what earlier versions of this script installed and the repo no longer ships
autostart="$HOME/.config/autostart"
for dotfile in $HOME/.{devilspie,drirc,xbindkeysrc,xinputrc,xsession} $HOME/.config/gtk-3.0/{gtk.css,bookmarks}; do
    # Only symlinks pointing into this repo are ours to remove
    [ -L "$dotfile" ] || continue
    target="$(readlink "$dotfile")"
    [[ "$target" == "$(pwd)"/* ]] || continue
    if [ -e "$target" ]; then
        # The target exists again. Keep the link if this checkout tracks the file,
        # or if that cannot be checked
        git rev-parse --is-inside-work-tree > /dev/null 2>&1 || continue
        git ls-files --error-unmatch "$target" > /dev/null 2>&1 && continue
        # Otherwise a program saved through the link and recreated the file
        # inside the repo: hand it back as a real file
        rm -fv "$dotfile" && mv -v "$target" "$dotfile"
    else
        rm -fv "$dotfile"
        # Devilspie was started at login only to apply the rules from that folder
        if [ "$dotfile" = "$HOME/.devilspie" ] && grep -qsF "Exec=/usr/bin/devilspie" "$autostart/devilspie.desktop"; then
            rm -fv "$autostart/devilspie.desktop"
        fi
    fi
done
for entry in headphones-fix gnome-wallpaper-changer; do
    # Autostart entries whose script is gone from ~/.bin
    if [ ! -e "$HOME/.bin/$entry" ] && grep -qsF "Exec=$HOME/.bin/$entry" "$autostart/$entry.desktop"; then
        rm -fv "$autostart/$entry.desktop"
    fi
done

printf "${white}[\u2713] Done!\n\n${nocolor}"

# Install Bash-related files via symlinks
printf "${purple}Bash-related configs\n\n"
for file in $(pwd)/{aliases,exports,dircolors,bash_completion,bashrc,bash_prompt,bash_tweaks,hushlogin,profile,hidden}; do
        ln -sfv "$file" "$HOME/.$(basename $file)"
done;
printf "${white}[\u2713] Done!\n\n${nocolor}"

# Install screen and input-related stuff
printf "${fawn}Screen and input-related stuff\n\n"
for file in $(pwd)/{inputrc,screenrc}; do
        ln -sfv "$file" "$HOME/.$(basename $file)"
done;
printf "${white}[\u2713] Done!\n\n${nocolor}"

# Install Git-related files via symlinks
printf "${blue}Git-related configs\n\n"
for file in $(pwd)/{gitignore,gitattributes,gitconfig}; do
        ln -sfv "$file" "$HOME/.$(basename $file)"
done;
printf "${white}[\u2713] Done!\n\n${nocolor}"

# Install development and editor-related files via symlinks
printf "${yellow}Development and editor-related configs\n\n"
for file in $(pwd)/{editorconfig,npmrc,yarnrc}; do
        ln -sfv "$file" "$HOME/.$(basename $file)"
done;
printf "${white}[\u2713] Done!\n\n${nocolor}"

# Install wget and cURL-related files via symlinks
printf "${darkblue}wget and cURL-related configs\n\n"
for file in $(pwd)/{curlrc,wgetrc}; do
        ln -sfv "$file" "$HOME/.$(basename $file)"
done;
printf "${white}[\u2713] Done!\n\n${nocolor}"

# Install .bin folder, containing some useful executables
printf "${cyan}~/.bin folder for executables\n"
[[ ! -L "$HOME/.bin" ]] && ln -sfv $(pwd)/bin "$HOME/.bin"
printf "${white}[\u2713] Done!\n\n${nocolor}"

# Install .config folder for app configs
printf "${darkcyan}~/.config folder for app configs\n"
for folder in `find $(pwd)/config/* -maxdepth 1 -type d`
do
        dotfolder="$HOME/.config/$(basename $folder)"
    mkdir -pv $dotfolder
    for filename in $folder/*; do
        ln -sfv $filename $dotfolder/
    done
done
printf "${white}[\u2713] Done!\n\n${nocolor}"

# Unset variables set by this script
unset -v file folder dotfile dotfolder autostart entry target

# Reloading the bash with new settings
source ~/.profile && echo "${yellow}Reloading the ${pink}Bash${yellow} with new settings!${nocolor}"
# ... unless we are running as a script/command inside an Ansible Playbook
[ "$(ls -A $HOME/.ansible/tmp)" ] || exec bash

# $HOME/.bashrc: executed by bash(1) for non-login shells.

# If not running interactively, don't do anything
case $- in
    *i*) ;;
        *) return;;
esac

# enable programmable completion features (you don't need to enable
# this, if it's already enabled in /etc/bash.bashrc and /etc/profile
# sources /etc/bash.bashrc).
if ! shopt -oq posix; then
    if [ -f /usr/share/bash-completion/bash_completion ]; then
        . /usr/share/bash-completion/bash_completion
    elif [ -f /etc/bash_completion ]; then
        . /etc/bash_completion
    fi
fi

# Exports environment variables
[[ -f $HOME/.exports ]] && . $HOME/.exports

# Set some bash options and apply some tweaks
[[ -f $HOME/.bash_tweaks ]] && . $HOME/.bash_tweaks

# More command completion
[[ -f $HOME/.bash_completion ]] && . $HOME/.bash_completion

# Alias definitions
[[ -f $HOME/.aliases ]] && . $HOME/.aliases

# Coloring the bash here
[[ -f $HOME/.bash_prompt ]] && . $HOME/.bash_prompt

# Set host-specific config
[[ -f $HOME/.bashrc.$HOSTNAME ]] && . $HOME/.bashrc.$HOSTNAME

# WakaTime for terminal
[[ -f $HOME/.bash-wakatime/bash-wakatime.sh ]] && . $HOME/.bash-wakatime/bash-wakatime.sh

# Starts SSH agent and all available loads identities
# as a workaround for Bash running on WSL (Windows Subsystem for Linux)
if [ -d "$HOME/.ssh" ] && command -v ssh-agent > /dev/null 2>&1; then
  # Fix file permissions for SSH keys
  chmod 600 $HOME/.ssh/id_* > /dev/null 2>&1
  chmod 700 $HOME/.ssh/ > /dev/null 2>&1

  # ssh-add -l exits with 2 when no agent can be reached. An agent this shell
  # inherited (forwarded over SSH, or a desktop keyring) is left untouched.
  ssh-add -l > /dev/null 2>&1
  if [ $? -eq 2 ]; then
    # One agent per host, shared by all shells (the home may be shared too)
    ssh_agent_env="$HOME/.ssh/agent-$HOSTNAME.env"

    # Reuse the agent started by an earlier shell, or start a new one
    ssh_agent_start() {
      [ -r "$ssh_agent_env" ] && . "$ssh_agent_env" > /dev/null 2>&1
      ssh-add -l > /dev/null 2>&1
      if [ $? -eq 2 ]; then
        # 9>&- keeps the lock below from being held by the agent itself
        (umask 077; ssh-agent 9>&- > "$ssh_agent_env") 2> /dev/null \
          && . "$ssh_agent_env" > /dev/null 2>&1
      fi
    }

    # Serialize shells that start at the same time, so only one starts an agent
    if command -v flock > /dev/null 2>&1; then
      { flock 9; ssh_agent_start; } 9> "$ssh_agent_env.lock" 2> /dev/null
    else
      ssh_agent_start
    fi

    # Load the default identities into our own agent, if it has none yet
    ssh-add -l > /dev/null 2>&1
    [ $? -eq 1 ] && ssh-add > /dev/null 2>&1

    unset -f ssh_agent_start
    unset ssh_agent_env
  fi
fi

# TODO

- [ ] Wrap the prompt setup in a function with `local` colour variables, so `red`, `blue`, `bold`, `reset` and the rest stop staying set in every interactive shell #deferred (home/bash_prompt:12)
- [ ] Move the ssh-agent block out of `bashrc` into a file of its own that `bashrc` sources #deferred (home/bashrc:43)
- [ ] Move the WSL-only `DOCKER_HOST` and `DISPLAY` exports out of the shared `exports` into the per-machine `~/.bashrc.$HOSTNAME` #deferred (home/exports:28)

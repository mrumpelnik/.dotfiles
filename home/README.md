# Common home configuration

Run `./home/install.sh` from the repository root to install the shared aliases,
Readline settings, Git configuration, and global Git ignore rules. Missing
command-line dependencies come from Homebrew, Fedora, or Arch.

## Machine-local Git identity

The shared Git configuration includes `~/.gitconfig.local`. If the local
file is missing, the installer takes your name and email from the existing
global Git configuration or prompts for missing values in a terminal. For an
unattended install, provide missing values with `DOTFILES_GIT_NAME` and
`DOTFILES_GIT_EMAIL`. The installer writes the identity with owner-only
permissions, leaves an existing local file untouched, and stops before
replacing configuration links if it cannot collect both values. Prior global
Git configuration is backed up in `old/`; migrate any other settings you want
to keep into the local file.

The local file lives outside this repository and must not be committed. Edit
your identity later with:

```bash
git config --file ~/.gitconfig.local user.name "Your Name"
git config --file ~/.gitconfig.local user.email "you@example.com"
```

You can also add other machine-specific Git settings there. The include comes
last in the shared configuration so local settings can override shared defaults.
Repository-local Git settings still take precedence over global settings.

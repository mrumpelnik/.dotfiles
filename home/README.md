# Common home configuration

Run `./home/install.sh` from the repository root to install the shared aliases,
Readline settings, Git configuration, and global Git ignore rules. Homebrew is
required for the configured command-line dependencies.

## Machine-local Git identity

The shared Git configuration includes `~/.gitconfig.local`. On first install,
the installer prompts for your Git name and email and writes them to that file
with owner-only permissions. An existing local file is left untouched, and
later installs do not prompt again. Installation without the file requires
both answers; missing or blank input stops installation before replacing home
configuration links.

The local file lives outside this repository and must not be committed. Edit
your identity later with:

```bash
git config --file ~/.gitconfig.local user.name "Your Name"
git config --file ~/.gitconfig.local user.email "you@example.com"
```

You can also add other machine-specific Git settings there. The include comes
last in the shared configuration so local settings can override shared defaults.
Repository-local Git settings still take precedence over global settings.

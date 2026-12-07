# Dotfiles

One installer supports macOS (Homebrew), Fedora (`dnf`), and Arch Linux
(`pacman`). Linux detection uses `/etc/os-release` and matches `ID=fedora` or
`ID=arch` exactly. Other systems are rejected before installation. Start as
an ordinary user; Linux package commands use `sudo` when needed. On macOS,
install Homebrew separately if the selected dependencies are missing.

## Install

```sh
./install.sh
./install.sh --dry-run
./install.sh --config /path/to/components.conf --dry-run
./install.sh --config /path/to/components.conf --yes
```

The interactive Bash checklist needs no picker utility. Enter the numbers
for the components you want, or press Enter to accept the marked defaults.
The installer shows configuration components and dependencies separately
before asking to apply. After a successful interactive install, you can save
that selection in the ignored `.install.local.conf`. It becomes the next
checklist's default. The initial defaults include all components except Lig
and Workmux. Selecting Zsh or tmux does not install either optional tool.

A selection file contains one component per line; blank lines and whole-line
`#` comments are allowed. Unknown and duplicate entries are errors. It is not
shell code and cannot contain settings or credentials. Valid component names:
`nvim`, `zsh`, `zprofile`, `p10k`, `home`, `vim`, `tmux`, `workmux`, `lig`,
`ghostty`, `pi`.

`--config` uses the given selection without a checklist. Applying with `--yes`
requires an explicit config or a saved `.install.local.conf` and does not prompt (Linux
sudo authorization must already be available). `--dry-run` prints the plan
without installing dependencies, creating links, or saving the selection. It
works without a terminal and uses the supplied file, saved file, or initial
defaults in that order. An actual install without a terminal needs `--yes`.
Existing working tools are reused. Existing files that would be replaced by a
link are backed up in `old/`; links already pointing to this checkout are
left alone.

Component scripts are also usable directly, for example `./tmux/install.sh`
or `./zsh/install.sh zsh p10k`. Without arguments, the Zsh component script
installs all three Zsh resources.

The home component preserves an existing `~/.gitconfig.local`. When that file
is absent, the installer uses your existing global Git name and email or
prompts in a terminal. For unattended setup, supply missing values with
`DOTFILES_GIT_NAME` and `DOTFILES_GIT_EMAIL`. Missing identity stops the
installation before package or link changes.

## Platform details

- **Dependencies:** Linux package dependencies use the distro package
  manager. A fully upgraded Arch installation with current package databases
  is assumed; the installer does not refresh the databases on their own.
  Minimum versions are tmux 3.8, Neovim 0.11.3, fzf 0.48, and Node.js 22.19
  for Pi. If a repo version is older or an older binary shadows the new one,
  provide a compatible tool on `PATH`. Fedora uses `nodejs24` and
  `nodejs24-npm` when Node/npm needs installation; Arch uses `nodejs` and `npm`.
  On Fedora, a parallel Node stream can still own the unversioned `node` and
  `npm` commands. Select the matching `nodejs24-bin` and `nodejs24-npm-bin`
  packages yourself or provide a newer Node environment on `PATH`; the
  installer does not force a switch.
- **Lig and Workmux:** macOS uses their Homebrew taps when missing. On Linux
  the installer downloads pinned GitHub release archives for
  [Lig v1.4.5](https://github.com/kevengoncalves/lig/releases/tag/v1.4.5) and
  [Workmux v0.1.285](https://github.com/raine/workmux/releases/tag/v0.1.285).
  It verifies the upstream-published SHA-256 values before extracting only the
  binary to `~/.local/bin`. The installer supplies binaries for x86-64 and ARM64;
  other architectures can use an existing build on `PATH`. No AUR helper is
  used. Existing executables are not replaced or upgraded by rerunning install.
- **Ghostty:** config only. On Linux it links to
  `${XDG_CONFIG_HOME:-$HOME/.config}/ghostty/config.ghostty`; on macOS it uses
  `~/Library/Application Support/com.mitchellh.ghostty/`. Rerun the macOS
  component to add the linked shared config when upgrading from an older
  checkout. It reports when the app or the **CommitMono Nerd Font** cannot be
  found; install both separately as needed. It does not enable the Fedora
  `scottames/ghostty` COPR or install the app. The config's startup command
  expects Zsh and attaches to tmux if available; some Linux desktop shortcuts
  may override the config's Super bindings.
- **Linux desktop:** the installer selects `wl-clipboard` in a Wayland session
  or `xclip` otherwise. If you install over SSH for a Wayland desktop, run
  later from that desktop session or install `wl-clipboard` yourself. tmux
  falls back to its own copy buffer without a desktop clipboard. tmux uses a
  desktop appearance portal (then GNOME settings) before falling back to the
  light theme; terminal theme notifications still work. Vim's Lumen plugin
  needs a running `xdg-desktop-portal` and a backend providing its Settings
  interface. Install or enable the backend that matches your desktop if
  appearance detection is unavailable.
- **Neovim:** optional `./nvim/install.sh --web` tooling includes a managed
  Node.js debug adapter for local/remote JavaScript and TypeScript attachment,
  including Docker, using the same debugging shortcuts as Swift. See the
  [debugging guide](nvim/README.md#unified-debugging).
  The Xcode and SF Symbols plugins are macOS-only; both remain
  lazy-managed GitHub plugins. Linux Swift LSP uses `sourcekit-lsp` only if it
  is on `PATH`. Swift, SwiftLint, and `xcode-build-server` are not installed
  on Linux. CodeDiff's prebuilt Linux library uses `libgomp.so.1`; a platform
  without a prebuilt library may need [a C11 compiler for a manual build](https://github.com/esmuellert/codediff.nvim#manual-installation).
- **Pi:** Pi uses `npm` without sudo. If the configured global npm prefix is
  unwritable or its `bin` is not on `PATH`, a fresh install uses `~/.local`
  without changing npm's configuration. Ensure `~/.local/bin` is on `PATH`
  if you use a shell not managed here. See [Pi platform notes](pi/README.md#linux-desktop-and-headless-sessions)
  for its optional keyring and sleep inhibitor requirements.

## Update

`./update.sh` updates the installed Pi, Neovim, Vim, fzf-tab, and
Powerlevel10k resources from this checkout. It checks the live links, not the
last checklist selection, and skips absent resources. Start Neovim once to
bootstrap its plugins before updating them. `--clean` is
**destructive**: it resets or reinstalls managed plugin checkouts before
updating. Neovim updates also repair existing managed TypeScript tooling and the
optional JavaScript debug adapter; they do not opt a machine into web tooling.
The workflow does not update system packages or the Linux Lig/Workmux binaries.
Pi and plugin update commands can write to tracked settings and lockfiles;
review their changes before committing.

## Checks

```sh
bash tests/installer.sh
python3 tests/checklist.py
nvim --headless -u NONE -i NONE -l tests/nvim-platform.lua
nvim --headless -u NONE -i NONE -l tests/nvim-typescript.lua
nvim --headless -u NONE -i NONE -l tests/nvim-debug.lua
```

The installer tests use an isolated home and mock system and package commands.
The Neovim tests read config files without bootstrapping or updating plugins.
Optional real TypeScript LSP coverage (npm/network required):
`python3 tests/typescript-lsp.py`. Optional real Node/TypeScript debugger coverage:
`python3 tests/dap-node.py` (requires the installed adapter and `tsc`; Docker is
optional). See [Neovim web support](nvim/README.md#optional-web-language-support)
and [debugger checks](nvim/README.md#debugger-integration-checks).

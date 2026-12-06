# Pi

This directory is the source for the global [Pi](https://pi.mariozechner.at/)
configuration installed under `~/.pi`. If `PI_CODING_AGENT_DIR` is set, the
installer follows that directory instead.

Run `./install.sh` to install the tracked resources and install/update Pi. Pi
requires Node.js 22.19 or newer and npm. The installer uses the platform
package manager if no suitable Node/npm is on `PATH`, and installs Pi without
sudo (using `~/.local` if the global npm prefix is not usable). Run
`./update.sh` to update Pi and its configured packages with `pi update --all`
when the managed settings link is installed.

## Plugins and packages

Pi loads these configured third-party packages:

- [pi-interactive-subagents](https://github.com/mrumpelnik/pi-interactive-subagents)
- [pi-mcp-adapter](https://www.npmjs.com/package/pi-mcp-adapter)
- [pi-web-access](https://www.npmjs.com/package/pi-web-access)
- [pi-caffeinate](https://www.npmjs.com/package/@narumitw/pi-caffeinate)
- [pi-usage](https://www.npmjs.com/package/@narumitw/pi-usage)
- [pi-context-view](https://www.npmjs.com/package/pi-context-view)

## Managed resources

- `settings.json`: Pi defaults and the global package manifest
- `APPEND_SYSTEM.md`: additional system prompt
- `extensions/`: local footer extension
- `themes/`: Zenwritten light and dark themes
- `pi-caffeinate.json`: caffeinate preferences

The caffeinate file is symlinked intentionally. Pi may replace it with an
atomic write; if that happens, rerun `./install.sh` to restore the symlink.
`settings.json` is symlinked intentionally: Pi settings and package commands
update the tracked file, including model preferences and the changelog marker.
Review those changes before committing. When restoring a detached link, copy
any live settings you want to preserve into this file before running the
installer; otherwise the installer restores the tracked version.

Pi's package manager installs third-party packages into the live
`~/.pi/agent/npm` directory. That generated npm tree, its lockfile,
sessions, logs, caches, model catalogs, and credentials are intentionally not
tracked here.

Neither the Pi CLI nor its configured third-party Pi packages are
version-pinned. `pi update --all` updates both the CLI and packages; update one
package directly with, for example:

```bash
pi install npm:pi-web-access@NEW_VERSION
```

## Subagents package

The Pi subagents extension is loaded from the unpinned Git package
[`pi-interactive-subagents`](https://github.com/mrumpelnik/pi-interactive-subagents)
through `settings.json`. It provides asynchronous subagents in dedicated tmux
panes, along with the `subagent`, `subagent_message`, `subagents_list`, and
`subagent_interrupt` tools.

The package requires tmux. The Pi installer ensures tmux is installed when the
component is installed directly and symlinks the tracked subagent status config
to `~/.pi/agent/pi-subagents/config.json` (or the directory selected by
`PI_CODING_AGENT_DIR`), outside the package checkout. See the package README for
its status widget, agent configuration, and `PI_SUBAGENT_SHELL_READY_DELAY_MS`
setting.

## Guarded tools package

The OS sandbox and automatic host-tool routing live in the standalone
`pi-guarded-tools` package. It is not installed or loaded by this dotfiles
repository; integration will be documented here once it is part of the
managed configuration.

## Linux desktop and headless sessions

- `pi-mcp-adapter` needs an unlocked Secret Service/libsecret keyring for
  persistent OAuth. On remote systems, its [headless sign-in flow][mcp-auth]
  can use a local browser, but the remote Pi session still needs a usable
  credential store. The adapter fails closed if the store is unavailable;
  the installer does not change the store or weaken token handling. The
  optional `keyctl` command lets the adapter retry after a revoked keyring
  in a long-running tmux session.
- `pi-caffeinate` uses `systemd-inhibit` for Linux sleep inhibition. Display
  inhibition additionally needs a desktop ScreenSaver D-Bus service. A
  headless session may offer only partial or no inhibition; the extension
  reports that limitation and Pi itself can still run.

[mcp-auth]: https://github.com/nicobailon/pi-mcp-adapter/blob/main/docs/auth.md#remoteheadless-authentication

## Secrets and paths

The `pi-web-access` package is installed, but its `~/.pi/web-search.json`
configuration is intentionally machine-local and untracked. Keep API keys in
environment variables or the OS credential store; never add them to this
repository.

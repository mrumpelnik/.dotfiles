# Personal Neovim Configuration

This configuration is independent of `~/.vimrc`. It uses the same leader key
and selected shortcuts, while keeping Neovim plugins and settings separate.

The leader key is `,`.

## Plugins and packages

Neovim plugins are managed by lazy.nvim. The configured plugins are:

- [atlas.nvim](https://github.com/emrearmagan/atlas.nvim)
- [codediff.nvim](https://github.com/esmuellert/codediff.nvim)
- [conform.nvim](https://github.com/stevearc/conform.nvim)
- [gitsigns.nvim](https://github.com/lewis6991/gitsigns.nvim)
- [lazy.nvim](https://github.com/folke/lazy.nvim)
- [LuaSnip](https://github.com/L3MON4D3/LuaSnip)
- [lualine.nvim](https://github.com/nvim-lualine/lualine.nvim)
- [lush.nvim](https://github.com/rktjmp/lush.nvim)
- [mini.icons](https://github.com/nvim-mini/mini.icons)
- [nvim-cmp](https://github.com/hrsh7th/nvim-cmp)
- [cmp-buffer](https://github.com/hrsh7th/cmp-buffer)
- [cmp-nvim-lsp](https://github.com/hrsh7th/cmp-nvim-lsp)
- [cmp-path](https://github.com/hrsh7th/cmp-path)
- [cmp_luasnip](https://github.com/saadparwaiz1/cmp_luasnip)
- [nvim-dap](https://github.com/mfussenegger/nvim-dap)
- [nvim-dap-ui](https://github.com/rcarriga/nvim-dap-ui)
- [nvim-lspconfig](https://github.com/neovim/nvim-lspconfig)
- [nvim-nio](https://github.com/nvim-neotest/nvim-nio)
- [sfsymbols.nvim](https://github.com/mrumpelnik/sfsymbols.nvim)
- [snacks.nvim](https://github.com/folke/snacks.nvim)
- [xcode-mcp.nvim](https://github.com/mrumpelnik/xcode-mcp.nvim)
- [zenbones.nvim](https://github.com/zenbones-theme/zenbones.nvim)

## Open this help

- `,h` or `:NvimConfigHelp` — open this file in a floating help window
- `q` or `<Esc>` — close the floating help window

## Personal editor shortcuts

### Insert mode

- `jj` / `jk` — leave Insert mode
- The mapping timeout is `100ms` in Insert mode for a fast escape

### Search and substitution

- `,sa` — prepare substitute-all for the word under the cursor
- `,sc` — prepare substitute-with-confirmation for the word under the cursor
- `,fe` — search for an exact string
- `,<Space>` — clear search highlighting

### Clipboard

- Visual `,y` — copy to the system clipboard
- Visual `,d` — cut to the system clipboard
- Normal `,p` / `,P` — paste after/before from the system clipboard
- Visual `,p` / `,P` — paste after/before from the system clipboard
- Normal `,ac` — open a Snacks input prompt for the current file and line, then
  copy the reference and comment to the system clipboard with `<Enter>`
- Visual `,ac` — open a Snacks input prompt for the selected file range, then copy the
  reference and comment to the system clipboard with `<Enter>`
- Press `<Esc>` in the comment box to cancel without changing the clipboard

### Buffers and windows

- `,bn` / `,bp` — next/previous buffer
- `,be` — switch to the last edited buffer
- `,bd` — delete the current buffer
- `,bo` — keep only the current buffer
- `,lb` — list buffers
- `,sb` / `,bs` — start choosing a buffer by number
- Arrow keys — resize the current split

### Quickfix

- `cn` / `cp` — next/previous quickfix item
- `co` / `,co` — open quickfix
- `cc` / `,cc` — close quickfix
- Press `<Enter>` on a quickfix item to jump to its file and line

### Other editor helpers

- Normal/Visual `<Tab>` — jump to the matching bracket
- `,mf` — format the current buffer with the configured Conform formatter
- `,<Tab>` — switch between C/C++ header and implementation files

Files changed externally are reloaded automatically when the buffer has no
local edits. If the buffer also has unsaved changes, Neovim keeps the normal
external-change warning so you can decide how to reconcile them.

## File explorer and search

- `,e` — open or focus the Snacks Explorer
- `,o` — reveal the current file in the Snacks Explorer
- `,ff` — find files
- `,fg` — search project text
- `,fw` — search project text with the word under the cursor prefilled
- `,fb` — find buffers
- `,fr` — recent files
- `,fh` — search help tags
- `,fd` / `,fD` — workspace/current-buffer diagnostics
- `,fs` / `,fS` — current-file/workspace LSP symbols
- `,fi` — find SF Symbols with compact aligned glyphs and a wider preview,
  with a bold heading, foreground-tinted image, availability, and rendering modes

The SF Symbols picker uses [sfsymbols.nvim](https://github.com/mrumpelnik/sfsymbols.nvim),
managed by lazy.nvim, and requires SF Symbols installed in `/Applications` on macOS. Use `:SFSymbols` or
`:SFSymbols check` to open it with an initial fuzzy query. `<Enter>` copies the
selected symbol name to the clipboard; `<C-i>` inserts the name after the cursor
in the original buffer. Tab and Shift-Tab do not multi-select results; `<C-a>`
is not remapped and retains the input window's native behavior. Terminals that
report Tab as Ctrl-I may trigger insertion with Tab. The selected symbol is
rendered on demand by a small AppKit helper into a temporary PNG in a per-picker
cache directory. The PNG is removed when the selection changes, filtering leaves
no results, the picker closes, or Neovim exits; the helper binary persists in Neovim's cache. The
helper builds on first preview with `swiftc`; its image uses the preview's
text foreground, with a neutral gray fallback. Snacks image support and a
Kitty Graphics Protocol-capable terminal are required. Symbols unavailable on
the running macOS version show their platform availability with an unavailable
message.

Inside the Snacks Explorer, `<Enter>` opens the selected file or directory,
`q` closes it, `P` toggles the preview, `H` toggles hidden files, and `I`
toggles ignored files. File operations include `a` to add, `d` to move to
Trash, `r` to rename, `c` to copy, and `m` to move. Git status and diagnostic
indicators are enabled.

The Explorer preview supports images through the Kitty Graphics Protocol. The
tmux configuration enables passthrough for Ghostty, and the installer provides
ImageMagick for previews of non-PNG formats. Use `:checkhealth snacks` if an
image does not render.

Inside a Snacks picker, type to filter, `<Enter>` opens the selected item,
`<Esc>` closes the picker, and `<C-q>` sends the results to quickfix.

For Swift symbols, put the cursor on the symbol and use `gd` for its
definition, `gr` for references, and `,rn` for a SourceKit-aware rename. Review
the edits and use `:wa` to save all changed files.

For a plain text replacement after sending search results to quickfix, use:

```vim
:cfdo %s/\<OldName\>/NewName/g | update
```

This replaces the exact word once per file represented in quickfix. Prefer
`,rn` for Swift classes, methods, and properties because it understands symbol
references.

## Optional web language support

On a machine that needs web development tools, run the component installer:

```sh
./nvim/install.sh --web
```

This works on macOS and supported Linux distributions. It installs the normal
Neovim dependencies plus Node.js (>= 22.19 with npm) and missing web servers:

- TypeScript: `typescript-language-server@5.3.0` and a managed TypeScript 5.x SDK
- ESLint and JSON: `vscode-langservers-extracted`
- GraphQL: `graphql-language-service-cli`
- Dockerfile: `dockerfile-language-server-nodejs`
- Docker Compose: `@microsoft/compose-language-service`
- Node.js debugging: Microsoft's standalone `vscode-js-debug` adapter (see below)

New npm tools are installed under `~/.local`, without sudo or changing npm's
configured prefix. Keep `~/.local/bin` on PATH when starting Neovim. Existing
non-TypeScript servers on PATH are reused. TypeScript is explicitly managed:
`--web` checks the installed SDK version and server version, repairing missing
or incompatible installations even if another `tsserver` exists on PATH.
Repeated installs reuse compatible versions. The language server is pinned to
5.3.0, which supports TypeScript 5 and the workspace-first fallback mechanism.
The Neovim update workflow also checks an existing managed web installation;
it never uses an unbounded npm update for TypeScript. Ordinary installs do not
add optional web tooling or remove it once installed.

The shared config enables only servers available on PATH, and starts them only
for relevant file types. No per-machine plugin selection is needed. TypeScript
and ESLint report errors while editing. Dockerfile and Compose servers provide
completion and diagnostics. JSON support includes `package.json` schema validation
and completion (including dependency and script fields); downloading the package
schema requires network access. No Docker engine or package manager is installed
by these language-server packages.

See [LSP and completion shortcuts](#lsp-and-completion-shortcuts) for shared
keybindings. Use `:checkhealth vim.lsp` to inspect server setup.

Compose files must have the `yaml.docker-compose` filetype, detected automatically
for standard names such as `compose.yml` and `docker-compose.yaml`. For custom
names, use `:setfiletype yaml.docker-compose` if no filetype is set, or
`:set filetype=yaml.docker-compose` to override an existing YAML filetype.
Dockerfile support uses the `dockerfile` filetype. JSON support applies to
`json` and `jsonc` buffers.

### Project requirements

Language servers need access to the project's dependencies and configuration.

- TypeScript uses the project's `tsconfig.json` and local TypeScript SDK when
  available, including TypeScript 6 or newer. Without a workspace SDK it uses
  the managed host TypeScript 5.x SDK. The host fallback does not require
  installing the project's dependencies on the host.
- ESLint needs the project's local ESLint package, plugins, and configuration.
  It does not automatically fix files on save.
- GraphQL needs the project's `graphql` dependency and a GraphQL config. It
  supports `.graphql` files and embedded operations in JS/TS, including JSX/TSX.

For example, put `.graphqlrc.yml` at the project root (adjust paths):

```yaml
schema: ./schema.graphql
documents:
  - 'src/**/*.{graphql,ts,tsx,js,jsx}'
```

The schema may be a local SDL file or an endpoint supported by GraphQL Config.
Editor diagnostics do not replace project-wide type checks and tests.

### Inspect the active TypeScript version

Run `:TSVersion` in a JS/TS buffer to see the actual compiler version and source
reported by that buffer's `ts_ls` client, plus its workspace root. The SDK path
is captured from the server's startup log when available; otherwise it is shown
as not reported. The command handles inactive clients and pending initialization.
Each client retains its own version, so separate projects can use different SDKs.
Restart the client (or Neovim) after changing an installed SDK.

The supported `initializationOptions.tsserver.fallbackPath` is set dynamically
from the managed installation under the current user's home. It is deliberately
not `tsserver.path`, which would override workspace TypeScript. Upstream checks
workspace SDKs before this fallback and labels the fallback `user-setting` in
`$/typescriptVersion` (not `bundled`). Version and source come from that
notification, not `tsc --version`. See the verified
[5.3.0 resolver](https://github.com/typescript-language-server/typescript-language-server/blob/v5.3.0/src/lsp-server.ts)
and [current upstream implementation](https://github.com/typescript-language-server/typescript-language-server/blob/master/src/lsp-server.ts).

For Docker-based projects with no host `node_modules`, the host TypeScript 5
fallback can avoid compiler-version-related resolution changes. It cannot see
external dependencies installed only inside Docker. Missing external package
diagnostics may remain and are not suppressed; Docker LSP execution and LSP path
mapping are not part of this setup (debugger path mapping is supported below). TypeScript 6's module-resolution changes
have not been confirmed as the cause of any particular project's diagnostics.

Focused checks (from the repository root):

```sh
bash tests/installer.sh
nvim --headless -u NONE -i NONE -l tests/nvim-typescript.lua
nvim --headless -u NONE -i NONE -l tests/nvim-platform.lua
python3 tests/typescript-lsp.py
```

The last check uses npm/network access to install disposable test SDKs and the
pinned server; it verifies real workspace TypeScript 5/6 selection and the
no-`node_modules` fallback via the LSP notification.

## Swift language support

SourceKit-LSP is used for Swift language support and completion. macOS uses
`xcrun` with the configured Xcode toolchain. On Linux, install Swift separately
if needed; the config enables Swift LSP only when `sourcekit-lsp` is on `PATH`.

Swift-specific shortcut: `,ad` opens the symbol under the cursor in Apple
Developer Documentation.

## LSP and completion shortcuts

These shortcuts apply to buffers with an attached language server. Available
features depend on the server.

### Normal mode

- `K` — show LSP hover information
- `gd` — find definitions with the Snacks picker
- `gr` — find references with the Snacks picker
- `,d` — show diagnostics for the current line
- `,ca` — code actions
- `,rn` — rename symbol
- `,fd` — show workspace diagnostics
- `,fD` — show current-buffer diagnostics

### Insert mode completion

- `<C-k>` / `<C-j>` — previous/next completion item
- `<C-Space>` — trigger completion
- `<C-e>` — close completion
- `<Enter>` — confirm the selected completion
- `<Tab>` / `<S-Tab>` — next/previous completion item or snippet jump

## Formatting and linting

Conform formats supported buffers automatically when they are saved. It uses
`swift format` for Swift when available, `clang-format` for C-family files,
and `jq` for JSON. `nvim/install.sh` supplies missing tools for those general
editor workflows, search, Git integration, clipboard, and CodeDiff. On
macOS, it also installs missing `xcode-build-server` and `swiftlint`; Apple's
Swift formatter comes from Xcode. On Linux neither a Swift toolchain nor
SwiftLint is installed automatically.

- `,mf` — format the current buffer manually
- `,ml` / `:ProjectLintFile` — lint the current Swift file
- `:ProjectFormat` — format the project's discovered Swift source directories
- `:ProjectLint` — lint the project's discovered Swift source directories

The project commands use Apple's `swift format` and SwiftLint according to the
current project's configuration files.

## Git

Lazygit handles Git operations in a tmux popup. Gitsigns shows inline changes
and hunk actions, CodeDiff provides side-by-side and inline reviews with
line- and character-level highlighting, and Atlas provides the GitHub PR
workflow.

### Inline changes and hunks

- `]c` / `[c` — next/previous changed hunk
- `,hp` — preview the current hunk in a popup
- `,hi` — preview the current hunk inline
- `,hs` / `,hr` — stage/reset the current hunk
- Visual `,hs` / `,hr` — stage/reset the selected hunk
- `,hS` / `,hR` — stage/reset the whole buffer

### Multi-file review and history

Use `<leader>gd` to choose a diff target from a Snacks picker. It includes the
working tree, staged changes, local and remote branches, and recent commits.
CodeDiff uses its default keymaps. Run `g?` inside a CodeDiff view to see them.
The main review keys are `]c` / `[c` for hunks, `]f` / `[f` for files, `t` to
toggle side-by-side/inline layout, `gc` to toggle compact mode, and `q` to
close. Use `:CodeDiff main...HEAD` for a PR-style local review and
`:CodeDiff history` for commit history.

Atlas uses its default keymaps. Run `g?` inside Atlas to see them. Its main PR
keys are `gd` to open the diff, `gc` to check out the PR, `A` for PR actions,
and `a` / `i` to add or reply to comments.

## Unified debugging

`nvim-dap`, `nvim-nio`, and `nvim-dap-ui` are shared across languages, including
on Linux without Xcode. Shared initialization reuses Xcode's guarded UI
integration instead of configuring a second UI; lifecycle listeners handle only
their respective adapters. Xcode keeps its LLDB adapter and launch/target management. JavaScript,
TypeScript, JSX and TSX use `pwa-node` with Microsoft's standalone js-debug
adapter. No Mason, local application execution, or host `node_modules` is needed
for remote attachment. Nothing is downloaded when Neovim starts.

### Adapter installation and health

`--web` installs the official Microsoft `vscode-js-debug` standalone DAP release
[v1.140.1](https://github.com/microsoft/vscode-js-debug/releases/tag/v1.140.1)
(`js-debug-dap-v1.140.1.tar.gz`) under
`~/.local/share/vscode-js-debug`. It verifies the pinned SHA-256 from the
upstream GitHub release asset digest before extracting and replacing the
managed installation. The entrypoint is
`js-debug/src/dapDebugServer.js`, run with the existing host Node.js as
`node <entrypoint> <port> 127.0.0.1`. This is the standalone server asset,
not a VS Code extension archive. Ordinary installs skip it; rerunning `--web`
repairs missing/incomplete installations and reuses compatible ones. The normal
update workflow maintains an existing managed adapter without opting other
machines into web tools.

For a missing adapter, rerun `./nvim/install.sh --web`. Check `:!node --version`
and `:echo filereadable(expand('~/.local/share/vscode-js-debug/js-debug/src/dapDebugServer.js'))`
(the latter should print `1`). Use `:DapShowLog` for adapter diagnostics.
Debugging reports unavailable tooling rather than downloading at startup.

### Shared debugging shortcuts

- `,db` - toggle a breakpoint
- `,ds` / `,dd` - start: Xcode launch/attach, or select a Node.js configuration
- `,dc` - continue the active session
- `,dn` / `,di` / `,do` - step over / into / out
- `,dp` - pause
- `,dx` - stop the Xcode target, or disconnect attached Node.js without terminating it
- `,dv` - evaluate the expression under the cursor
- `,dV` - show scopes and variables
- `,de` - enter an expression for the active debugger
- `,du` - toggle the shared debugger UI
- `,dr` - open the debugger REPL/console

Generic actions follow the active session, not the focused buffer's filetype.
Expressions in Node.js sessions are JavaScript, not LLDB commands. In the DAP UI,
expand scopes and nested objects with `<Enter>` or double-click; use stacks to
navigate frames, watches for persistent expressions, and the REPL for commands.
This includes nested GraphQL input objects, function arguments and Prisma data;
no GraphQL- or Prisma-specific debugger extension is required. Existing
Zenwritten light/dark highlighting is retained.

### Attach to Node.js in Docker Compose

Install optional host tooling first:

```sh
./nvim/install.sh --web
```

Enable the inspector yourself in a development Compose override. This is only
an example; service names, package managers, paths and startup commands vary:

```yaml
# compose.debug.yml
services:
  backend:
    command: pnpm exec nest start --debug 0.0.0.0:9229 --watch
    ports:
      - "127.0.0.1:9229:9229"
```

Preserve required startup scripts, migrations and environment initialization
when adapting the command. The inspector must be enabled on the application
process, not just a package-manager wrapper. The dotfiles do not edit Docker
files, start applications, install Docker or change daemon settings.

```sh
docker compose -f compose.yml -f compose.debug.yml up
curl http://127.0.0.1:9229/json/list
docker compose exec backend pwd
```

The inspector must listen on a reachable container interface (usually
`0.0.0.0`), but publish its host port only on localhost. Node Inspector gives
privileged access to the process: enable it only in trusted development
environments, never expose it publicly.

Open a local TypeScript source file, set a breakpoint with `,db`, then use `,ds`
and select remote attachment. The Snacks-backed prompts ask for inspector
address (default `127.0.0.1`), port (`9229`), local root and container root.
Use the container's actual project path from `pwd`; `/app` is not assumed.
The detected local root favors nearby package/TypeScript/workspace markers
before the Git root, so a monorepo application can have its own root. Override
it in the prompt when needed. Cancelling any prompt starts no session. The
last successful attachment settings are stored per project in
`stdpath("state")/debug/node-attach.json`, not in the application repository.

Send a GraphQL mutation with your normal API client. When the resolver stops,
inspect arguments with `,dv` / `,dV`, step through mapping/service functions
with `,di` / `,dn`, and disconnect with `,dx`. The application and container
remain running. Watch-mode restarts can reconnect automatically; if a restart
changes the inspector endpoint or reconnect fails, attach again.

### Project configurations and source maps

Compatible Node.js entries in `.vscode/launch.json` can be selected alongside
the built-in attachment option. The file is optional and VS Code is not needed.
Common substitutions such as `${workspaceFolder}` use the selected local root.
Both `node` and `pwa-node` configuration types use the shared adapter.
VS Code-specific commands, inputs, tasks and extension features are not fully
supported; prefer plain attach configurations. Review project configurations
before running them, especially launch configurations that execute programs.
Unlike remote attachment, stopping a project launch configuration can terminate
the process it launched.

The built-in attach configuration enables source maps and reconnect, skips
`<node_internals>/**`, and maps `localRoot` to `remoteRoot`. For example, map
`~/Developer/backend` to `/app` when the matching files are local
`src/user/user.service.ts`, container `/app/src/user/user.service.ts`, and
compiled `/app/dist/user/user.service.js`. This is an example, not a required
layout. Source maps must be generated by the project's compiler/bundler and
available to the debugger; local sources must match the running container.
No `dist/` layout or compilation strategy is assumed. Path mappings do not copy
compiled files or maps out of Docker. If build artifacts exist only inside the
container, make the generated JavaScript and `.map` files available at equivalent
host paths (for example through your development bind mount or by copying the
artifacts out), or use compiler-generated inline source maps with embedded
sources. Keep these artifacts synchronized with the running process. Merely
adding `sourceMapPathOverrides` does not supply a missing map. For special
layouts, use supported js-debug options in `launch.json`, such as `outFiles`
and `sourceMapPathOverrides`.

Troubleshooting:

- Unverified breakpoints: confirm execution has loaded that module, source maps
  exist and point at the matching TypeScript source, and maps are accessible.
- Wrong file/path: check `localRoot` and `remoteRoot` identify equivalent roots,
  including monorepo application versus workspace directories.
- Wrong line or missing stops: rebuild stale JavaScript/maps and ensure the
  container is running the same revision as the local source.
- Connection refused: check `/json/list`, published ports and the application's
  inspector listen address. Docker networking and Inspector ports are separate
  from the HTTP/GraphQL service port.
- Multiple Node processes: connect to the inspector port of the application,
  not a wrapper, worker or unrelated process; use distinct ports as necessary.
- Restarts: keep the inspector port stable; reconnect manually if automatic
  reconnection cannot follow the restarted process.

### Debugger integration checks

Offline headless configuration tests (no installed plugins required):

```sh
nvim --headless -u NONE -i NONE -l tests/nvim-debug.lua
```

The opt-in real-adapter test builds a disposable TypeScript fixture, attaches to
its Node Inspector, resolves a TypeScript breakpoint, steps, expands nested
variables, and verifies that disconnect leaves Node running:

```sh
python3 tests/dap-node.py
# If tsc is missing, explicitly allow a disposable pinned compiler install:
python3 tests/dap-node.py --install-typescript
# Optional: Docker must be running and node:22-alpine must already be available:
python3 tests/dap-node.py --docker
```

The adapter must already be installed. Use `--adapter /path/to/dapDebugServer.js`
or `JS_DEBUG_ADAPTER` for a disposable adapter location. The test does not
download tooling by default or pull Docker images. Docker mode also checks a
container root different from the host project root. Ordinary unit tests do
not require Docker or network access.

## Xcode MCP

The reusable [xcode-mcp.nvim](https://github.com/mrumpelnik/xcode-mcp.nvim)
plugin is installed and updated by lazy.nvim from GitHub on macOS only. The
local checkout at `~/Developer/xcode-mcp.nvim` is for development and is not loaded by
this configuration. See the upstream README for its complete requirements,
transport contract, API, and command reference.

The plugin uses the active Xcode developer directory by default. The dotfiles
configuration currently overrides this to
`/Applications/Xcode-beta.app/Contents/Developer`. The `developer_dir` setting
is optional; omit it in `lua/config/xcode.lua` to use the active Xcode
toolchain.

The configuration uses an already-loaded `require("mcp")` client when one is
available. Otherwise the plugin creates its built-in stdio transport and
launches `xcrun mcpbridge` on demand. The plugin does not enable, open, or stop
Xcode's headless MCP service; run those Xcode commands yourself first.
`:XcodeMCPConnect` and `:XcodeMCPDisconnect` explicitly control the bridge
process owned by Neovim.

The configured `developer_dir` is sent as `DEVELOPER_DIR` to the MCP bridge and
the build-server process, so both use the selected Xcode toolchain without
changing `xcode-select`. SourceKit-LSP uses the same configured toolchain.
Optional `MCP_XCODE_PID` and `MCP_XCODE_SESSION_ID` values are forwarded
automatically from Neovim's environment when present.

The dotfiles require and enable the `xcode-build-server` integration in
automatic mode. When it creates or refreshes `buildServer.json`, the plugin
reloads SourceKit-LSP clients associated with that project after a successful
changed configuration. Missing or unchanged build-server files do not cause an
LSP restart.

Start here:

1. Use `,xo` to open or select the workspace.
2. Use `,xs` and `,xd` to select the scheme and destination.
3. Use `,xb` or `,xr` to build or run.
4. Use `,xq`, `,xx`, or `,xC` for diagnostics, build errors, or console output.
5. Use `,xt`, `,xc`, or `,ds` to run tests or start the debugger.

The dotfiles set `startup = { mode = "nearest" }`: the plugin searches from the
current directory upward and opens the closest project or workspace
automatically. If the nearest directory contains multiple candidates, the
workspace picker appears.

DAP uses the shared setup described in [Unified debugging](#unified-debugging).
The selected Xcode toolchain provides `lldb-dap`. Use `:XcodeDapStart` or `,ds`
in a Swift/Xcode context for the normal launch-and-attach workflow. The reusable
plugin README covers the adapter's detailed behavior.

Xcode prompts use the global Snacks-backed `vim.ui.select` for workspace,
scheme, destination, and test selection. Other plugin prompts use the same
picker UI.

If you have another offline MCP client, edit `lua/config/xcode.lua` to pass it
as the `mcp` option. The client must provide the asynchronous interface:

```lua
client.call(tool, args, callback)
```

An already-loaded client can also be attached later with
`require("xcode").set_mcp(client)`.

For the complete command and API reference, see the
[xcode-mcp.nvim README](https://github.com/mrumpelnik/xcode-mcp.nvim#readme). The local
shortcuts below cover the normal workflow. The most useful direct commands
are `:XcodeMCPConnect`, `:XcodeMCPDisconnect`, `:XcodeHealth`, `:XcodeStatus`,
`:XcodeRefreshPreview`, and `:XcodeReconcileOperation`.

The dotfiles also define these normal-mode shortcuts:

- `,X` — open the Xcode action menu; available actions show right-aligned
  shortcuts, with uncertain-operation recovery appearing only when needed.
  With a workspace selected, Clean, LSP Repair, Build Settings Sync, and Build
  Server Status are menu-only actions without dedicated shortcuts. Cleaning
  requires confirmation; LSP Repair tries existing logs before offering a
  clean and rebuild.
- `,xo` — open or select a workspace
- `,xw` — toggle the open-workspaces pane
- `,xb` — build the project
- `,xB` — build the project for testing
- `,xr` — run the project
- `,xk` — stop the project
- `,xC` — show the Xcode console
- `,xt` — run all tests
- `,x.` — repeat the last test run
- `,xc` — run the test at the cursor
- `,xe` — toggle the test explorer
- `,xs` — select a scheme
- `,xd` — select a run destination
- `,xP` — render the SwiftUI preview in the Snacks Explorer
- `,xpl` — select a test plan
- `,xR` — refresh the test explorer
- `,xS` — run selected tests
- `,xT` — toggle test status
- `,xl` — toggle the build log
- `,xx` — show build errors
- `,xp` — render the SwiftUI preview in a Snacks image buffer
- `,xpr` — refresh the last rendered SwiftUI preview
- `,xv` — choose a SwiftUI preview color-scheme/orientation combination
- `,xq` — refresh diagnostics for the current file
- `,xh` — check Xcode MCP health
- `,xi` — toggle Xcode status
Debugging uses the same [shared shortcuts](#shared-debugging-shortcuts) as Node.js.
For Xcode, `,ds` / `,dd` still launch and attach, and `,dx` stops the target.

The statusline shows a small `Xcode?` indicator only when a timeout or
disconnect leaves an operation uncertain. Open `,xi` or `:XcodeStatus` to see
the operation name, ID, and reason. The `,X` action menu then exposes
`Reconcile uncertain Xcode operation`; it is not shown during normal work and
has no permanent reset mapping. Verify the operation in Xcode before clearing
the local guard, because reconciliation does not cancel or inspect Xcode.

The dotfiles configuration opens the returned preview image in a Snacks image
buffer by default. `,xP` instead reveals the rendered image in the Snacks
Explorer, selects it, and shows its image preview. The rendered path is also
stored in `require("xcode").status().last_preview.path`. The reusable plugin
still defaults to macOS `open` when no handler is configured and supports
per-call handlers for alternate display methods. When the current file
contains multiple `#Preview` macros or `PreviewProvider` declarations, either
preview shortcut opens a picker. Preview discovery is a small built-in Lua
source scanner and has no Tree-sitter or plugin dependency. When available, DAP
owns the active debug session, breakpoint signs, stop location, scopes, and
LLDB REPL.
Press `q` in the image buffer to close the preview split. Closing its last
window wipes the buffer and deletes the rendered image file; the Explorer
preview does not delete files. The stored `last_preview.path` may then refer to
a deleted file; refreshing renders a new image.
Once Snacks has read the image dimensions, the split width is adjusted to match
the displayed image width.

The dotfiles preview configuration maps Neovim's current `vim.o.background` to
Xcode's light or dark color-scheme variant when rendering. Orientation is left
unset, so Xcode keeps its default unless the reusable plugin is configured with
`preview.orientation`.

Managed Xcode panes are plugin-owned scratch buffers: they are non-file,
non-swap, disposable buffers that are reused by their toggle commands. They
support normal scrolling, searching, and copying, and `q` closes the current
managed pane. Workspace-dependent commands auto-open the configured or
discovered workspace when needed.

`:XcodeGetTestList` opens the managed test explorer pane. Tests are grouped by
target and source path, and each test has a checkbox and execution status. In
the pane, press `<Space>` to select a test, `<Enter>` to expand or collapse a
group, `<Tab>` to expand or collapse all groups, `a` or `u` to select or clear
all tests, `t` to run the checked tests, `r` to refresh, `o` to open the current
test's source location, `[`/`]` to jump between failures, and `q` to close the
pane. `:XcodeRunSomeTests` runs the checked tests when the pane is open.

When the explorer is closed, `:XcodeRunSomeTests` and
`:XcodeRunSelectedTests` open it. Select tests in the explorer with `<Space>`
and run them with `t` or `:XcodeRunSelectedTests`.

Failed tests open one quickfix entry per reported failure/assertion with the
failure location parsed from Xcode's error message when available, so `<Enter>`
jumps to the assertion.
Swift Testing expectations keep that single selectable entry while displaying
the expectation and Xcode's compared values on separate lines.
If the test action fails while building the test bundle, the plugin fetches
Xcode's build log and opens those build errors in quickfix instead.

The API is also available through `require("xcode")`. Shared debugging dispatches
to the plugin for Xcode-specific launch and stop; generic DAP operations use the
active adapter. Xcode-specific DAP commands remain available. MCP is used for
workspace and project operations.


## Appearance

- Zenwritten is the colorscheme
- Zenwritten follows Neovim's background setting for its dark and light variants

The regular Vim configuration is not sourced or modified by this setup.

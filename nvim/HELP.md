# Neovim quick reference

Leader: `,`. Keys are Normal mode unless marked otherwise.
`,h` / `:NvimConfigHelp` opens this reference. `/` searches; `n` / `N`
finds the next/previous match. `q` / `<Esc>` closes it.

## Files and search

- `,e` / `,o` - open Explorer / reveal current file
- `,ff` / `,fr` / `,fb` - find files / recent files / buffers
- `,fg` / `,fw` - search project text / word under cursor
- `,fs` / `,fS` - file / workspace symbols
- `,fh` - search Neovim and plugin help tags
- `,fi` - find SF Symbols; `<Enter>` copies name, `<C-i>` inserts it
- `,fe` - prepare whole-word search
- `,sa` / `,sc` - prepare buffer substitution of cursor word / with confirmation
- `,<Space>` - clear search highlighting

### Picker essentials

Keys work in Insert and Normal mode unless marked otherwise; source-specific
pickers may override them.

- Type to filter; `<Enter>` opens the selected item
- `<Esc>` - leave Insert mode; Normal `<Esc>` / `q` closes
- Normal `?` - show current window's keybindings (from input: `<Esc>` then `?`)
- `<Tab>` / `<S-Tab>` - toggle selection and move next / previous
- `<C-a>` - select all / clear selection
- `<C-s>` / `<C-v>` - open in horizontal / vertical split
- `<C-b>` / `<C-f>` - scroll preview up / down
- `<A-p>` - toggle preview
- `<A-h>` / `<A-i>` - toggle hidden / ignored files
- `<C-q>` - send selected items, or all results if none selected, to quickfix;
  use `cn` / `cp` to step through matches and `co` to open the list
- Normal `<C-w>L` / `<C-w>H` - move picker to a persistent right / left pane;
  opening results keeps the query and list position. From Insert mode, press
  `<Esc>` first; use `<C-w>w` to switch between the picker and code

`A` means Alt/Option (terminal must send it as Alt).
SF Symbols overrides selection keys: no Tab/Shift-Tab multi-selection or
Ctrl-A select-all; `<C-i>` inserts the name. Tab may insert in terminals that
report Ctrl-I.

### Explorer essentials

Keys apply in the file list (Normal mode).

- `?` - show current keybindings
- `<Enter>` / `l` - open file / expand directory; `h` closes directory
- `<BS>` - go to parent directory
- `a` / `d` / `r` - add / move to Trash / rename
- `c` / `m` - copy / move
- `P` / `H` / `I` - toggle preview / hidden files / ignored files
- `q` - close Explorer

Full plugin docs: `:help snacks-picker`, `:help snacks-explorer`, or search
with `,fh`. Use contextual `?` for the installed version's active bindings.

## Editing and clipboard

- Insert `jj` / `jk` - leave Insert mode
- Normal/Visual `<Tab>` - matching bracket
- `,<Tab>` - switch C/C++ header and implementation
- Visual `,y` / `,d` - copy / cut to system clipboard
- Normal/Visual `,p` / `,P` - paste after / before from system clipboard
- Normal/Visual `,ac` - copy file:line / selected range with a comment;
  `<Enter>` accepts the comment prompt, `<Esc>` cancels

## Buffers, windows and quickfix

- `,bn` / `,bp` / `,be` - next / previous / last edited buffer
- `,bd` / `,bo` - delete buffer / keep only current buffer
- `,lb` - list buffers
- `,sb` / `,bs` - choose buffer by number
- Arrow keys - resize current split
- `cn` / `cp` - next / previous quickfix item
- `co` / `,co` - open quickfix
- `cc` / `,cc` - close quickfix
- Quickfix `<Enter>` - jump to file and line

Project text replacement: search with `,fg`, send results with `<C-q>`, then
`:cfdo %s/\<OldName\>/NewName/g | update`. This edits and saves every file
in quickfix. Prefer `,rn` for language-aware symbol renaming.

## Code navigation and diagnostics

Requires an attached language server.

- `gd` / `gr` - definitions / references
- `K` - hover information
- `,rn` - rename symbol; review changes, then `:wa` to save all
- `,ca` - code actions
- `,ci` - sort imports and remove unused imports (JS/TS buffers with ts_ls); manual, does not save
- `,d` - current-line diagnostics
- `,fd` / `,fD` - workspace / current-buffer diagnostics
- `,ad` - Apple Developer Documentation for Swift symbol under cursor
- `:TSVersion` - active TypeScript version, source and workspace

Insert completion: `<C-Space>` triggers, `<C-k>` / `<C-j>` selects previous/next,
`<Enter>` confirms selection, `<C-e>` closes. `<Tab>` / `<S-Tab>` selects
completion items or jumps through snippets.

## Formatting and linting

Supported buffers format on save. Web files use Biome when a project Biome
config and executable are available; JSON otherwise uses jq.

- `,mf` - format current buffer
- `,ml` / `:ProjectLintFile` - lint current Swift file
- `:ProjectFormat` / `:ProjectLint` - format / lint discovered Swift source directories

## Git changes and review

- `]c` / `[c` - next / previous hunk
- `,hp` / `,hi` - preview hunk in popup / inline
- `,hs` / `,hr` - stage / reset hunk (Visual: selected lines)
- `,hS` / `,hR` - stage / reset entire buffer
- `,gd` - choose diff target: working tree, staged, branch or recent commit
- `:CodeDiff main...HEAD` - PR-style local review
- `:CodeDiff history` - commit history

CodeDiff: `]c` / `[c` hunks, `]f` / `[f` files, `t` side-by-side/inline,
`gc` compact mode, `q` close, `g?` all keys.
Atlas PR view: `gd` diff, `gc` checkout, `A` actions, `a` / `i` add/reply
comment, `g?` all keys. General Git operations use the tmux Lazygit popup.

## Debugging

Shared by Xcode and Node.js; generic actions follow the active session.

- `,db` - toggle breakpoint
- `,ds` / `,dd` - start Xcode launch/attach or choose Node.js configuration
- `,dc` - continue
- `,dn` / `,di` / `,do` - step over / into / out
- `,dp` - pause
- `,dx` - stop Xcode target / disconnect attached Node.js without terminating it
- `,dv` / `,dV` - evaluate cursor expression / show scopes and variables
- `,de` - enter expression
- `,du` / `,dr` - toggle debugger UI / open REPL

Variables: `<Enter>` or double-click expands objects. Use stacks for frames,
watches for persistent expressions, REPL for commands. Node.js expressions
are JavaScript, not LLDB commands.

Docker Node.js attach: enable Inspector and publish its port only on localhost.
Open matching local source, `,db`, `,ds`, select remote attachment. Enter
address, port, local project root and actual container root. Unverified
breakpoints: check source maps, matching sources and root mapping. Full setup
and troubleshooting are in README's Unified debugging section.

## Xcode builds, tests and previews

- `,X` - action menu (also Clean, LSP Repair, Build Settings Sync, Build Server Status)
- `,xo` / `,xw` - select workspace / toggle workspaces pane
- `,xs` / `,xd` - select scheme / destination
- `,xb` / `,xB` - build / build for testing
- `,xr` / `,xk` - run / stop
- `,xt` / `,x.` / `,xc` - all tests / repeat last run / test at cursor
- `,xe` / `,xR` - toggle test explorer / refresh it
- `,xpl` - select test plan
- `,xS` / `,xT` - run selected tests / toggle test status
- `,xl` / `,xx` / `,xC` - build log / build errors / console
- `,xq` - refresh current-file diagnostics
- `,xp` / `,xP` - render SwiftUI preview in image buffer / Explorer
- `,xpr` / `,xv` - refresh last preview / choose appearance and orientation
- `,xh` / `,xi` - health / toggle status

Start: `,xo` -> `,xs` -> `,xd` -> `,xb` or `,xr`. Debug with `,ds`.
Managed panes and image previews: `q` closes. Failed tests/builds populate
quickfix; `<Enter>` jumps to the reported location.

Test explorer: `<Space>` checks a test, `<Enter>` expands/collapses a group,
`<Tab>` expands/collapses all, `a` / `u` selects/clears all, `t` runs checked
tests, `r` refreshes, `o` opens source, `[` / `]` jumps between failures.

`Xcode?` in statusline: inspect `,xi`; verify the operation in Xcode before
using `,X` -> Reconcile uncertain Xcode operation. Reconciliation does not
cancel or inspect Xcode.

Connection: `:XcodeMCPConnect` / `:XcodeMCPDisconnect`.
Health: `:XcodeHealth`, `:checkhealth vim.lsp`, `:checkhealth snacks`.

# Neovim

- Read `README.md` for setup and integration details and `HELP.md` for the daily
  shortcut reference.
- When adding, changing, or removing mappings, commands, or interactive
  workflows, update `HELP.md` in the same change. Include relevant modes and
  contextual pane/picker keys; check plugin defaults when their behavior changes.
- Keep `HELP.md` compact and task-oriented: shortcuts and short workflow
  reminders, not a Neovim tutorial, plugin inventory, or installation guide.
- Keep shortcut lists in `HELP.md` only. Link from `README.md`, which owns setup,
  dependencies, implementation details, and extended troubleshooting.
- Verify help-window changes with
  `nvim --headless -u NONE -i NONE -l tests/nvim-help.lua` from the repository root.
  This check needs no plugins and must not depend on the live home configuration.

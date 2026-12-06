# Lig

`config.toml` uses Lig's `terminal` theme to follow the terminal's colors.
Hidden files are suggested, and navigation wraps around. Tab accepts a
suggestion without running it; Up/Down (or Ctrl-P/Ctrl-N) navigate. Enter accepts
the selected suggestion and runs the resulting command, including in history
search. With no popup, Enter runs the line as typed. Esc closes the popup so
Enter can run the line without accepting a suggestion.

Run `./lig/install.sh` or select Lig in the root checklist to symlink the config
to `~/.config/lig/config.toml`. If Lig is missing, the installer uses its
Homebrew tap on macOS or an upstream SHA-256-verified Linux release binary in
`~/.local/bin`. Existing configs are backed up under `old/`.

## Git aliases

`specs/git.json` is a copy of Lig 1.4.4's built-in Git spec, extended with the
aliases in `home/gitconfig`: `st`, `br`, `ci`, `co`, `cob`, `tip`, `ls`, and
`yolo`. The installer symlinks it to `~/.config/lig/specs/git.json`.

The simple aliases share their target's completions. `checkout` and `co`
explicitly suggest `.` to restore tracked files in the current directory,
ahead of hidden-file matches such as `.git/`. This discards local changes.
`cob` starts with a new branch name, `ls` completes path filters, and `yolo`
only has a description.
Completion does not execute the aliases (including `yolo`'s network request).

This spec overrides Lig's built-in Git spec; Git alias changes and upstream
completion updates must be merged manually. To refresh the base, move the
custom spec aside, run `lig specs new git`, then reapply the alias additions.
Validate with `lig specs check git` and `lig complete 'git st'`.

Shell integration is managed separately in the shell configuration; this
installer does not run `lig install` or rewrite shell startup files.

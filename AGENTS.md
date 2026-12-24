# Working in this repo

macOS dotfiles, applied to real homes with chezmoi. The [README](README.md) explains the layout, the filename prefixes, and what may become a template.

## Rules

- **This repo is public.** No employer, machine or other people's details in files, commit messages or PR text. They belong in `~/.zshrc.local` and `~/.gitconfig.local`; only `.gitleaks.toml` may name what it bans.
- **Turn the hook on in a fresh clone:** `git config core.hooksPath .githooks`. Never commit with `--no-verify`.
- **Edit the source here, not the installed copy**, which the next apply overwrites. Show the owner `chezmoi diff --source "$PWD"` and leave `chezmoi apply` to them: it changes the home and installs packages.
- **A new file at the root goes in `.chezmoiignore`** in the same commit, unless it is meant to be installed. Otherwise chezmoi copies it into the home.
- **README rows change with the file they describe**, in the same commit.
- **A fix starts with a failing case in `tests/`.** Use made-up data, never a real transcript or config.
- **Commits and PRs credit no tool:** no co-author trailer, no "generated with" line.
- `modify_` files edit files that an app owns. Set only the managed keys and pass everything else through.

## Checks

CI runs all of these. Locally, run the ones for what you changed.

| Changed | Run |
|---|---|
| Anything | `gitleaks git . --config .gitleaks.toml` after committing |
| `dot_claude/executable_statusline.sh` | `/bin/bash tests/statusline.sh` (macOS bash is 3.2, keep it working there) |
| A `modify_` file, `.chezmoi.toml.tmpl`, `.chezmoiignore`, or a file added or renamed | `bash tests/chezmoi.sh` (uses a temporary home) |
| A bash or sh script | `shellcheck <file>` |
| `dot_zshrc`, `dot_zprofile` | `zsh -n <file>` |
| `.gitleaks.toml` | The scan above, plus throwaway samples kept outside the repo |

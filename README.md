# dotfiles

macOS dotfiles for two Macs, managed with chezmoi. The parts worth stealing: a tailscaled/brew drift resync, a clauded wrapper for Claude Code, a pre-update app quitter, tmux status-bar scripts that never block, an incognito shell, and a prompt that shows colored pipestatus.

**This is personal config. Fork it, read it, take what you want. Don't apply it blind.**

## Things worth stealing

| Problem | File | Fix |
|---|---|---|
| `brew upgrade tailscale` swaps the binary but leaves the running daemon on the old version | [`bin/tailscaled-resync`](dot_local/bin/executable_tailscaled-resync) | Detects the drift between installed and running versions and bounces the daemon |
| Claude Code under cmux inherits environment it shouldn't, and flag support varies by version | [`bin/clauded`](dot_local/bin/executable_clauded) | Wrapper that scrubs the inherited env and probes which flags the installed version accepts |
| macOS update restarts reopen every app, regardless of the "reopen windows" checkbox | [`bin/preupdate`](dot_local/bin/executable_preupdate) | Quits apps cleanly before you hit Restart, so nothing comes back uninvited |
| VCS calls in the status bar can hang tmux redraws | [`bin/tmux-scm`](dot_local/bin/executable_tmux-scm), [`bin/tmux-metrics`](dot_local/bin/executable_tmux-metrics) | Serve a cached answer instantly, refresh detached in the background; git and Sapling |
| Sensitive commands end up in shell history | `incognito()` in [`dot_zshrc`](dot_zshrc) | Drops into a shell that writes no history, marked in the prompt |
| Every package manager has its own upgrade command, so some tools quietly go stale | `upgrade()` in [`dot_zshrc`](dot_zshrc) | Runs `brew upgrade`, `npm update -g` and `rustup update`, skipping any tool that isn't installed and reporting which steps failed |
| `$?` only reports the last stage of a pipeline | the pipestatus prompt in [`dot_zshrc`](dot_zshrc) | Prompt prints every stage's exit code, failures in color |
| Claude Code's default statusline says nothing about context, quota, or how many tokens a session has gone through | [`dot_claude/executable_statusline.sh`](dot_claude/executable_statusline.sh) | Statusline with context-window and quota bars, plus the session's tokens in and out, subagents included, summed incrementally from the transcripts by a detached refresh so no render waits on them |
| Claude Code owns `~/.claude/settings.json` — it rewrites the file, installers add hooks to it, and it holds per-machine paths that cannot be published | [`dot_claude/modify_settings.json`](dot_claude/modify_settings.json) | Sets only the preferences worth carrying to a new machine, and leaves the rest of the file alone |
| "Review this carefully" gets a coding agent to spawn three subagents, read the summaries, and declare victory | [`dot_codex/skills/exact_ultracode`](dot_codex/skills/exact_ultracode) | A Codex skill that forces a real fleet inside a budget: build mode (research, one-page brief, implementation by file ownership, verification, review) and audit mode (research, validation, fresh-context skeptics, gap round), with a binding roster, results in files, and a report that shows planned versus actual agents and wall-clock |

## Install

```sh
sh -c "$(curl -fsLS get.chezmoi.io)" -- init --source ~/Code/dotfiles --apply zurfyx
```

Or look first:

```sh
sh -c "$(curl -fsLS get.chezmoi.io)" -- init --source ~/Code/dotfiles zurfyx
chezmoi diff
chezmoi apply
```

Note that `chezmoi apply` also runs `brew bundle` against a short Brewfile. Later, `chezmoi update` pulls the latest and applies it.

The source lives at `~/Code/dotfiles` (set via `sourceDir` in the config template), so the repo is a normal project directory rather than hidden under `~/.local/share`.

## Layout

| Repo | Installed | What |
|---|---|---|
| [`dot_zshrc`](dot_zshrc) | `~/.zshrc` | Interactive shell: prompt (pipestatus), aliases, `incognito()`, `upgrade()` |
| [`dot_zprofile`](dot_zprofile) | `~/.zprofile` | Login shell: PATH and environment |
| [`dot_gitconfig`](dot_gitconfig) | `~/.gitconfig` | Git config: aliases, and an include of `~/.gitconfig.local` |
| [`dot_tmux.conf`](dot_tmux.conf) | `~/.tmux.conf` | tmux config and status-bar wiring |
| [`dot_local/bin/`](dot_local/bin) | `~/.local/bin/` | Standalone scripts (the table above) |
| [`dot_config/cmux/cmux.json`](dot_config/cmux/cmux.json) | `~/.config/cmux/cmux.json` | cmux terminal UI preferences, Computer Use on |
| [`Library/Application Support/com.mitchellh.ghostty/config`](Library/Application%20Support/com.mitchellh.ghostty/config) | `~/Library/Application Support/com.mitchellh.ghostty/config` | Ghostty terminal config |
| [`Library/Application Support/Code/User/`](Library/Application%20Support/Code/User) | `~/Library/Application Support/Code/User/` | VS Code settings and keybindings |
| [`dot_claude/executable_statusline.sh`](dot_claude/executable_statusline.sh) | `~/.claude/statusline.sh` | Claude Code statusline: context, prompt cache, cost, session token totals, quota |
| [`dot_claude/modify_settings.json`](dot_claude/modify_settings.json) | part of `~/.claude/settings.json` | Claude Code preferences, merged into whatever is already there |
| [`dot_codex/modify_config.toml`](dot_codex/modify_config.toml) | part of `~/.codex/config.toml` | Codex model preference and subagent concurrency, merged into the app-owned config |
| [`dot_codex/skills/exact_ultracode/`](dot_codex/skills/exact_ultracode) | `~/.codex/skills/ultracode/` | The ultracode agent skill for Codex; `exact_` so a file removed here is removed there too |
| [`.chezmoiscripts/`](.chezmoiscripts) | not installed | Setup scripts run by `chezmoi apply` |
| [`tests/`](tests) | not installed | Tests run in CI: the statusline's token accounting, and an apply to a home already in use |
| [`.chezmoi.toml.tmpl`](.chezmoi.toml.tmpl) | `~/.config/chezmoi/chezmoi.toml` | Points chezmoi at this directory and makes everything it writes owner-only |

How chezmoi filenames map: `dot_` becomes a leading `.` on install,
`executable_` becomes `chmod +x`,
`modify_` marks a script that edits the existing file rather than replacing it,
`exact_` on a directory removes anything in the installed directory that has no counterpart here,
and a `.tmpl` suffix marks a Go template rendered with local data. `run_once_` scripts run a single time ever;
`run_onchange_` scripts run whenever their content changes.
Anything under `.chezmoiscripts/` runs during `chezmoi apply` but is never installed to `$HOME`.
`symlink_` files hold a link target rather than content.
No file here uses `private_`: the `umask` in `.chezmoi.toml.tmpl` makes everything chezmoi writes owner-only (files 0600, directories and executables 0700), because macOS creates `~/Library` and `~/Library/Application Support` that way and the default umask would loosen them to 0755.

## What's parameterized and why

Almost nothing. `chezmoi init` asks no questions, and the repo has four templates: `.chezmoi.toml.tmpl`, which points chezmoi at this directory and sets its umask; `.chezmoiscripts/run_onchange_before_20-packages.sh.tmpl`, which hashes the Brewfile so that a change to it runs `brew bundle` again; `dot_claude/modify_settings.json`, which sets a handful of keys in a file the application itself owns; and `dot_codex/modify_config.toml`, which does the same for the Codex model preference and subagent concurrency. Names, aliases, paths, font sizes, my email — all literal values sitting in the files where you can read them.

A value leaves a tracked file for exactly two reasons:

1. **Publishing it would cause harm.** Employer tool names, hostnames, other people's email addresses, absolute home paths, anything secret. Those live in `~/.zshrc.local` and `~/.gitconfig.local`, outside this repo, and `.gitleaks.toml` enforces their absence. `~/.claude/settings.json` and `~/.codex/config.toml` are the app-owned cases: the files cannot move, so the repo reaches in and sets only the keys that are safe to publish, while everything beside them is never read or written.
2. **It genuinely differs between my own machines.** That is what chezmoi templates are for. Nothing needs one today.

"Someone forking this would want a different value" is deliberately not on the list. This is my config, published so it can be read and borrowed from, not a framework to be configured. Every variable added for a hypothetical stranger puts one more layer between a reader and the line they came for. Copy the file, change the name, move on.

## Local overrides

- `~/.zshrc.local` is sourced last, if present.
- `~/.gitconfig.local` is included, if present.

Both are untracked and machine-local; private and work-specific config lives there rather than here. A machine without them still gets a complete, working setup.

## Guardrails

- [gitleaks](https://github.com/gitleaks/gitleaks) runs as a pre-commit hook and in CI, with custom vocabulary rules on top of the defaults.
- Commit identity is checked against a short allowed list, so a stray work account cannot author here.
- [`tests/chezmoi.sh`](tests/chezmoi.sh) applies the repo to a made-up home already in use, and checks that only the managed keys change and that private folders stay private.
- [`tests/statusline.sh`](tests/statusline.sh) runs the statusline against synthetic transcripts in CI, on Linux and on macOS's bash 3.2.
- The repo contains no secrets and no hostnames. The only identity in it is my own name and email, which every commit shows anyway.

## License

[MIT](LICENSE).

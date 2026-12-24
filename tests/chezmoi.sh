#!/bin/bash
#
# Applies this repo to a made-up home that is already in use, and checks that
# only the managed keys change, nothing gets looser permissions, and a second
# pass has nothing left to do. Needs chezmoi and jq. Scripts are excluded, so it
# installs nothing, and it never reads or writes the real home.
#
#   bash tests/chezmoi.sh

set -euo pipefail
umask 077

REPO=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd -P)
WORK=$(mktemp -d "${TMPDIR:-/tmp}/chezmoi-test.XXXXXX")
trap 'rm -rf "$WORK"' EXIT
H="$WORK/home"
FAILS=0
fail() { printf 'FAIL %s\n' "$*"; FAILS=$((FAILS + 1)); }

# A clean environment, so no XDG_* or CHEZMOI_* variable leads back to the real
# home, and the usual umask, so owner-only modes have to come from the repo.
cz() {
  (umask 022 && exec env -i PATH="$PATH" HOME="$H" chezmoi --no-tty --source "$REPO" --destination "$H" \
    --config "$WORK/chezmoi.toml" --persistent-state "$WORK/state.boltdb" --cache "$WORK/cache" "$@")
}

mkdir -p "$H/Library/Application Support/Code/User" "$H/.config" "$H/.claude" "$H/.codex/skills/other"
echo keep | tee "$H/.zshrc.local" "$H/.codex/auth.json" "$H/.codex/skills/other/SKILL.md" >/dev/null
echo '{"env":{"OTHER":"1"},"hooks":{"Stop":[{"command":"a && b"}]},"effortLevel":"low"}' >"$H/.claude/settings.json"
cp "$H/.claude/settings.json" "$WORK/settings.before"
cz init --config-path "$WORK/chezmoi.toml"

# Name, existing config.toml, and what it must become.
codex() {
  printf '%s\n' "$2" >"$H/.codex/config.toml"
  cz apply --exclude=scripts || fail "$1: apply"
  printf '%s\n' "$3" | diff - "$H/.codex/config.toml" || fail "$1: config.toml is not as expected"
  cz execute-template "{{ include \"$H/.codex/config.toml\" | fromToml | toJson }}" >/dev/null || fail "$1: invalid TOML"
  cz verify --exclude=scripts || fail "$1: a second pass would change something"
}
MODEL='model = "gpt-5.6-sol[1m]"'
MAX='max_concurrent_threads_per_session = 11'
codex 'managed keys present' \
  $'model = "old"\nother = 1\n\n[agents] # mine\ndepth = 2\nmax_concurrent_threads_per_session = 3\n\n[profiles.x]\nmodel = "x"\nmax_concurrent_threads_per_session = 4' \
  "$MODEL"$'\nother = 1\n\n[agents] # mine\n'"$MAX"$'\ndepth = 2\n\n[profiles.x]\nmodel = "x"\nmax_concurrent_threads_per_session = 4'
codex 'managed keys absent' $'other = 1\n\n[profiles.x]\nmodel = "x"' \
  "$MODEL"$'\nother = 1\n\n[profiles.x]\nmodel = "x"\n[agents]\n'"$MAX"

codex 'lines that only look like headers' \
  $'notes = """\n[Style]\n[agents]\n"""\nlist = [\n["a"],\n]\nmodel = "old"\n\n[agents]\nnotes = """\n[x]\n"""\nmax_concurrent_threads_per_session = 3' \
  $'notes = """\n[Style]\n[agents]\n"""\nlist = [\n["a"],\n]\n'"$MODEL"$'\n\n[agents]\n'"$MAX"$'\nnotes = """\n[x]\n"""'

unmanaged='del(.cleanupPeriodDays, .attribution, .statusLine, .skipDangerousModePermissionPrompt, .effortLevel, .tui, .env.DISABLE_AUTOUPDATER)'
diff <(jq -S "$unmanaged" "$WORK/settings.before") <(jq -S "$unmanaged" "$H/.claude/settings.json") || fail 'settings.json: an unmanaged key changed'
[ "$(jq -r '.effortLevel + .env.DISABLE_AUTOUPDATER' "$H/.claude/settings.json")" = high1 ] || fail 'settings.json: managed keys not set'
[ "$(cat "$H/.zshrc.local" "$H/.codex/auth.json" "$H/.codex/skills/other/SKILL.md")" = $'keep\nkeep\nkeep' ] || fail 'an unmanaged file changed'
[ "$(ls "$H")" = Library ] || fail "repo files installed into the home: $(ls "$H")"
loose=$(find "$H" -exec ls -ld {} + | grep -vE '^[-d]...------' || true)
[ -z "$loose" ] || fail "readable by others:"$'\n'"$loose"

[ "$FAILS" -eq 0 ] && echo 'ok   chezmoi: applies cleanly to a home already in use'
exit "$((FAILS > 0))"

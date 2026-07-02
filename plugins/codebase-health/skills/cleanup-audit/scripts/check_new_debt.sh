#!/usr/bin/env bash
# Prevention ratchet: flag NEWLY INTRODUCED debt (incompleteness markers and
# suppressed diagnostics) in changed lines. Warn-only by default — this script
# never mutates anything and never blocks unless asked (--strict, for CI).
#
# Usage:
#   check_new_debt.sh [BASE_REF]      # scan added lines since BASE_REF (default: uncommitted vs HEAD)
#   check_new_debt.sh --hook          # Claude Code PostToolUse hook mode: reads tool JSON on stdin,
#                                     #   checks the edited file (untracked files are scanned whole);
#                                     #   emits hookSpecificOutput.additionalContext JSON so the
#                                     #   warning actually reaches the model (plain stdout would not)
#   check_new_debt.sh --strict [REF]  # exit 1 if new debt found; exit 1 on unresolvable REF too —
#                                     #   a CI gate that silently passes is worse than no gate
#
# Loop-safety invariant (references/loop-safety.md): this is a REPORTER. Exit
# codes signal; nothing is ever modified, reverted, or auto-fixed.
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=debt_patterns.sh
. "$SCRIPT_DIR/debt_patterns.sh"

STRICT=0
HOOK=0
BASE="HEAD"
for arg in "$@"; do
  case "$arg" in
    --strict) STRICT=1 ;;
    --hook)   HOOK=1 ;;
    *)        BASE="$arg" ;;
  esac
done

git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0  # not a repo: nothing to compare against

# An unresolvable BASE (typo, shallow CI clone, unborn HEAD) must never look
# like a clean pass — loop-safety invariant 6 (no silent truncation).
if ! git rev-parse --verify --quiet "$BASE^{commit}" >/dev/null 2>&1; then
  if [ "$HOOK" = 1 ]; then
    BASE=""  # brand-new repo: treat every tracked line as added? No — hook falls back to whole-file scan below.
  else
    echo "[codebase-health] cannot resolve base ref '$BASE' — nothing was checked." >&2
    [ "$STRICT" = 1 ] && exit 1
    exit 0
  fi
fi

diff_added() { # added lines only, with file:line prefixes
  git diff -U0 "$BASE" -- "$@" 2>/dev/null \
    | awk '/^\+\+\+ b\//{f=substr($0,7)} /^@@/{split($3,a,","); ln=substr(a[1],2)} /^\+[^+]/{printf "%s:%s:%s\n", f, ln, substr($0,2); ln++}'
}

emit_hook_context() { # $1 = message; JSON-escape newlines/quotes without jq
  py_escaped=$(printf '%s' "$1" | python3 -c 'import json,sys; print(json.dumps(sys.stdin.read()))' 2>/dev/null) || py_escaped='"[codebase-health] new debt introduced (see check_new_debt.sh)"'
  printf '{"hookSpecificOutput":{"hookEventName":"PostToolUse","additionalContext":%s}}\n' "$py_escaped"
}

added=""
if [ "$HOOK" = 1 ]; then
  # PostToolUse hook: stdin carries the tool-call JSON; extract file_path without jq.
  input=$(cat 2>/dev/null || true)
  fp=$(printf '%s' "$input" | grep -oE '"file_path"[[:space:]]*:[[:space:]]*"[^"]+"' | head -1 | sed -E 's/.*"file_path"[[:space:]]*:[[:space:]]*"([^"]+)".*/\1/')
  [ -z "$fp" ] && exit 0
  [ -f "$fp" ] || exit 0
  if [ -n "$BASE" ] && git ls-files --error-unmatch -- "$fp" >/dev/null 2>&1; then
    added=$(diff_added "$fp")
  else
    # Untracked (newly created) file — the most common "just introduced debt"
    # case. No diff exists yet; scan the whole file.
    added=$(grep -nE ".*" "$fp" 2>/dev/null | sed "s|^|$fp:|" | head -500)
  fi
else
  added=$(diff_added)
fi
[ -z "$added" ] && exit 0

new_markers=$(printf '%s\n' "$added" | grep -iE "$MARKER_RE" || true)
new_suppress=$(printf '%s\n' "$added" | grep -E "$SUPPRESS_RE" || true)

[ -z "$new_markers" ] && [ -z "$new_suppress" ] && exit 0

msg="[codebase-health] newly introduced debt in changed lines:"
[ -n "$new_markers" ]  && msg="$msg
  incompleteness markers:
$(printf '%s\n' "$new_markers"  | sed 's/^/    /' | head -20)"
[ -n "$new_suppress" ] && msg="$msg
  suppressed diagnostics:
$(printf '%s\n' "$new_suppress" | sed 's/^/    /' | head -20)"
msg="$msg
  If intentional, fine — but each marker is a future incomplete-logic finding.
  (warn-only; see cleanup-audit references/loop-safety.md)"

if [ "$HOOK" = 1 ]; then
  emit_hook_context "$msg"   # JSON on stdout is the only channel that reaches the model
else
  echo "$msg"
fi

[ "$STRICT" = 1 ] && exit 1
exit 0

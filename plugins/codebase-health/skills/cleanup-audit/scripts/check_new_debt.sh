#!/usr/bin/env bash
# Prevention ratchet: flag NEWLY INTRODUCED debt (incompleteness markers and
# suppressed diagnostics) in changed lines. Warn-only by default — this script
# never mutates anything and never blocks unless asked (--strict, for CI).
#
# Usage:
#   check_new_debt.sh [BASE_REF]      # scan added lines since BASE_REF (default: uncommitted vs HEAD)
#   check_new_debt.sh --hook          # Claude Code PostToolUse hook mode: reads tool JSON on stdin,
#                                     #   checks only the edited file's uncommitted diff
#   check_new_debt.sh --strict [REF]  # exit 1 if new debt found (CI gate — repo owner's choice)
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

diff_added() { # added lines only, with file:line prefixes
  git diff -U0 "$BASE" -- "$@" 2>/dev/null \
    | awk '/^\+\+\+ b\//{f=substr($0,7)} /^@@/{split($3,a,","); ln=substr(a[1],2)} /^\+[^+]/{printf "%s:%s:%s\n", f, ln, substr($0,2); ln++}'
}

paths=()
if [ "$HOOK" = 1 ]; then
  # PostToolUse hook: stdin carries the tool-call JSON; extract file_path without jq.
  input=$(cat 2>/dev/null || true)
  fp=$(printf '%s' "$input" | grep -oE '"file_path"[[:space:]]*:[[:space:]]*"[^"]+"' | head -1 | sed -E 's/.*"file_path"[[:space:]]*:[[:space:]]*"([^"]+)".*/\1/')
  [ -z "$fp" ] && exit 0
  paths=("$fp")
fi

added=$(diff_added ${paths[@]+"${paths[@]}"})
[ -z "$added" ] && exit 0

new_markers=$(printf '%s\n' "$added" | grep -iE "$MARKER_RE" || true)
new_suppress=$(printf '%s\n' "$added" | grep -E "$SUPPRESS_RE" || true)

[ -z "$new_markers" ] && [ -z "$new_suppress" ] && exit 0

echo "[codebase-health] newly introduced debt in changed lines (vs $BASE):"
[ -n "$new_markers" ]  && { echo "  incompleteness markers:"; printf '%s\n' "$new_markers"  | sed 's/^/    /' | head -20; }
[ -n "$new_suppress" ] && { echo "  suppressed diagnostics:"; printf '%s\n' "$new_suppress" | sed 's/^/    /' | head -20; }
echo "  If intentional, fine — but each marker is a future incomplete-logic finding."
echo "  (warn-only; see cleanup-audit references/loop-safety.md)"

[ "$STRICT" = 1 ] && exit 1
exit 0

#!/usr/bin/env bash
# Self-test for the codebase-health suite's deterministic layer.
#
# Runs run_audit.sh, render_report.py, and check_new_debt.sh against the
# planted-defect corpus (test-fixtures/planted/ + EXPECTED_FINDINGS.yaml) and
# asserts recall + exclusion behavior. Exits non-zero on any miss.
#
# This is the ground-truth harness: agent prompts can't be unit-tested, but
# everything mechanical can — and every real-world miss gets planted into the
# corpus before its fix (see references/audit-state-and-verify.md).
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SKILL_SCRIPTS="$ROOT/plugins/codebase-health/skills/cleanup-audit/scripts"
FIXTURE_SRC="$ROOT/test-fixtures/planted"

PASS=0
FAIL=0
ok()   { PASS=$((PASS+1)); echo "  ok  - $1"; }
fail() { FAIL=$((FAIL+1)); echo "  FAIL - $1"; }
assert_grep()     { if grep -qiE "$2" "$1" 2>/dev/null; then ok "$3"; else fail "$3"; fi; }
assert_not_grep() { if grep -qiE "$2" "$1" 2>/dev/null; then fail "$3"; else ok "$3"; fi; }

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

echo "== 1. run_audit.sh against the planted corpus =="
cp -R "$FIXTURE_SRC" "$WORK/planted"
# logs live OUTSIDE the scanned tree — the runner's own output mentions marker
# words ("stubs", ...) and would otherwise become a planted marker itself
( cd "$WORK/planted" && bash "$SKILL_SCRIPTS/run_audit.sh" . > "$WORK/run1.log" 2>&1 )
M="$WORK/planted/audit/markers.txt"
S="$WORK/planted/audit/suppressions.txt"

assert_grep "$WORK/run1.log" "Detected stack:.*python" "stack detection finds python (manifest in TARGET)"
[ -f "$M" ] && ok "markers.txt written" || fail "markers.txt written"
assert_grep "$M" "TODO: wire up"           "A1: uppercase TODO caught"
assert_grep "$M" "todo: also handle"       "A2: lowercase todo caught (case-insensitive)"
assert_grep "$M" "for now"                 "A3: 'for now' caught (taxonomy marker)"
assert_grep "$M" "WIP - do not rely"       "A4: WIP caught"
assert_grep "$M" "TBD: batch size"         "A5: TBD caught"
assert_grep "$M" "PLACEHOLDER until"       "A6: PLACEHOLDER caught"
assert_grep "$M" "NotImplementedError"     "A7: NotImplementedError caught"
assert_not_grep "$M" "node_modules"        "X1: vendored node_modules excluded from markers"
[ -f "$S" ] && ok "suppressions.txt written" || fail "suppressions.txt written"
assert_grep "$S" "nosec"                   "G1: #nosec suppression caught"
assert_grep "$S" "noqa"                    "G2: noqa suppression caught"
[ -f "$WORK/planted/audit/counts.env" ] && ok "counts.env written (ratchet input)" || fail "counts.env written (ratchet input)"

echo "== 2. no self-poisoning: second run over same tree, counts stable =="
c1=$(grep marker_count "$WORK/planted/audit/counts.env" | cut -d= -f2)
( cd "$WORK/planted" && bash "$SKILL_SCRIPTS/run_audit.sh" . > "$WORK/run2.log" 2>&1 )
c2=$(grep marker_count "$WORK/planted/audit/counts.env" | cut -d= -f2)
if [ "$c1" = "$c2" ] && [ -n "$c1" ] && [ "$c1" -gt 0 ]; then
  ok "marker_count stable across runs ($c1) — audit/ excluded from its own seed"
else
  fail "marker_count drifted run1=$c1 run2=$c2 — audit/ self-poisoning"
fi

echo "== 3. monorepo detection: TARGET manifest, not cwd =="
mkdir -p "$WORK/mono"
cp -R "$FIXTURE_SRC" "$WORK/mono/py_subpkg"
( cd "$WORK/mono" && bash "$SKILL_SCRIPTS/run_audit.sh" py_subpkg > "$WORK/mono.log" 2>&1 )
assert_grep "$WORK/mono.log" "Detected stack:.*python" "python detected from TARGET subdir (cwd has no manifest)"

echo "== 4. renderer: pills, false-positive guard, pipe paragraph =="
cat > "$WORK/report.md" <<'EOF'
# Report
### [HIGH] Fake validator accepts anything
- Location: planted_pkg/auth.py:9
### Safe Deletion Workflow
A paragraph with a pipe | that must stay a paragraph.

| Tag | Severity |
| --- | --- |
| IL-H1 | HIGH |
EOF
python3 "$SKILL_SCRIPTS/render_report.py" "$WORK/report.md" -o "$WORK/report.html" >/dev/null 2>&1
assert_grep "$WORK/report.html" '<h3 id="high-fake-validator[^"]*"><span class="pill high">HIGH</span>' "heading-format finding gets a severity pill"
assert_grep "$WORK/report.html" '<h3 id="safe-deletion-workflow">Safe Deletion Workflow</h3>' "ordinary 'Safe ...' heading NOT pill-ified"
assert_grep "$WORK/report.html" '<p>A paragraph with a pipe \|' "pipe-in-prose stays a paragraph"
assert_grep "$WORK/report.html" '<td><span class="pill high">HIGH</span></td>' "table-cell severity still pilled"

echo "== 5. check_new_debt.sh: flags newly introduced debt, warn-only =="
mkdir -p "$WORK/repo" && cd "$WORK/repo"
git init -q && git -c user.email=t@t -c user.name=t commit -q --allow-empty -m init
printf 'def f():\n    return 1\n' > clean.py
git add clean.py && git -c user.email=t@t -c user.name=t commit -qm clean
printf '# TODO: finish this\ndef g():\n    return None  # type: ignore\n' > new.py
git add new.py
out=$(bash "$SKILL_SCRIPTS/check_new_debt.sh" 2>&1); rc=$?
if [ "$rc" -eq 0 ] && echo "$out" | grep -q "TODO: finish this"; then ok "new marker flagged, exit 0 (warn-only)"; else fail "new marker flagged, exit 0 (warn-only) [rc=$rc]"; fi
if echo "$out" | grep -q "type: ignore"; then ok "new suppression flagged"; else fail "new suppression flagged"; fi
bash "$SKILL_SCRIPTS/check_new_debt.sh" --strict >/dev/null 2>&1; rc=$?
if [ "$rc" -eq 1 ]; then ok "--strict exits 1 on new debt (CI gate)"; else fail "--strict exits 1 on new debt [rc=$rc]"; fi
echo '{"tool_input":{"file_path":"new.py"}}' | bash "$SKILL_SCRIPTS/check_new_debt.sh" --hook > hookout.txt 2>&1; rc=$?
if [ "$rc" -eq 0 ] && grep -q "TODO" hookout.txt; then ok "hook mode: edited file's new debt flagged, exit 0"; else fail "hook mode: edited file's new debt flagged [rc=$rc]"; fi
git -c user.email=t@t -c user.name=t commit -qm add
out=$(bash "$SKILL_SCRIPTS/check_new_debt.sh" 2>&1); rc=$?
if [ "$rc" -eq 0 ] && [ -z "$out" ]; then ok "no diff → silent, exit 0"; else fail "no diff → silent, exit 0 [rc=$rc out=$out]"; fi

echo
echo "== self-test: $PASS passed, $FAIL failed =="
[ "$FAIL" -eq 0 ]

#!/usr/bin/env bash
# Phase 1 deterministic evidence collector — language-agnostic.
# Auto-detects the stack (from manifests in TARGET, falling back to cwd) and runs
# the matching tool pack, writing raw output into ./audit/ for the agent to triage.
# Treats nothing as a verdict.
#
# Usage:   scripts/run_audit.sh [TARGET_DIR]
# Example: scripts/run_audit.sh src/
#
# Tools auto-skip if not installed (install hint printed). See
# references/cross-language-tooling.md for the full per-language pack.
# Safety: this script only READS the target; the only writes are under audit/.
set -uo pipefail

TARGET="${1:-.}"
OUT="audit"
mkdir -p "$OUT"
echo "==> Cleanup audit — target: $TARGET  output: $OUT/"

# Directories that must never contribute evidence: vendored deps, build output,
# VCS internals, and — critically — the audit output itself (otherwise run N's
# report poisons run N+1's marker seed).
EXCLUDE_DIRS=(node_modules .venv venv vendor dist build target .git .tox .mypy_cache __pycache__ "$OUT")
GREP_EXCLUDES=()
for d in "${EXCLUDE_DIRS[@]}"; do GREP_EXCLUDES+=(--exclude-dir="$d"); done

have() { command -v "$1" >/dev/null 2>&1; }
miss() { echo "    [skip] $1 not installed — $2"; }

# --- Stack detection: manifests under TARGET first, then cwd (monorepo-safe) ---
manifest() { # manifest <file> -> true if it exists in TARGET or cwd
  [ -e "$TARGET/$1" ] || [ -e "$1" ]
}
detected=""
if manifest pyproject.toml || manifest setup.cfg || manifest setup.py; then
  detected="$detected python"
fi
if manifest package.json; then
  detected="$detected node"
fi
if manifest Cargo.toml; then
  detected="$detected rust"
fi
if manifest go.mod; then
  detected="$detected go"
fi
[ -z "$detected" ] && detected=" unknown"
echo "==> Detected stack:$detected"

# ---------------- Python ----------------
if [[ "$detected" == *python* ]]; then
  echo "== Python pack =="
  # vulture is the primary dead-code finder (covers far more than ruff's unused-import/local rules).
  have vulture  && { echo "-> vulture";  vulture "$TARGET" --min-confidence 60 > "$OUT/py_vulture.txt"  2>&1 || true; } || miss vulture  "pip install vulture"
  # ruff: F covers unused imports/locals/redefs; C901 = McCabe complexity (replaces radon, no extra dep).
  have ruff     && { echo "-> ruff (F + C901 complexity)"; ruff check "$TARGET" --select F,C901 --output-format concise > "$OUT/py_ruff.txt" 2>&1 || true; } || miss ruff "pip install ruff"
  have deptry   && { echo "-> deptry";   deptry .                               > "$OUT/py_deptry.txt"   2>&1 || true; } || miss deptry   "pip install deptry"
  have bandit   && { echo "-> bandit";   bandit -r "$TARGET" -q                 > "$OUT/py_bandit.txt"   2>&1 || true; } || miss bandit   "pip install bandit"
  # Coverage ingestion (DY1): never RUN the suite here (read-only pass) — but if a
  # coverage data file already exists, render it. Uncovered public-API branches are
  # the cheapest incomplete-logic signal there is.
  if [ -e .coverage ] || [ -e "$TARGET/.coverage" ] || [ -e coverage.xml ]; then
    have coverage && { echo "-> coverage report (existing data)"; coverage report -m > "$OUT/py_coverage.txt" 2>&1 || true; }
  else
    echo "    [note] no coverage data found — run the test suite with coverage before the audit for uncovered-branch evidence"
  fi
  # Optional, only if your internal index carries them:
  have deadcode && { echo "-> deadcode (optional cross-check)"; deadcode "$TARGET" > "$OUT/py_deadcode.txt" 2>&1 || true; }
  have radon    && { echo "-> radon (optional)";                radon cc "$TARGET" -nc -s > "$OUT/py_radon.txt" 2>&1 || true; }
fi

# ---------------- TypeScript / JS ----------------
if [[ "$detected" == *node* ]]; then
  echo "== TS/JS pack =="
  # stderr goes to a sidecar file so the JSON stays parseable.
  have knip     && { echo "-> knip";     knip --no-exit-code --reporter json    > "$OUT/ts_knip.json"   2> "$OUT/ts_knip.err" || true; } || miss knip     "npm i -D knip"
  have ts-prune && { echo "-> ts-prune"; ts-prune                               > "$OUT/ts_prune.txt"   2>&1 || true; } || miss ts-prune "npm i -D ts-prune"
  have depcheck && { echo "-> depcheck"; depcheck                               > "$OUT/ts_depcheck.txt" 2>&1 || true; } || miss depcheck "npm i -D depcheck"
  [ -e coverage/lcov.info ] && { echo "-> coverage (existing lcov)"; cp coverage/lcov.info "$OUT/ts_lcov.info"; }
fi

# ---------------- Rust ----------------
if [[ "$detected" == *rust* ]]; then
  echo "== Rust pack =="
  have cargo && { echo "-> cargo build (dead_code/unused warnings)"; cargo build 2> "$OUT/rust_warnings.txt" || true; }
  have cargo-machete && { echo "-> cargo machete"; cargo machete > "$OUT/rust_machete.txt" 2>&1 || true; } || miss cargo-machete "cargo install cargo-machete"
  if have cargo && cargo +nightly udeps --version >/dev/null 2>&1; then
    echo "-> cargo udeps"; cargo +nightly udeps > "$OUT/rust_udeps.txt" 2>&1 || true
  else
    miss "cargo-udeps" "cargo install cargo-udeps (nightly)"
  fi
  have cargo && { echo "-> clippy"; cargo clippy 2> "$OUT/rust_clippy.txt" || true; }
fi

# ---------------- Go ----------------
if [[ "$detected" == *go* ]]; then
  echo "== Go pack =="
  have deadcode    && { echo "-> deadcode";    deadcode ./...    > "$OUT/go_deadcode.txt"    2>&1 || true; } || miss deadcode    "go install golang.org/x/tools/cmd/deadcode@latest"
  have staticcheck && { echo "-> staticcheck"; staticcheck ./... > "$OUT/go_staticcheck.txt" 2>&1 || true; } || miss staticcheck "go install honnef.co/go/tools/cmd/staticcheck@latest"
  have go          && { echo "-> go vet";      go vet ./...      > "$OUT/go_vet.txt"         2>&1 || true; }
fi

# ---------------- Cross-language: markers, suppressions, secrets, history ----------------
echo "== Cross-language =="

# Incompleteness markers (seed for Phase 3). Case-insensitive; includes every
# marker the taxonomy lists ("for now" included). Excludes vendored/build/audit dirs.
echo "-> grep incompleteness markers (seed for Phase 3)"
grep -riEn "${GREP_EXCLUDES[@]}" \
  "TODO|FIXME|XXX|HACK|STUB|WIP|TBD|PLACEHOLDER|@todo|NotImplementedError|unimplemented!?|todo!|panic!\(\"not|fix later|implement later|for now|stopgap|temporary (hack|fix|workaround)" \
  "$TARGET" 2>/dev/null > "$OUT/markers.txt" || true

# Suppressed diagnostics (taxonomy Category G): every suppression is a diagnostic
# someone chose to hide — institutionalized debt. Surface them all.
echo "-> grep suppressed diagnostics (Category G)"
grep -rEn "${GREP_EXCLUDES[@]}" \
  "# ?noqa|# ?type: ?ignore|@ts-ignore|@ts-expect-error|eslint-disable|#\[allow\(|#nosec|//nolint|# pylint: ?disable|# pragma: no cover" \
  "$TARGET" 2>/dev/null > "$OUT/suppressions.txt" || true

# Machine-readable counts for the ratchet (see references/audit-state-and-verify.md):
# /verify compares these against the previous run's state.json.
marker_count=$(wc -l < "$OUT/markers.txt" | tr -d ' ')
suppression_count=$(wc -l < "$OUT/suppressions.txt" | tr -d ' ')
{
  echo "marker_count=$marker_count"
  echo "suppression_count=$suppression_count"
} > "$OUT/counts.env"
echo "-> counts: markers=$marker_count suppressions=$suppression_count (audit/counts.env)"

# Git-history evidence (DT5): WIP-ish commits and churn hotspots — cheap signal
# for "recently rushed" code the agents should prioritize.
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "-> git history signals"
  git log --oneline -100 -i --grep 'wip\|temporary\|hack\|stopgap\|quick fix\|for now' > "$OUT/git_wip_commits.txt" 2>/dev/null || true
  git log --format= --name-only -200 2>/dev/null | grep -v '^$' | sort | uniq -c | sort -rn | head -25 > "$OUT/git_churn.txt" || true
fi

have gitleaks && { echo "-> gitleaks (secrets)"; gitleaks detect --source "$TARGET" --report-path "$OUT/secrets.json" --no-banner 2>/dev/null || true; } || miss gitleaks "https://github.com/gitleaks/gitleaks"

echo
echo "==> Done. Raw evidence in $OUT/."
echo "    These are CANDIDATES. Next: agents run Phase 3 (incomplete-logic taxonomy),"
echo "    security, performance, architecture, and journey review by READING (and where"
echo "    safe, RUNNING) the code — tools cannot find stubs, fake implementations,"
echo "    logic-level vulns, or broken documented workflows."
echo "    Do NOT delete on tool output alone. See references/safe-deletion-workflow.md."

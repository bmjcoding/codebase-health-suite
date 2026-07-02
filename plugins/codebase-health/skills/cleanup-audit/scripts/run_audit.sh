#!/usr/bin/env bash
# Phase 1 deterministic evidence collector — language-agnostic.
# Auto-detects the stack and runs the matching tool pack, writing raw output
# into ./audit/ for the agent to triage. Treats nothing as a verdict.
#
# Usage:   scripts/run_audit.sh [TARGET_DIR]
# Example: scripts/run_audit.sh src/
#
# Tools auto-skip if not installed (install hint printed). See
# references/cross-language-tooling.md for the full per-language pack.
set -uo pipefail

TARGET="${1:-.}"
OUT="audit"
mkdir -p "$OUT"
echo "==> Cleanup audit — target: $TARGET  output: $OUT/"

have() { command -v "$1" >/dev/null 2>&1; }
miss() { echo "    [skip] $1 not installed — $2"; }
run()  { echo "==> $1"; shift; "$@" || true; }

detected=""
detect() { [ -e "$1" ] && return 0 || return 1; }
detect pyproject.toml || detect setup.cfg || detect setup.py && detected="$detected python"
detect package.json && detected="$detected node"
detect Cargo.toml && detected="$detected rust"
detect go.mod && detected="$detected go"
[ -z "$detected" ] && detected="unknown"
echo "==> Detected stack:$detected"

# ---------------- Python ----------------
if [[ "$detected" == *python* ]]; then
  echo "== Python pack =="
  # vulture is the primary dead-code finder (covers far more than ruff's unused-import/local rules).
  have vulture  && { echo "-> vulture";  vulture "$TARGET" --min-confidence 60 > "$OUT/py_vulture.txt"  2>&1 || true; } || miss vulture  "pip install vulture"
  # ruff: unused imports/locals/redefs (F) + McCabe complexity (C901) — replaces radon, no extra dep.
  have ruff     && { echo "-> ruff (F + C901 complexity)"; ruff check "$TARGET" --select F401,F811,F841,F,C901 --output-format concise > "$OUT/py_ruff.txt" 2>&1 || true; } || miss ruff "pip install ruff"
  have deptry   && { echo "-> deptry";   deptry .                               > "$OUT/py_deptry.txt"   2>&1 || true; } || miss deptry   "pip install deptry"
  have bandit   && { echo "-> bandit";   bandit -r "$TARGET" -q                 > "$OUT/py_bandit.txt"   2>&1 || true; } || miss bandit   "pip install bandit"
  # Optional, only if your internal index carries them:
  have deadcode && { echo "-> deadcode (optional cross-check)"; deadcode "$TARGET" > "$OUT/py_deadcode.txt" 2>&1 || true; }
  have radon    && { echo "-> radon (optional)";                radon cc "$TARGET" -nc -s > "$OUT/py_radon.txt" 2>&1 || true; }
fi

# ---------------- TypeScript / JS ----------------
if [[ "$detected" == *node* ]]; then
  echo "== TS/JS pack =="
  have knip     && { echo "-> knip";     knip --no-exit-code --reporter json    > "$OUT/ts_knip.json"   2>&1 || true; } || miss knip     "npm i -D knip"
  have ts-prune && { echo "-> ts-prune"; ts-prune                               > "$OUT/ts_prune.txt"   2>&1 || true; } || miss ts-prune "npm i -D ts-prune"
  have depcheck && { echo "-> depcheck"; depcheck                               > "$OUT/ts_depcheck.txt" 2>&1 || true; } || miss depcheck "npm i -D depcheck"
fi

# ---------------- Rust ----------------
if [[ "$detected" == *rust* ]]; then
  echo "== Rust pack =="
  have cargo && { echo "-> cargo build (dead_code/unused warnings)"; cargo build 2> "$OUT/rust_warnings.txt" || true; }
  have cargo-machete && { echo "-> cargo machete"; cargo machete > "$OUT/rust_machete.txt" 2>&1 || true; } || miss cargo-machete "cargo install cargo-machete"
  have cargo && cargo +nightly udeps --version >/dev/null 2>&1 && { echo "-> cargo udeps"; cargo +nightly udeps > "$OUT/rust_udeps.txt" 2>&1 || true; } || miss "cargo-udeps" "cargo install cargo-udeps (nightly)"
  have cargo && { echo "-> clippy"; cargo clippy 2> "$OUT/rust_clippy.txt" || true; }
fi

# ---------------- Go ----------------
if [[ "$detected" == *go* ]]; then
  echo "== Go pack =="
  have deadcode    && { echo "-> deadcode";    deadcode ./...    > "$OUT/go_deadcode.txt"    2>&1 || true; } || miss deadcode    "go install golang.org/x/tools/cmd/deadcode@latest"
  have staticcheck && { echo "-> staticcheck"; staticcheck ./... > "$OUT/go_staticcheck.txt" 2>&1 || true; } || miss staticcheck "go install honnef.co/go/tools/cmd/staticcheck@latest"
  have go          && { echo "-> go vet";      go vet ./...      > "$OUT/go_vet.txt"         2>&1 || true; }
fi

# ---------------- Cross-language: markers + secrets ----------------
echo "== Cross-language =="
echo "-> grep incompleteness markers (seed for Phase 3)"
grep -rEn "TODO|FIXME|XXX|HACK|STUB|NotImplementedError|unimplemented!|todo!|panic!\(\"not|fix later|implement later" \
  "$TARGET" 2>/dev/null > "$OUT/markers.txt" || true
have gitleaks && { echo "-> gitleaks (secrets)"; gitleaks detect --no-banner -r "$OUT/secrets.json" 2>/dev/null || true; } || miss gitleaks "https://github.com/gitleaks/gitleaks"

echo
echo "==> Done. Raw evidence in $OUT/."
echo "    These are CANDIDATES. Next: agents run Phase 3 (incomplete-logic taxonomy),"
echo "    security, and performance review by READING the code — tools cannot find"
echo "    stubs, fake implementations, logic-level vulns, or N+1 patterns."
echo "    Do NOT delete on tool output alone. See references/safe-deletion-workflow.md."

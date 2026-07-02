# Changelog

## 1.3.0 — the closed-loop release

Driven by a real-world escape: a first audit's findings were "addressed," yet
manual documentation work later surfaced missed stubs, TODOs, and perf debt.
Root cause: the suite was a one-shot detector — no coverage accounting, no fix
verification, no journey dimension, no prevention. Full gap register with
acceptance criteria: `docs/GAPS_SPEC.md`.

- **`/verify` — fix verification (the back half of the loop).** Findings get stable
  fingerprints (`path:symbol:slug`; category is metadata) persisted in `audit/state.json`
  (schema-versioned, corrupt→first-run). `/verify` re-judges each: OPEN / PARTIAL /
  FIXED / REGRESSED / STALE — FIXED requires evidence (`verified_by`), and
  "looks fixed, no test" is PARTIAL by definition. Debt ratchet on
  marker/suppression counts. New reference: `audit-state-and-verify.md`.
- **Coverage ledger + loop-until-dry.** Every agent reports files examined vs
  skipped; `/audit` diffs against a `git ls-files` inventory and re-dispatches
  over the remainder until dry. Mandatory **Not covered** report section —
  "clean" and "unread" are never conflated. Sharding guidance for large repos.
- **New `journey-walker` agent (the sixth).** Docs/README/examples are treated as
  the spec: every documented workflow traced (and where safe, executed)
  entry→outcome; docs-vs-API drift. Broken quickstart = HIGH by default.
- **Dynamic evidence.** Coverage-report ingestion in all four tool packs
  (uncovered branches = incomplete-logic priority); `performance-analyzer` is
  measure-first (HIGH requires a number); `incomplete-logic-detector` gets Bash
  to *execute* reachability probes.
- **Adversarial verification of HIGH+** findings from every agent (was: only
  incomplete-logic), with downgrade-not-drop semantics.
- **Prevention between audits.** Warn-only `check_new_debt.sh` (+ PostToolUse
  hook wiring) flags newly introduced markers/suppressions in changed lines;
  `--strict` available as an opt-in CI gate. Patterns shared with the audit via
  `debt_patterns.sh` — detector and hook cannot drift.
- **Detection blind spots closed.** Marker grep now case-insensitive and covers
  the full taxonomy list (incl. "for now", WIP, TBD, PLACEHOLDER); vendored/build/
  audit dirs excluded (no more run-N poisoning run-N+1); new suppression scan
  (noqa/ts-ignore/allow/nosec/nolint → taxonomy **Category G**); per-language
  incomplete-logic idiom table (TS/Rust/Go); git-history signals (WIP commits,
  churn hotspots).
- **Mechanical fixes.** Monorepo-safe stack detection (manifests in TARGET);
  knip stderr no longer corrupts its JSON; gitleaks scans the target; renderer
  pills now render for the `### [SEVERITY]` finding format (with a
  false-positive guard) and pipe-in-prose can't be misparsed as a table; one
  severity rubric (`severity-rubric.md`) + confirmation gates for every agent;
  fingerprint-based dedup across agents; `$ARGUMENTS`/`argument-hint` wired in
  all commands.
- **Loop safety invariants** (`loop-safety.md`): detection never mutates; hooks
  warn, never block; broken state degrades to less action; silent truncation is
  a defect. A flawed loop can cost wrong reports, never damaged code.
- **Ground truth.** Planted-defect corpus (`test-fixtures/planted/` +
  `EXPECTED_FINDINGS.yaml`: every category, exclusion traps, a must-not-flag
  dynamic-dispatch decoy, a broken documented journey) and `scripts/self_test.sh`
  (25 assertions) for the deterministic layer. **Miss-to-fixture rule:** every
  real-world escape is planted red before its detection fix lands.
- Spec items now carry `Status` + fingerprint; new `docs/FIX_LOG.md` discipline
  mirrors `DELETION_LOG.md` for fixes.
- **Hardened by adversarial review before release.** Three independent
  author-blind agents audited the redesign; everything they found was fixed with
  a red-first regression fixture (self-test: 25 → 38 assertions). Highlights:
  the prevention hook now emits `hookSpecificOutput.additionalContext` JSON
  (plain stdout never reaches the model) and scans untracked files whole (a
  brand-new file has no diff); an unresolvable base ref is loud and fails
  `--strict` instead of silently passing; marker regexes are word-boundary
  anchored (on_swipe/HACKATHON/XXXL/stubborn no longer count as debt) with
  precision fixtures; the answer-key manifest moved out of the scanned corpus
  (assertions were passing off the manifest, not the plants); fingerprints are
  `path:symbol:slug` with category as metadata (five markers on one function are
  five findings, not one; cross-agent dedup actually works); the ratchet only
  compares same-target runs against the last audit baseline; FIXED-via-removal
  requires a FIX_LOG/DELETION_LOG entry naming the finding (a bare deletion
  commit is STALE, not FIXED); findings a re-audit fails to re-detect stay OPEN;
  renderer table cells keep `a | b` code spans intact and single-pipe prose
  stays prose; excluded-dir collisions (a real `audit/`/`build/` source dir) are
  recorded for Not-covered instead of vanishing. Full register:
  `docs/GAPS_SPEC.md` → Closure status.

## 1.2.0
- **One command, end to end: `/audit`.** Detects the stack, runs the deterministic pass, dispatches all five agents in parallel, and produces three artifacts:
  - `audit/HEALTH_REPORT.md` — every finding (`file:line` · severity · evidence · fix), with a consolidated HIGH-and-above table.
  - `audit/SPEC.md` — the findings turned into an implementation-ready, SAFE-first wave plan; every item carries a regression-test seam.
  - `audit/HEALTH_REPORT.html` — a self-contained visual render for human review.
- **New `scripts/render_report.py`** — pure-stdlib markdown→HTML renderer. No pip, no CDN; safe in offline/locked-down environments. Severity words auto-render as colored pills; sticky TOC sidebar; print styles. Optionally renders `SPEC.html` too.
- **New reference `spec-format.md`** — the findings→spec template: wave ordering by reversibility, one revertable change per item, and a mandatory test seam (a missing seam becomes an architecture finding rather than an untestable patch).
- `--no-html` and `--spec-only` flags on `/audit`.

## 1.1.0
- **Strictness layer added** (for codebases that pass lint/types but still feel off):
  - New `architecture-reviewer` agent — shallow modules, leaky seams, speculative abstractions, pure-functions-extracted-for-testability.
  - New `/architecture` and `/diagnose-bug` commands.
  - New references: `architecture-and-strictness.md` (deep-module vocabulary, deletion test, seam discipline) and `feedback-loop-diagnosis.md` (red-capable loop before hypothesizing).
  - `dead-code-cleanup` now applies the deletion test (catches shallow pass-throughs that have callers but earn nothing).
  - `incomplete-logic-detector` now requires confirmed reachability before grading HIGH.
  - `/health-audit` runs five agents and cross-links no-seam bugs to architecture findings.
- Architecture + diagnosis layers adapt Matt Pocock's engineering skills (mattpocock/skills, MIT).

## 1.0.0
- Initial release.
- Commands: `/health-audit`, `/dead-code`, `/incomplete-logic`.
- Agents: `dead-code-cleanup`, `incomplete-logic-detector`, `security-auditor`, `performance-analyzer`.
- Skill: `cleanup-audit` with incomplete-logic taxonomy, safe-deletion workflow, and cross-language tooling references.
- Language packs: Python, TypeScript/JS, Rust, Go (auto-detected).

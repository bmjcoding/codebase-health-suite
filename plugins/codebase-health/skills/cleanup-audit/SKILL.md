---
name: cleanup-audit
description: "Audit and clean up any large codebase: find dead/unused code, deprecated and redundant functions, messy historical comments and docstrings, AND partially-implemented logic (stubs, placeholders, fake implementations, silent no-ops). Use when cleaning up a codebase, finding unused/deprecated code, detecting incomplete logic, reducing redundancy, or safely deleting dead code. Language-agnostic methodology with per-language tool packs (Python, TypeScript, Rust, Go). Pairs deterministic tools with LLM judgment for what tools cannot catch."
license: MIT
metadata:
  version: '1.0'
---

# Cleanup Audit

Language-agnostic methodology for cleaning up large codebases. Used directly or invoked by the `codebase-health` plugin's commands and agents.

## When to Use This Skill

Cleaning up any codebase that has grown over time. Covers four needs no single off-the-shelf tool handles together:

1. **Dead / unused code** — modules, functions, classes, exports never referenced.
2. **Deprecated & redundant** — superseded code, duplicate implementations of the same logic.
3. **Doc/comment hygiene** — stale docstrings/comments, historical "we used to..." notes, correction trails.
4. **Incomplete logic** (the hard one) — stubs, placeholders, fake implementations, silent no-ops, `NotImplementedError`, unhandled cases. Deterministic tools cannot find these; this requires LLM judgment.

## Core Principle

**Tools find evidence. The agent makes the judgment.** Never delete or "complete" anything on tool output alone — especially in a library/SDK, where the public API surface means nothing internal imports a symbol yet consumers still depend on it.

## Workflow

Four detection phases (cheap/deterministic first, then LLM judgment), then safe action. Never mix detection with deletion in the same pass.

### Phase 0 — Orient
Identify the language(s) + package manager, the public API surface (exports/`__all__`/`pub`/documented API), entry points (console scripts, `bin`, plugin registrations), and dynamic-dispatch points (registries, `getattr`/reflection, decorators that register). Record these as **DANGER zones** — tools flag them "unused" but they are NOT safe to delete.

### Phase 1 — Deterministic evidence (run in parallel)
Run `scripts/run_audit.sh <package_dir>` — it auto-detects the language and runs the matching tool pack (see `references/cross-language-tooling.md`), writing raw output into `audit/`. Treat everything as **candidates**, not verdicts. Python: vulture, ruff (incl. `C901` complexity), deptry, bandit (deadcode/radon optional). TS: knip, ts-prune, depcheck. Rust: cargo udeps, cargo machete, clippy. Go: deadcode, staticcheck.

### Phase 2 — Redundancy & deprecation
Find near-duplicate functions (same logic, different names — common as code accretes). Flag deprecated-but-still-exported symbols (`@deprecated`, `DeprecationWarning`, "legacy"/"use X instead" docs).

### Phase 3 — Incomplete-logic detection (LLM judgment — the key phase)
The piece off-the-shelf tools miss. Read `references/incomplete-logic-taxonomy.md`, then scan (prioritize public API + security/data paths + recently AI-generated code) for each pattern. Per finding: `file:line` · category · severity · evidence · suggested fix. Report only — do not auto-fix.

### Phase 3.5 — Architecture & strictness (the "feels clean but isn't" layer)
The phase for skeptics. A codebase can pass strict types + lint with zero dead code and still be **shallow**. Read `references/architecture-and-strictness.md` and apply: the **deletion test** (does removing this concentrate complexity or just move it?), **"the interface is the test surface"** (flag pure functions extracted only for testability where bugs hide in how they're called), **one-adapter-is-hypothetical** seam discipline, and the shallow-module scan. Report shape findings as before/after of the *interface* with **Strong/Worth-exploring/Speculative** strength. Where a confirmed bug has no correct test seam, that absence is itself an architecture finding. (Vocabulary adapted from Matt Pocock's codebase-design skill, MIT.)

### Phase 4 — Doc & comment hygiene
Flag docstrings/comments that contradict current code, historical artifacts ("previously...", old-ticket TODOs), commented-out blocks, correction trails. Propose replacements; apply only after review.

### Phase 5 — Safe action (only after report reviewed)
Follow `references/safe-deletion-workflow.md`: grade SAFE/CAUTION/DANGER, ensure a green baseline, delete small batches by category (SAFE first), run the full test+build between batches, keep `docs/DELETION_LOG.md`. Public-API symbols go through a deprecation cycle, never a direct delete.

## Output
`audit/CLEANUP_REPORT.md` (or `HEALTH_REPORT.md` when run via the plugin) with sections: Dead Code, Redundancy/Deprecated, Incomplete Logic, Doc Hygiene, and a prioritized SAFE-first action plan. Cite `file:line` for every finding.

When the end-to-end `/audit` command drives this skill, also produce:
- `audit/SPEC.md` — the findings turned into an implementation plan. Read `references/spec-format.md`: SAFE-first waves, one revertable change per item, and a mandatory regression-test seam (a missing seam is itself an architecture finding, not an excuse for an untestable patch).
- `audit/HEALTH_REPORT.html` — a self-contained visual view via `scripts/render_report.py` (pure stdlib; no pip, no CDN — safe offline). Reading HTML beats reading markdown for human review.

## Reference files
- `references/incomplete-logic-taxonomy.md` — the Phase 3 detection catalog (language-agnostic).
- `references/architecture-and-strictness.md` — Phase 3.5 deep-module vocabulary + deletion test + seam discipline (Pocock-adapted, MIT).
- `references/feedback-loop-diagnosis.md` — turning a suspected bug into a verified, regression-tested fix (Pocock-adapted, MIT).
- `references/safe-deletion-workflow.md` — Phase 5 grading + DELETION_LOG discipline.
- `references/cross-language-tooling.md` — per-language tool packs (Python/TS/Rust/Go) + notes on porting trade-offs.
- `references/spec-format.md` — the findings→implementation-spec template used by `/audit` to generate `SPEC.md`.

## Scripts
- `scripts/run_audit.sh` — auto-detects language and runs the matching deterministic tool pack.
- `scripts/render_report.py` — renders a report markdown into a self-contained, offline-safe HTML view (`python render_report.py audit/HEALTH_REPORT.md -o audit/HEALTH_REPORT.html`).

## Extending to a new language
Add the deterministic tool pack to `references/cross-language-tooling.md` and a detection branch in `scripts/run_audit.sh`. Phases 3–5 (incomplete logic, doc hygiene, safe deletion) are prompt-driven and need no changes — they work the same in every language.

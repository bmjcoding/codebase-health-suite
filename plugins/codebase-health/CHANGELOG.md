# Changelog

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

---
description: Run a full codebase health audit — dead code, redundancy, doc hygiene, incomplete logic, security, performance, architecture, and documented journeys — and produce a prioritized report with measured coverage.
argument-hint: "[subdir] [--focus <area>]"
---

# /health-audit

Run a comprehensive, read-only health audit of the current codebase and produce
`audit/HEALTH_REPORT.md`. Detection only — never delete or modify code in this
command. (For the full pipeline including `SPEC.md`, `state.json`, and the HTML
render, use `/audit`; this command is the report-only subset.)

Parse `$ARGUMENTS`: an optional subdir narrows scope; `--focus <area>` runs a
subset of agents.

## Steps

1. **Detect the stack.** Identify language(s) and package manager from manifests
   (`pyproject.toml`/`setup.cfg`, `package.json`, `Cargo.toml`, `go.mod`) — in the
   target directory for monorepos. Load the matching tool pack from the
   `cleanup-audit` skill's `references/cross-language-tooling.md`.
2. **Orient.** Map the public API surface, entry points, and dynamic-dispatch
   points. Record these as DANGER zones (tools will falsely flag them as unused).
3. **Run the deterministic pass** via the `cleanup-audit` skill (Phase 1) to
   collect raw evidence into `audit/` — including marker/suppression greps and
   git-history signals.
4. **Build the coverage inventory** (`git ls-files` minus vendored paths) — the
   denominator for what "audited" means.
5. **Dispatch the six specialist agents in parallel:**
   - `dead-code-cleanup` — dead/unused/redundant code + doc hygiene (incl. the deletion test for shallow pass-throughs).
   - `incomplete-logic-detector` — stubs, placeholders, fake implementations, silent no-ops (HIGH only when confirmed reachable).
   - `security-auditor` — vulnerabilities, unsafe patterns, secret handling.
   - `performance-analyzer` — hot paths, complexity, allocation/IO issues — measured where possible.
   - `architecture-reviewer` — shape: shallow modules, leaky seams, speculative abstractions, extracted-for-testability.
   - `journey-walker` — documented user journeys traced end to end; docs-vs-API drift.

   Each agent returns a **coverage ledger** (files examined / skipped). Diff the
   union against the inventory and re-dispatch over the remainder until empty or
   two consecutive rounds find nothing new.
6. **Consolidate** all findings into `audit/HEALTH_REPORT.md` with sections per
   agent, each finding tagged `file:line` · severity (per the skill's
   `references/severity-rubric.md`) · evidence · suggested fix, deduped by
   fingerprint where two agents flag the same symbol. Include the mandatory
   **Not covered** section. Cross-link: where a confirmed bug has no correct test
   seam, note it in BOTH the correctness and architecture sections. End with a
   prioritized, SAFE-first action plan. For confirmed HIGH correctness bugs,
   recommend `/diagnose-bug` to verify + lock down with a regression test before
   fixing — and `/verify` after fixes land to grade closure.

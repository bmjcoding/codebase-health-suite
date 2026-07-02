---
description: One command, end to end — run all five specialist agents, write the health-findings markdown, derive an implementation spec, and render an offline HTML view for human review.
---

# /audit

The single entry point. Runs the **entire** Codebase Health Suite end to end and produces three artifacts in `audit/`:

| Artifact | Purpose | Audience |
| --- | --- | --- |
| `audit/HEALTH_REPORT.md` | Every finding — dead code, incomplete logic, security, performance, architecture — tagged `file:line` · severity · evidence · fix. | The source of truth. |
| `audit/SPEC.md` | The findings turned into an implementation-ready, wave-organized plan: each item has a fix and a regression-test seam. | Whoever knocks out the findings (human or agent). |
| `audit/HEALTH_REPORT.html` | A self-contained, offline-safe visual render of the markdown (Pocock `improve-codebase-architecture` style — severity pills, sticky TOC). | The human reviewer. Reading HTML beats reading markdown. |

Detection only. This command **never** deletes or edits product code. The only files it writes are under `audit/`.

## Steps

### 1. Detect the stack
Identify language(s) and package manager from manifests (`pyproject.toml`/`setup.cfg`, `package.json`, `Cargo.toml`, `go.mod`). Load the matching tool pack from the `cleanup-audit` skill → `references/cross-language-tooling.md`. Remember: tools that aren't in a locked-down internal index are **optional** — `radon`/`deadcode` are never hard requirements; fall back to `ruff --select C901` and `vulture`.

### 2. Orient (DANGER zones)
Map the public API surface, entry points, plugin registries, and dynamic-dispatch points before running anything. Record them as DANGER zones so the deterministic tools' false-positives on "unused" public symbols are caught, not trusted.

### 3. Deterministic pass
Run `scripts/run_audit.sh` (auto-detects language) from the `cleanup-audit` skill to collect raw evidence into `audit/`. This is signal-gathering, not the verdict.

### 4. Dispatch all five specialist agents in parallel
- `dead-code-cleanup` — dead/unused/redundant code + doc hygiene. Apply the **deletion test**: does removing it concentrate complexity or just move it? Caller-count alone is not enough.
- `incomplete-logic-detector` — stubs, placeholders, fake implementations, silent no-ops. HIGH **only** when confirmed reachable.
- `security-auditor` — vulnerabilities, unsafe patterns (`verify=False`, SSRF via env-driven URLs), secret handling.
- `performance-analyzer` — hot paths, complexity, repeated per-request construction, redundant cold-start work.
- `architecture-reviewer` — shape: shallow modules, leaky seams, speculative abstractions, extracted-for-testability. This is the strictness layer for code that passes lint + types but still feels off. Adopt the vocabulary in `references/architecture-and-strictness.md` exactly.

### 5. Consolidate → `audit/HEALTH_REPORT.md`
Merge every finding into one report:
- One section per agent. Each finding: `file:line` · severity (CRITICAL/HIGH/MED/LOW) · evidence · suggested fix.
- A **consolidated HIGH-and-above table** at the top so the reviewer sees the worst first.
- **Cross-link** correctness and architecture: where a confirmed bug has no correct test seam, record it in BOTH sections.
- Architecture findings carry a strength label — **Strong / Worth exploring / Speculative** — alongside severity.

### 6. Derive → `audit/SPEC.md`
Read `references/spec-format.md` and turn the report into an implementation spec. Group work into SAFE-first waves, give each item a concrete fix and a regression-test seam, and order so nothing breaks a later wave. This is the document an engineer (or a coding agent) executes against. For confirmed HIGH correctness bugs, point the spec item at `/diagnose-bug` to lock the bug with a red test before the fix.

### 7. Render → `audit/HEALTH_REPORT.html`
Run the renderer (pure stdlib, no pip, no CDN — safe in offline/locked-down environments):

```bash
python "$CLAUDE_PLUGIN_ROOT/skills/cleanup-audit/scripts/render_report.py" \
  audit/HEALTH_REPORT.md -o audit/HEALTH_REPORT.html --title "Codebase Health Report"
```

Optionally also render the spec:

```bash
python "$CLAUDE_PLUGIN_ROOT/skills/cleanup-audit/scripts/render_report.py" \
  audit/SPEC.md -o audit/SPEC.html --title "Implementation Spec"
```

### 8. Hand off
Tell the user the three paths and a one-line summary: count of findings by severity and the single most important thing to fix first. Open `audit/HEALTH_REPORT.html` for review.

## Scope & flags
- Narrow to a subdir or `--focus <area>` (e.g. `--focus security`) to run a subset of agents.
- `--no-html` to skip the render step. `--spec-only` to regenerate just `SPEC.md` from an existing report.

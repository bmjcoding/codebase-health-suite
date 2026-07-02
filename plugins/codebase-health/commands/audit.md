---
description: One command, end to end — run all six specialist agents to measured full coverage, adversarially verify HIGH+ findings, write the report + implementation spec + state file, and render an offline HTML view.
argument-hint: "[subdir] [--focus <area>] [--no-html] [--spec-only]"
---

# /audit

The single entry point. Runs the **entire** Codebase Health Suite end to end and
produces four artifacts in `audit/`:

| Artifact | Purpose | Audience |
| --- | --- | --- |
| `audit/HEALTH_REPORT.md` | Every finding — dead code, incomplete logic, security, performance, architecture, journeys — tagged `file:line` · severity · evidence · fix, plus the **Not covered** section. | The source of truth. |
| `audit/SPEC.md` | The findings turned into an implementation-ready, wave-organized plan: each item has a fix, a regression-test seam, a Status field, and a fingerprint. | Whoever knocks out the findings (human or agent). |
| `audit/state.json` | Fingerprinted findings + run history + ratchet counts (see `references/audit-state-and-verify.md`). What makes the next `/verify` and `/audit` diffable against this one. | The loop. |
| `audit/HEALTH_REPORT.html` | Self-contained, offline-safe visual render (severity pills, sticky TOC). | The human reviewer. |

Detection only. This command **never** deletes or edits product code. The only
files it writes are under `audit/`.

Parse `$ARGUMENTS` before starting: an optional subdir narrows scope; `--focus
<area>` (e.g. `--focus security`) runs a subset of agents; `--no-html` skips the
render; `--spec-only` regenerates just `SPEC.md` from an existing report.

## Steps

### 1. Detect the stack
Identify language(s) and package manager from manifests (`pyproject.toml`/`setup.cfg`,
`package.json`, `Cargo.toml`, `go.mod`) — in the target directory for monorepos.
Load the matching tool pack from the `cleanup-audit` skill →
`references/cross-language-tooling.md`. Tools not in a locked-down internal index
are **optional**; fall back per that reference.

### 2. Orient (DANGER zones + priorities)
Map the public API surface, entry points, plugin registries, and dynamic-dispatch
points before running anything — DANGER zones where deterministic "unused" flags
are false positives. Read `audit/git_wip_commits.txt` and `git_churn.txt` (from
step 3) as priority hints: rushed and high-churn code first.

### 3. Deterministic pass
Run the skill's `scripts/run_audit.sh <target>` to collect raw evidence into
`audit/`: tool packs, marker + suppression greps, `counts.env` (ratchet input),
git-history signals, and any existing coverage report. Signal-gathering, not the
verdict. If a coverage data file exists it's ingested — uncovered public-API
branches are priority targets for the incomplete-logic agent.

### 4. Build the coverage inventory
`git ls-files` (or a filesystem walk if not a git repo), minus vendored/generated
paths. This is the denominator for the coverage ledger — "audited the codebase"
means *this list*, not "the files the agents happened to open."

### 5. Dispatch all six specialist agents in parallel
- `dead-code-cleanup` — dead/unused/redundant code + doc hygiene + the deletion test.
- `incomplete-logic-detector` — stubs, placeholders, fake implementations, silent
  no-ops. Feed it the suppressions file and coverage gaps as priority input.
- `security-auditor` — vulnerabilities, unsafe patterns, secret handling.
- `performance-analyzer` — hot paths, complexity, redundant work — **measured**,
  not just pattern-matched.
- `architecture-reviewer` — shallow modules, leaky seams, speculative abstractions;
  vocabulary from `references/architecture-and-strictness.md` exactly.
- `journey-walker` — documented user journeys traced (and where safe, executed)
  end to end; docs-vs-API drift.

**Every agent must return a coverage ledger**: the files (journeys, for
journey-walker) it examined, and what it skipped. On a large codebase (≳2K files),
shard: dispatch multiple instances of the same agent over per-directory slices
rather than trusting one context to hold everything.

### 6. Loop until dry (the completeness loop)
Diff the union of the agents' ledgers against the step-4 inventory. Files no
agent examined → re-dispatch agents scoped to exactly that remainder. Repeat
until the remainder is empty **or** two consecutive rounds produce zero new
findings. Whatever is still unexamined goes in the report's **Not covered**
section verbatim — never silently truncate. "Clean" and "unread" must be
distinguishable to the reader.

### 7. Adversarial verification of HIGH+ (all agents, not just IL)
Every HIGH/CRITICAL finding from any agent gets an independent check before the
consolidated table: a fresh agent (or a second pass with an explicit
refute-this mandate) attempts to show the finding is wrong, unreachable, or
intentional. Findings that fail verification are downgraded to MED
needs-verification, per `references/severity-rubric.md` — never silently dropped.

### 8. Consolidate → `audit/HEALTH_REPORT.md` + `audit/state.json`
- Compute each finding's **fingerprint** (`references/audit-state-and-verify.md`)
  and **dedup on it**: two agents flagging the same category:path:symbol become
  ONE finding with both lenses in evidence.
- One section per agent; each finding: `file:line` · severity (per
  `references/severity-rubric.md` — one scale, no per-agent inventions) ·
  evidence · suggested fix.
- **Consolidated HIGH-and-above table** at the top (verified findings only).
- **Not covered** section (mandatory, even if "none").
- **Cross-link** correctness ↔ architecture: a confirmed bug with no correct test
  seam appears in BOTH sections.
- Write/update `audit/state.json`: run entry (git SHA, counts from `counts.env`,
  severity tallies), every finding keyed by fingerprint with status OPEN (carry
  forward prior statuses — a finding previously FIXED that reappears becomes
  REGRESSED; respect WONTFIX). Corrupt/missing prior state → say so, treat as
  first run.

### 9. Derive → `audit/SPEC.md`
Per `references/spec-format.md`: SAFE-first waves, one revertable change per item,
regression-test seam per item, Status field, fingerprint carried from state.
For confirmed HIGH correctness bugs, point the item at `/diagnose-bug`.

### 10. Render → `audit/HEALTH_REPORT.html`
```bash
python "$CLAUDE_PLUGIN_ROOT/skills/cleanup-audit/scripts/render_report.py" \
  audit/HEALTH_REPORT.md -o audit/HEALTH_REPORT.html --title "Codebase Health Report"
```
Optionally also render `SPEC.md`. Skip under `--no-html`.

### 11. Hand off
Report to the user: findings by severity, the single most important fix, the
**coverage line** ("N of M files examined; K not covered"), and the artifact
paths. Then the loop: fixes land → run `/verify` — it grades every finding
OPEN/PARTIAL/FIXED/REGRESSED with evidence and runs the debt ratchet. An audit
whose findings are never verified is half a loop.

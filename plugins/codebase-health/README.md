# Codebase Health

A Claude Code plugin to audit and clean up any large codebase. Deterministic tools find the evidence; LLM agents make the judgment — including the things tools can't catch.

## What it does

| Area | How |
|---|---|
| Dead / unused / redundant code | `dead-code-cleanup` agent + per-language tool pack (vulture/knip/cargo-udeps/deadcode) |
| **Incomplete logic** (stubs, fake implementations, silent no-ops) | `incomplete-logic-detector` agent — LLM judgment, the piece off-the-shelf tools miss |
| Doc / comment hygiene | `dead-code-cleanup` agent (Phase 4) |
| Security vulnerabilities | `security-auditor` agent + bandit/semgrep/audit/gitleaks |
| Performance issues | `performance-analyzer` agent + complexity tools |
| **Architecture / shape** (shallow modules, leaky seams, over-abstraction, extracted-for-testability) | `architecture-reviewer` agent — the strictness layer for code that passes lint/types but still feels off |
| Verified bug fixing | `/diagnose-bug` — red-capable feedback loop before hypothesizing, regression test at a correct seam |
| Safe deletion | graded SAFE/CAUTION/DANGER workflow + deletion test + `DELETION_LOG.md` |
| End-to-end orchestration | `/audit` — one command → findings markdown + implementation spec + offline HTML view |

The architecture and diagnosis layers adapt Matt Pocock's engineering skills ([mattpocock/skills](https://github.com/mattpocock/skills), MIT) — deep-module vocabulary, the deletion test, "the interface is the test surface," and the feedback-loop-first bug discipline.

Language-agnostic methodology with tool packs for **Python, TypeScript/JS, Rust, and Go**. Adding a language only touches the tool pack — the incomplete-logic, doc-hygiene, and safe-deletion phases are prompt-driven and unchanged.

## Commands

- `/audit` — **the one command.** Runs everything end to end → `audit/HEALTH_REPORT.md` (findings) + `audit/SPEC.md` (implementation plan) + `audit/HEALTH_REPORT.html` (offline, self-contained visual view for human review).
- `/health-audit` — full audit (all five agents) → `audit/HEALTH_REPORT.md`
- `/dead-code` — find + safely remove dead/unused/redundant code
- `/incomplete-logic` — find partially-implemented logic only
- `/architecture` — review shape: shallow modules, leaky seams, over-abstraction
- `/diagnose-bug` — verify + fix a bug with a feedback loop and regression test

### One-command flow (`/audit`)

```
/audit  →  detect stack  →  deterministic pass  →  5 agents (parallel)
        →  audit/HEALTH_REPORT.md   (every finding, file:line · severity · fix)
        →  audit/SPEC.md            (SAFE-first waves, each with a regression-test seam)
        →  audit/HEALTH_REPORT.html (severity pills + sticky TOC; no pip, no CDN)
```

The HTML renderer (`scripts/render_report.py`) is pure stdlib — it runs in locked-down/offline environments with no internet and no internal package index. Reading HTML beats reading markdown for review.

## Install

```bash
# From a local checkout:
/plugin marketplace add /path/to/codebase-health-suite
/plugin install codebase-health@codebase-health-suite

# Or push codebase-health-suite/ to a git repo and:
/plugin marketplace add <your-org>/codebase-health-suite
```

Install the language tools you use (each auto-skips if absent), e.g. Python:
```bash
pip install vulture ruff deptry bandit   # deadcode/radon optional; ruff covers complexity (C901)
```

## Core principle

Tools find evidence; you make the judgment. Nothing is deleted on tool output alone — especially a library/SDK's public API, which tools falsely flag as "unused" because only external consumers reference it.

## Extending

Fork it. Add agents under `agents/`, commands under `commands/`, a new language tool pack in `skills/cleanup-audit/references/cross-language-tooling.md` + a branch in `scripts/run_audit.sh`. License: MIT.

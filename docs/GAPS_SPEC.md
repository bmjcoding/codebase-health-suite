# Gap Closure Spec — codebase-health 1.2.0 → 1.3.0

Register of every gap identified in the 2026-07-02 plugin audit. Each item has an
acceptance criterion that a reviewer can check without trusting the author.
Status is filled in only by verification (self-test output or independent review),
never by the implementer's assertion.

Severity of the meta-risk this spec addresses: the plugin was a one-shot detector —
no memory between runs, no coverage accounting within a run, no dynamic evidence,
no journey dimension, no prevention between audits.

## LC — Loop closure (fixes verified, not assumed)

| ID | Gap | Acceptance criterion |
|---|---|---|
| LC1 | No stable finding identity across runs | `references/audit-state-and-verify.md` defines fingerprint = `sha1(path:symbol:slug)` (no line numbers; category is metadata — revised in round 2 after the original `category:path:symbol` scheme collided on same-category defects and broke cross-agent dedup), schema-versioned `audit/state.json`; `/audit` writes it |
| LC2 | No fix-verification mode | New read-only `/verify` command grades each prior finding OPEN / FIXED / PARTIAL / REGRESSED / STALE with file:line or test evidence per verdict |
| LC3 | SPEC items have no completion tracking | `spec-format.md` per-item `Status` field + `docs/FIX_LOG.md` discipline (finding → commit → test) |
| LC4 | No ratchet | `state.json` persists marker/suppression counts; `/verify` and the prevention check compare against them |

## CV — Coverage / completeness within a run

| ID | Gap | Acceptance criterion |
|---|---|---|
| CV1 | No record of which files agents read | Every agent's output contract includes a files-examined ledger; `/audit` diffs it against `git ls-files` inventory |
| CV2 | Single pass, no loop-until-dry | `/audit` re-dispatches agents over the unexamined remainder until empty or two consecutive rounds add nothing new |
| CV3 | Report can't distinguish clean from unread | `HEALTH_REPORT.md` has a mandatory **Not covered** section (may be "none") |
| CV4 | No sharding for large codebases | `/audit` includes per-directory fan-out guidance keyed to repo size |
| CV5 | Only incomplete-logic findings require confirmation | All agents' HIGH+ findings pass an adversarial verification step before the consolidated table |

## DY — Dynamic evidence (code is executed, not only read)

| ID | Gap | Acceptance criterion |
|---|---|---|
| DY1 | No coverage-report ingestion | Coverage tools in `cross-language-tooling.md` all four packs + `run_audit.sh` ingests an existing coverage report if present |
| DY2 | Perf agent never measures | `performance-analyzer` has an explicit measure-first step (timing harness / profile) and must attach numbers to HIGH findings or downgrade |
| DY3 | IL detector can't run anything | `incomplete-logic-detector` tools include Bash; reachability confirmation may execute a test/REPL probe |
| DY4 | Examples never executed | journey-walker (JW1) executes runnable examples/quickstarts where feasible |

## JW — Journey dimension (docs as spec)

| ID | Gap | Acceptance criterion |
|---|---|---|
| JW1 | No agent walks documented user journeys | New `journey-walker` agent: takes README/docs/examples as the spec, traces each workflow entry→outcome, executes where safe |
| JW2 | docs/ never audited against API surface | journey-walker contract includes docs-vs-code drift findings |
| JW3 | Not wired into orchestration | `/audit` and `/health-audit` dispatch six agents; README/CHANGELOG updated |

## PR — Prevention between audits

| ID | Gap | Acceptance criterion |
|---|---|---|
| PR1 | New debt lands unchecked | `scripts/check_new_debt.sh`: given a diff range, flags newly *introduced* markers/suppressions; exit code signals but never mutates |
| PR2 | No hook wiring | Plugin `hooks/hooks.json` runs the check warn-only after Edit/Write; documented |
| PR3 | Loop-safety invariants implicit | `references/loop-safety.md`: detection/verify never mutate; hooks warn only; corrupt state degrades to first-run; every automated action idempotent + revertable |

## DT — Detection blind spots

| ID | Gap | Acceptance criterion |
|---|---|---|
| DT1 | Marker grep misses taxonomy's own markers | grep is case-insensitive, word-boundary anchored, and covers TODO/FIXME/XXX/HACK/STUB/WIP/TBD/PLACEHOLDER/@todo/"for now"/"fix later"/"implement later"/"temporary hack·fix·workaround·solution·implementation"/stopgap/unimplemented — fixture-verified. (Bare "temporary" is deliberately excluded: "temporary file/directory" makes it precision-hostile; the phrase forms cover the debt sense.) |
| DT2 | No path exclusions; audit/ self-poisoning on run 2 | node_modules/.venv/vendor/dist/build/.git/audit excluded — fixture-verified |
| DT3 | Suppressions invisible | `run_audit.sh` scans noqa / type: ignore / ts-ignore / ts-expect-error / eslint-disable / allow(...) / #nosec / nolint → `audit/suppressions.txt` — fixture-verified |
| DT4 | Taxonomy Python-only; no suppression category | Category G (suppressed diagnostics) + TS/Rust/Go example rows for categories A–F |
| DT5 | Git history unused | `run_audit.sh` emits WIP-ish commit messages + top-churn files; Phase 0 orient references them |
| DT6 | Coverage gaps not findings | Uncovered public-API branches feed IL agent priority (via DY1 output) |

## MX — Mechanical bugs in the suite itself

| ID | Gap | Acceptance criterion |
|---|---|---|
| MX1 | Stack detected in cwd, tools run on TARGET | Detection reads manifests under TARGET (fallback cwd); explicit if/elif, no `\|\| &&` chain — fixture-verified in a monorepo layout |
| MX2 | knip stderr corrupts JSON | stderr split to `.err` file — verified by test |
| MX3 | gitleaks ignores TARGET | gitleaks invoked against TARGET path |
| MX4 | Dead `run()` helper | Removed |
| MX5 | Redundant ruff select | `--select F,C901` |
| MX6 | Renderer pills only in tables; wrong annotation; pipe-paragraph misparse | Pills render for `### [SEVERITY] title` headings; `parse()` annotated `-> tuple[str, str]`; table detection requires separator row — verified by renderer test |
| MX7 | Command flags are prose, not wired | Every command has `argument-hint` frontmatter and references `$ARGUMENTS` |
| MX8 | Three severity scales | One rubric (CRITICAL/HIGH/MED/LOW + arch strength labels) defined once in `references/severity-rubric.md`; all agents/commands cite it |
| MX9 | Cross-agent duplicates inflate counts | Consolidation step dedups by fingerprint; merged finding keeps both lenses |

## MV — Meta-verification (how this spec itself is checked)

| ID | Gap | Acceptance criterion |
|---|---|---|
| MV1 | No ground truth to measure detection against | `test-fixtures/planted/` mini-package with ≥1 instance per taxonomy category A–G, dead code, a must-NOT-flag dynamic-dispatch trap, broken documented journey, perf defect, suppressions, fake secret; `EXPECTED_FINDINGS.yaml` manifest |
| MV2 | Deterministic layer untested | `scripts/self_test.sh` runs run_audit.sh + render_report.py against fixtures; asserts marker/suppression recall, exclusion behavior, monorepo detection, renderer pills; exits non-zero on any miss |
| MV3 | Misses recur | Documented rule: every real-world miss is planted into the corpus (red) before the gap is fixed (green) |
| MV4 | Self-review grades itself | This spec is verified by independent author-blind review, evidence per ID, before 1.3.0 is tagged |

## Closure status (written from verification evidence only)

**Round 1 (2026-07-02):** three independent author-blind agents (closure auditor,
adversarial new-gap hunter, consistency checker) reviewed the implementation.
Closure verdicts: 26 VERIFIED, 8 PARTIAL (LC4, DY1, DT1, DT4, MX2, MX8, MV1, MV4),
0 MISSING. The adversarial pass additionally found 9 loop-affecting defects the
acceptance criteria hadn't anticipated — most seriously: an inert prevention hook
(stdout invisible to the model; untracked files unscanned), vacuous self-test
passes (the answer-key manifest lived inside the scanned tree), missing word
boundaries making ratchet counts noise, fingerprint collisions (5 same-category
markers on one symbol = 1 fingerprint), scope-mismatched ratchet comparisons, and
`/verify` rounding removals up to FIXED off bare git-log hits.

**Round 2 (same day):** all 8 PARTIALs and all adversarial findings addressed;
self-test grew 25 → 38 assertions, each regression planted red-first per the
miss-to-fixture rule (hook JSON + untracked-file scan, unresolvable-BASE
loudness, word-boundary precision fixtures, answer-key isolation, knip-stderr
shim test, backtick-pipe table cells, `# nosec` spacing). Design docs updated:
fingerprint = path:symbol:slug with category as metadata + precedence dedup,
same-target audit-baseline ratchet, FIXED-via-removal requires a FIX_LOG entry,
un-redetected findings stay OPEN. Verified by a fresh author-blind re-check
before tagging (see CHANGELOG 1.3.0).

Accepted residual risks (explicit WONTFIXes): bare "temporary" excluded from the
marker grep (precision); `--exclude-dir` basename semantics retained but made
loud via `audit/excluded_dirs.txt` → Not-covered; Rust pack builds the crate
(documented exception to read-only); agent-level detection quality is evaluated
against the blind corpus, not guaranteed by prompts.

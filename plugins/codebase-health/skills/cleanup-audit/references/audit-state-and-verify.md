# Audit State & Verification

What makes the audit a **closed loop** instead of a one-shot report: every finding
gets a stable identity, every run persists state, and `/verify` grades closure with
evidence instead of trusting that findings were "addressed."

## Finding fingerprints (stable identity across runs)

```
fingerprint = first 12 hex of sha1("<path>:<symbol>:<slug>")
```

- `path` — file path relative to the repo root.
- `symbol` — the enclosing function/class/method name; use `<module>` for file-level findings.
- `slug` — a short kebab-case descriptor of the *defect kind*, derived from what
  is wrong, not from prose: `fake-validator`, `swallowed-error`,
  `todo-retry-path`, `missing-case-service`, `o-n2-scan`. The slug is chosen at
  first detection, stored in state, and **reused verbatim** on later runs —
  match an existing finding by path+symbol+defect before minting a new slug.
  The slug exists because one symbol can carry several distinct defects (five
  different markers in one function must be five findings, not one blob).

**Category is metadata, not identity.** The same defect seen through two lenses
(a fake validator is both `incomplete-logic/B` and `security/authn`) must not
produce two findings. Dedup rule: same path+symbol and the same underlying
defect → ONE finding; its `category` is picked by precedence
**security > incomplete-logic > performance > dead-code > architecture > journey**,
and every other lens goes in `lenses` + evidence. Genuinely different defects on
the same symbol keep different slugs and stay separate.

**No line numbers** — they drift on every unrelated edit.

**Renames and moves are not closures.** When a symbol or file disappears,
`/verify` must first look for it elsewhere (`git log --follow -- <path>`, grep
for the symbol name) and re-judge the defect at the new location. If found, the
finding's `path`/`symbol` are updated, the fingerprint is recomputed, and the
old fingerprint is kept in an `aliases` list — history survives the move. Only
a symbol that is genuinely gone proceeds to the removed-symbol rules below.

## `audit/state.json` (written by `/audit`, updated by `/verify`)

```json
{
  "schema_version": 2,
  "runs": [
    {
      "run": 1,
      "kind": "audit",
      "date": "2026-07-02",
      "git_sha": "abc1234",
      "target": "src/",
      "marker_count": 214,
      "suppression_count": 37,
      "findings_by_severity": {"CRITICAL": 0, "HIGH": 6, "MED": 18, "LOW": 22}
    }
  ],
  "findings": {
    "a1b2c3d4e5f6": {
      "tag": "IL-H1",
      "slug": "fake-validator",
      "category": "incomplete-logic/B",
      "lenses": ["security/authn"],
      "path": "src/sdk/auth.py",
      "symbol": "validate_api_key",
      "aliases": [],
      "severity": "HIGH",
      "title": "validator accepts any non-empty string",
      "status": "OPEN",
      "first_seen": 1,
      "last_seen": 1,
      "evidence": "returns bool(key); no key-store check",
      "verified_by": null
    }
  },
  "not_covered": ["scripts/migrations/", "examples/legacy/"]
}
```

- `marker_count` / `suppression_count` come from `audit/counts.env` (written by
  `run_audit.sh`) — deterministic, not model-estimated.
- `kind` is `audit` or `verify`; `target` is the scope the counts were computed
  over. Both matter for the ratchet (below).
- `verified_by` is set **only by `/verify`**, never at detection time, and must
  point at evidence: a test path that goes red without the fix, or `file:line`
  showing the corrected code plus the commit that fixed it.
- `not_covered` mirrors the report's Not-Covered section (see coverage ledger in
  `/audit`) — including any real source directories skipped because their names
  collide with the exclusion list (`audit/excluded_dirs.txt`).

### Findings a re-audit does not re-detect

Agent runs vary; a previously-OPEN finding that a new `/audit` fails to
rediscover is **not** thereby closed. It stays OPEN with `last_seen` unchanged,
and the new report lists it under "open findings not re-confirmed this run" so
a human sees the discrepancy. Only `/verify` (with evidence) or a human
(WONTFIX) moves a finding out of OPEN. `/audit` may only add findings, re-open
REGRESSED ones, and bump `last_seen`.

### Corrupt or missing state — degrade, never act

If `state.json` is missing, unparseable, or has an unknown `schema_version`:
say so explicitly and treat the run as a **first run**. Never guess at partial
state, never delete the file, never let a broken state influence any action.
A wrong loop must fail toward *reporting less*, not toward *doing more*.

## Status lifecycle

| Status | Meaning | Who sets it |
|---|---|---|
| OPEN | Detected, not yet verified fixed | `/audit` |
| PARTIAL | Symbol changed but the defect is only half-addressed, or fixed without a regression test | `/verify` |
| FIXED | Defect gone AND regression evidence exists (`verified_by` set) | `/verify` |
| REGRESSED | Previously FIXED, defect present again | `/verify` |
| STALE | Symbol genuinely gone (rename/move already ruled out) with no FIX_LOG/DELETION_LOG entry naming this finding — needs human | `/verify` |
| WONTFIX | Human explicitly declined; carries a reason; never re-reported except on request | human via `/verify --wontfix <tag> --reason "..."` |

**PARTIAL is the most important verdict.** A half-done fix is new half-baked code —
exactly the debt class this plugin exists to catch. `/verify` must never round
PARTIAL up to FIXED for want of a test.

**Removed symbols never round up to FIXED on a bare `git log` hit.** Every
deletion has *some* commit; "removed in abc123" explains nothing about whether
the defect's behavior was replaced or lost. FIXED-via-removal requires a
`FIX_LOG.md`/`DELETION_LOG.md` entry that names this finding's tag or
fingerprint. Anything less is STALE, and STALE means a human looks.

## The ratchet

Counts are only comparable when they were computed over the same scope.
The ratchet therefore compares the fresh counts against **the most recent run
with the same `target`** (preferring the last `kind: "audit"` run as the
baseline, so repeated `/verify` runs don't creep the baseline forward and mask
drift since the last audit). No same-target prior run → say "no comparable
baseline" — never compare across targets.

- `marker_count` or `suppression_count` **increased** vs baseline → report as a
  regression with the newly-introduced lines (diff of `audit/markers.txt` /
  `suppressions.txt` against the baseline's).
- Severity counts trending up across audits → surface the trend line.

The ratchet **reports**; it never blocks or mutates. Enforcement (e.g. failing
CI via `check_new_debt.sh --strict`) is the repo owner's choice to wire on top.
(The prevention hook is a separate, diff-based early warning — it does not read
`state.json`.)

## The miss-to-fixture rule (how the loop converges)

When a real-world defect is discovered that an audit should have caught but
didn't (a missed stub, an unflagged fake implementation, a broken documented
journey):

1. **Plant it first**: add a minimal reproduction to `test-fixtures/planted/` and
   its expected entry to `EXPECTED_FINDINGS.yaml` — the self-test now goes red.
2. **Then fix the detection gap** (taxonomy row, grep pattern, agent instruction)
   until the self-test is green.

Red before green, applied to the detector itself. A gap found once can never
silently recur; the corpus only grows. This is the plugin's own
`feedback-loop-diagnosis.md` discipline pointed at the plugin.

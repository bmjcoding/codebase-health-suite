# Audit State & Verification

What makes the audit a **closed loop** instead of a one-shot report: every finding
gets a stable identity, every run persists state, and `/verify` grades closure with
evidence instead of trusting that findings were "addressed."

## Finding fingerprints (stable identity across runs)

```
fingerprint = first 12 hex of sha1("<category>:<path>:<symbol>")
```

- `category` — the taxonomy/agent category, e.g. `incomplete-logic/B`, `security/injection`, `dead-code`, `performance/n+1`, `architecture/shallow`, `journey/broken-workflow`.
- `path` — file path relative to the repo root.
- `symbol` — the enclosing function/class/method name; use `<module>` for file-level findings.

**No line numbers** — they drift on every unrelated edit. If a symbol is renamed,
the old fingerprint goes STALE and a new one opens; that is correct behavior
(a rename is a change worth re-judging), not a bug.

Fingerprints are also the **dedup key**: when two agents flag the same
category:path:symbol (e.g. a fake validator found by both incomplete-logic and
security), consolidate to ONE finding that lists both lenses in its evidence.
Near-duplicates with different categories stay separate but cross-link.

## `audit/state.json` (written by `/audit`, updated by `/verify`)

```json
{
  "schema_version": 1,
  "runs": [
    {
      "run": 1,
      "date": "2026-07-02",
      "git_sha": "abc1234",
      "target": ".",
      "marker_count": 214,
      "suppression_count": 37,
      "findings_by_severity": {"CRITICAL": 0, "HIGH": 6, "MED": 18, "LOW": 22}
    }
  ],
  "findings": {
    "a1b2c3d4e5f6": {
      "tag": "IL-H1",
      "category": "incomplete-logic/B",
      "path": "src/sdk/auth.py",
      "symbol": "validate_api_key",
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
- `verified_by` is set **only by `/verify`**, never at detection time, and must
  point at evidence: a test path that goes red without the fix, or `file:line`
  showing the corrected code plus the commit that fixed it.
- `not_covered` mirrors the report's Not-Covered section (see coverage ledger in
  `/audit`).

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
| STALE | Symbol no longer exists; removal not explained by FIX_LOG/DELETION_LOG — needs human | `/verify` |
| WONTFIX | Human explicitly declined; carries a reason; never re-reported except on request | human via `/verify` |

**PARTIAL is the most important verdict.** A half-done fix is new half-baked code —
exactly the debt class this plugin exists to catch. `/verify` must never round
PARTIAL up to FIXED for want of a test.

## The ratchet

Each run appends to `runs[]`. `/verify` (and the prevention hook) compare the
newest deterministic counts against the previous run:

- `marker_count` or `suppression_count` **increased** → report as a regression
  with the diff of newly-introduced lines (from `audit/markers.txt` /
  `suppressions.txt`).
- Severity counts trending up across runs → surface the trend line in the report.

The ratchet **reports**; it never blocks or mutates. Enforcement (e.g. failing CI)
is the repo owner's choice to wire on top.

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

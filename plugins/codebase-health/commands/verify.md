---
description: Verify that previously-audited findings were actually fixed — grade each OPEN/PARTIAL/FIXED/REGRESSED/STALE with evidence, and run the debt ratchet.
argument-hint: "[--finding <tag|fingerprint>] [--strict]"
---

# /verify

The back half of the audit loop. `/audit` claims *what's wrong*; `/verify` checks
*what actually got fixed* — with evidence, not self-report. Read-only with respect
to product code: the only writes are `audit/VERIFY_REPORT.md` and status updates
in `audit/state.json`.

Read `cleanup-audit` skill → `references/audit-state-and-verify.md` first — it
defines fingerprints, the state schema, the status lifecycle, and the ratchet.

`$ARGUMENTS` may narrow to one finding (`--finding IL-H1`) or enable `--strict`
(any PARTIAL/REGRESSED/ratchet-increase makes the summary verdict FAIL — for CI).

## Steps

1. **Load state.** Parse `audit/state.json`. Missing/corrupt/unknown schema →
   report "no verifiable state; run /audit first" and STOP. Never guess.
2. **Refresh deterministic counts.** Run the skill's `scripts/run_audit.sh`
   (read-only) to regenerate `audit/counts.env`, `markers.txt`, `suppressions.txt`.
3. **Grade every finding** not already WONTFIX. Per finding:
   - **Locate the symbol** at `path:symbol`.
     - Symbol gone → check `docs/FIX_LOG.md`, `docs/DELETION_LOG.md`, and
       `git log -- <path>` for an explained removal. Explained → FIXED
       (`verified_by` = commit + log entry). Unexplained → STALE, needs human.
   - **Symbol present → re-judge the original defect** (re-read against the
     original category's criteria — e.g. does the validator still accept any
     non-empty string?).
     - Defect still present → OPEN (or REGRESSED if it was previously FIXED).
     - Defect gone → **check for a regression test**: find the test that
       exercises this seam; confirm it asserts the fixed behavior. Where
       runnable, run it. If the test exists and passes → FIXED with
       `verified_by` = test path. If the code is fixed but no test exists →
       **PARTIAL** ("fixed without lockdown") — never round up to FIXED.
     - Defect *partially* addressed (some paths fixed, others not; TODO left in
       the fix; error path still fake) → PARTIAL with the remaining defect
       quoted. This is the highest-value verdict — half-done fixes are new
       half-baked code.
4. **Cross-check `audit/SPEC.md`** if present: every spec item's `Status` field
   is reconciled with the verdicts above; mismatches (spec says Done, verify says
   PARTIAL) are called out explicitly.
5. **Run the ratchet.** Compare `marker_count`/`suppression_count` against the
   previous run in `state.json`. Increase → list the newly-introduced lines
   (diff of markers/suppressions files vs what the previous run recorded).
6. **Write outputs.**
   - `audit/VERIFY_REPORT.md`: verdict table (fingerprint · tag · status ·
     evidence), the PARTIAL/REGRESSED/STALE details, ratchet result, and a
     one-line summary verdict (PASS / ATTENTION / FAIL under `--strict`).
   - Update `audit/state.json` statuses + append the run entry.
7. **Tell the user** the summary verdict and the single most important item
   (usually the worst PARTIAL).

## Rules

- Evidence or it didn't happen: FIXED requires `verified_by`. "The code looks
  right now" without a test is PARTIAL by definition.
- Never modify product code, tests, or docs — report only. If a missing
  regression test should be written, that's a spec item, not a `/verify` action.
- Verdicts must be reproducible: quote the exact code/test lines that justify
  each status so a human can re-check in seconds.

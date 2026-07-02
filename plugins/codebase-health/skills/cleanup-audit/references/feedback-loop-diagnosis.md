# Feedback-Loop Diagnosis

Discipline for turning a *reported* bug into a *verified* fix. Adapted from Matt Pocock's `diagnosing-bugs` skill (https://github.com/mattpocock/skills, MIT). The audit's job is detection; this is how a HIGH correctness finding becomes a confirmed, regression-tested fix rather than a one-line guess.

**Core rule: build a red-capable feedback loop BEFORE forming any hypothesis.** If you catch yourself reading code to build a theory before you have one command that goes red on *this* bug, stop — that is the exact failure this prevents.

## Phase 1 — Build a feedback loop (this is the skill)
Construct one command that fails on this specific bug. Try in order: failing test at the seam → curl/HTTP script → CLI invocation diffed against known-good → headless browser → replay a captured trace → throwaway harness → property/fuzz loop → bisection harness → differential (old vs new) → HITL script (last resort).

Completion criterion — you can name **one command you have already run** that is:
- **Red-capable** — drives the real bug path and asserts the user's exact symptom (not "runs without erroring").
- **Deterministic** — same verdict every run (flaky: raise reproduction rate until debuggable).
- **Fast** — seconds, not minutes.
- **Agent-runnable** — unattended.

## Phase 2 — Reproduce + minimise
Run it red. Confirm it's the *user's* failure mode, not a nearby one. Then shrink to the smallest scenario that still goes red — cut inputs/callers/config one at a time, re-running after each. Done when every remaining element is load-bearing.

## Phase 3 — Hypothesise
Generate **3–5 ranked, falsifiable hypotheses** before testing any. Format: "If X is the cause, changing Y makes the bug disappear / Z makes it worse." No prediction = it's a vibe; sharpen or discard. Show the ranked list to the user — they often re-rank instantly.

## Phase 4 — Instrument
One probe per prediction, one variable at a time. Prefer debugger/REPL > targeted boundary logs > never "log everything and grep". Tag every debug log with a unique prefix (`[DEBUG-a4f2]`) so cleanup is one grep. **Perf branch:** measure first (timing harness/profiler/query plan), then bisect — logs are usually wrong for perf.

## Phase 5 — Fix + regression test
Write the regression test **before** the fix — but only if a **correct seam** exists (one that exercises the real bug pattern at the call site). **If no correct seam exists, that is itself the finding** — the architecture is preventing the bug from being locked down; route it to architecture review. Otherwise: failing test → watch fail → fix → watch pass → re-run the original loop.

## Phase 6 — Cleanup + post-mortem
Original repro gone; regression test passes (or seam-absence documented); all `[DEBUG-]` logs removed; throwaways deleted; the correct hypothesis recorded in the commit message. Then ask: **what would have prevented this?** If the answer is architectural, hand off to architecture review *after* the fix — you know more now.

## Why this matters for an audit
A report that lists `asyncio.run()`-from-running-loop or an unimplemented classification path as a one-liner is a *hypothesis*, not a confirmed bug. Run it through Phase 1–2 to prove it's real and reachable before grading it HIGH, and through Phase 5 to ship it with a test that goes red without the fix.

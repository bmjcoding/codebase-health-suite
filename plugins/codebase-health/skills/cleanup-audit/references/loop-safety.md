# Loop Safety Invariants

An automated audit loop with flawed logic must be able to cost you **wrong
reports**, never **damaged code**. Every command, agent, script, and hook in this
plugin is bound by these invariants. When adding anything new, check it against
this list first — a violation is a release blocker, not a style issue.

## The invariants

1. **Detection never mutates.** `/audit`, `/health-audit`, `/incomplete-logic`,
   `/architecture`, `/verify`, and all six agents write only under `audit/`.
   Probes (test runs, timing harnesses, executed examples) must be read-only with
   respect to the repo; any throwaway files an agent creates, it deletes. Agents
   never touch files they didn't create. (One documented exception: the Rust
   tool pack runs `cargo build`/`clippy`, which write `target/` and execute
   `build.rs` — skip the Rust pack where that matters.)
2. **The only mutating paths are explicit and human-gated.** `/dead-code`
   removal, `/diagnose-bug`'s fix phase, and spec execution happen only on
   explicit user request, from a green baseline, in small revertable batches,
   with tests between batches and a log (`DELETION_LOG.md` / `FIX_LOG.md`).
   One batch = one revert.
3. **Hooks warn; they never block or fix.** `check_new_debt.sh` reports newly
   introduced debt and exits 0. Blocking (`--strict`) exists only as an opt-in
   CI gate wired by the repo owner — the plugin never installs it for you.
4. **Broken state degrades to less action, not more.** Missing/corrupt/
   unknown-schema `state.json` → treat as first run and say so. Never act on
   partially-parsed state, never repair it by guessing, never delete it.
5. **Severity inflation is a defect.** Unconfirmed findings cap at MED
   (`severity-rubric.md`). A loop that cries HIGH erodes trust and gets ignored —
   which is how real HIGHs ship.
6. **Silent truncation is a defect.** Anything skipped — files unread, tools
   missing, journeys not executed, findings dropped in dedup — is reported
   (`Not covered`, `[skip]` lines, downgrade notes). The failure mode "said
   nothing, looked clean" is worse than any false positive.
7. **Verification requires evidence.** `/verify` marks FIXED only with
   `verified_by` pointing at a regression test or explained removal. "Looks
   fixed" is PARTIAL. The loop never rounds up.
8. **Every automated write is idempotent and diffable.** Artifacts live in
   `audit/` (gitignorable or committable, the repo owner's choice); running the
   same command twice produces the same state, and `state.json` history is
   append-only.

## Why warn-only is the right default

A blocking loop with a false positive halts a team; a warning loop with a false
positive costs one glance. Enforcement belongs where a human chose to put it
(CI, branch protection) — not inside a tool that can be wrong. The ratchet's job
is to make debt *visible* the moment it appears, not to fight the developer.

## The convergence rule

Loops go bad when errors compound. This loop's errors are capped by construction:

- False positive → adversarial verification (audit step 7) or `/verify`
  downgrades it; worst case a human marks WONTFIX once and it stays silenced.
- False negative → the miss-to-fixture rule (`audit-state-and-verify.md`) turns
  it into a permanent regression fixture; it cannot recur silently.
- Drift between detector and prevention → impossible by construction; both
  source the same `debt_patterns.sh`.

Nothing in the loop feeds model judgment back into model judgment without either
deterministic evidence or a human between them.

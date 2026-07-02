# Severity Rubric (the only one)

Every agent, command, report, and spec uses this exact scale. Do not invent
per-agent scales — cross-agent consolidation and the HIGH-and-above table
depend on severities meaning the same thing everywhere.

## Scale

| Severity | Meaning | Examples |
|---|---|---|
| CRITICAL | Exploitable security flaw, or data-loss/corruption path, reachable in production | auth bypass, SQL injection on a public endpoint, silent data-dropping write path |
| HIGH | Confirmed-reachable correctness defect, broken documented journey, or measured hot-path performance problem | fake validator on the API path, quickstart that errors, N+1 with numbers attached |
| MED | Real defect not confirmed reachable, or reachable with limited blast radius; suppressed diagnostics hiding unknown risk | stub on an internal path, needs-verification findings, `type: ignore` clusters |
| LOW | Hygiene: dead code, stale docs/comments, style-level debt | unused helper, "we used to..." comments |

## Confirmation gates (apply to every agent, not just incomplete-logic)

- **HIGH and CRITICAL require confirmation**: a traced call path from a
  public/security/data surface, an executed repro, or measured numbers (perf).
  Unconfirmed suspicion caps at MED with a **needs-verification** mark — never
  inflate.
- **CRITICAL additionally requires** naming the trust boundary crossed and why
  the path is reachable by an attacker/user, not just by code inspection.
- Downgrading for want of evidence is correct behavior, not timidity; `/verify`
  and the adversarial pass re-promote when evidence lands.

## Architecture strength labels

Architecture findings carry severity AND a recommendation strength:
**Strong / Worth exploring / Speculative**. Severity says how much it hurts;
strength says how confident the recommendation is. Both are required.

## Grade words

Deletion grading (SAFE / CAUTION / DANGER) is a separate axis defined in
`safe-deletion-workflow.md` — it grades *deletion risk*, not defect severity.
Don't mix the vocabularies.

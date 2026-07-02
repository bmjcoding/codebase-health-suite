# Cross-Language Tooling

The cleanup *methodology* (Phases 0–5) is language-agnostic. Only the Phase 1 deterministic tools swap out. Phases 3–5 (incomplete-logic detection, doc hygiene, safe deletion) are prompt-driven and identical in every language.

## Tool packs by language

| Phase | Python | TypeScript / JS | Rust | Go |
|---|---|---|---|---|
| Dead code / unused exports | vulture (deadcode optional) | **knip**, ts-prune | `cargo +nightly udeps`, rustc `dead_code`/`unused` lints | `golang.org/x/tools/cmd/deadcode`, staticcheck |
| Unused deps | deptry / pip-audit | knip, depcheck | `cargo machete`, `cargo +nightly udeps` | `go mod tidy` (diff), `go vet` |
| Lint / unused imports & locals | ruff | ESLint `no-unused-vars`, `tsc --noUnusedLocals --noUnusedParameters` | `cargo clippy`, rustc lints | `go vet`, staticcheck, `goimports` |
| Complexity hotspots | ruff `C901` (radon optional) | eslint complexity rules | clippy cognitive-complexity | gocyclo |
| Security (security-auditor) | bandit, pip-audit, semgrep | npm audit, semgrep, eslint-plugin-security | cargo audit, cargo-geiger | gosec, govulncheck |
| Secrets | gitleaks / trufflehog | gitleaks / trufflehog | gitleaks | gitleaks |
| Test coverage (uncovered-branch evidence) | coverage.py (`coverage report -m`) | istanbul/nyc → `lcov.info` | `cargo llvm-cov` | `go test -coverprofile` |
| Incomplete logic (Phase 3) | **LLM + taxonomy** | **same** | **same** | **same** |

Coverage is the cheapest deterministic incomplete-logic signal there is: a branch
the test suite never executes is where stubs and fake implementations survive.
`run_audit.sh` never *runs* the suite (the audit pass is read-only) but ingests an
existing coverage data file when present — run the suite with coverage before
auditing to get this evidence.

Notes:
- **TypeScript** is the best-tooled for cleanup — knip alone covers files, exports, types, deps, and members in one pass (~27M npm downloads/month; used by Vercel, Adobe, Datadog).
- **Rust**'s compiler is itself a strong dead-code detector (unused warnings are first-class) and catches many Category C/D incomplete-logic issues at build time that dynamic languages let through silently — but it's weaker across the public-crate boundary (same public-surface caveat as any library).
- **Go**: dead-code analysis and `staticcheck` are solid; `init()` side-effects and interface satisfaction are the dynamic-dispatch traps to watch.

## Adding a new language
1. Add a column above with the four core tool roles (dead code, deps, lint, complexity) and security/secrets.
2. Add a detection branch in `scripts/run_audit.sh` that runs them into `audit/`.
3. Nothing else changes — Phases 3–5 are language-independent.

## On porting an existing project (Python → TS or Rust)
Frame honestly rather than cheerleading:

**Potential gains** — TS: huge ecosystem reach, best cleanup/editor tooling, easy web/Node distribution. Rust: performance, memory safety, single-binary distribution, and a compiler that catches many incomplete-logic bugs at build time.

**Real costs** — a port is a *rewrite*, not a translation: idioms, error handling, async models, and packaging all differ. You lose dynamic flexibility (registries/`getattr` dispatch don't translate 1:1). Two languages = two test suites, two release pipelines, two consumer bases during transition. Rust's ownership model reshapes API design and has a steep curve.

**Pragmatic path** — (1) finish the cleanup in the current language first so you port a *clean* surface, not the cruft; (2) define what the gain must be (perf? distribution? safety?) and measure whether the current language already gets you there — e.g. a Rust extension via PyO3 for hot paths, or a thin TS client wrapper — which is often ~80% of the benefit at ~20% of the cost of a full rewrite.

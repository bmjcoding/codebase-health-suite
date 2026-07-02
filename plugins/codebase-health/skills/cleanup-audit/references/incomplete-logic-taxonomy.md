# Incomplete-Logic Detection Taxonomy

This is the detection catalog for Phase 3 — the patterns that deterministic tools (vulture, ruff, deadcode) **cannot** find because the code is syntactically valid and often even passes type checks. Finding these requires reading and reasoning about intent. You (the LLM) are the detector here.

Scan priority order:
1. Public API surface (anything exported / documented — incomplete logic here ships to consumers).
2. Code that looks recently AI-generated (large functions appearing fully-formed, uniform style, generic names).
3. Error-handling and edge-case branches (where "I'll finish this later" hides).
4. Anything touched in the last N commits if doing a targeted pass.

For every finding emit: `file:line` · category · severity (HIGH/MED/LOW) · evidence snippet · concrete suggested fix.

---

## Category A — Explicit incompleteness markers
Easy to grep, but you must judge whether each is genuinely unfinished vs. an intentional extension point.
- `TODO`, `FIXME`, `XXX`, `HACK`, `STUB`, "fix later", "implement later", "for now".
- `raise NotImplementedError` in a non-abstract method (abstract base methods are fine; concrete classes raising it are red flags).
- `pass` as the entire body of a function that is named/typed as if it does something.
- `...` (Ellipsis) as a body outside of stubs/`.pyi` files or `Protocol`/`abstractmethod`.
- Severity: HIGH if on the public API path or in auth/security/data-writes; MED otherwise.

## Category B — Placeholder / fake implementations (the dangerous ones)
These *look* complete and pass tests but don't actually do the work. Read the body and ask "does this fulfill the name/docstring/signature?"
- **Identity returns**: `WithContext(...)` / `with_fields(...)` that returns `self` or the same object unchanged instead of producing a derived object.
- **Hardcoded success**: validators / auth checks that `return True`, or only check non-empty (`if token: return True`) instead of real validation.
- **Hardcoded sample data**: functions returning a literal placeholder (e.g. `return "127.0.0.1"`, `return {"id": 1, "name": "example"}`, `return []` where real lookup is implied).
- **Swallowed work**: `try: ... except: pass` that hides the fact the real path is unimplemented.
- **Echo/passthrough**: a "transform" that returns its input untouched.
- Severity: usually HIGH — these are silent correctness bugs, worse than a crash.

## Category C — Silent no-ops & dead branches
- Functions with side-effect names (`save_`, `flush_`, `register_`, `cleanup_`) whose body never performs the side effect.
- `if`/`elif` branches that are unreachable or always-false (often left from a refactor).
- Event handlers / callbacks registered but empty.
- Feature flags permanently off, gating code that was never finished.

## Category D — Partial coverage of inputs
- `match`/`if-elif` over an enum or type that omits cases (and lacks a clear `else: raise`).
- Functions that handle the happy path but `# TODO: handle <case>` for errors, retries, pagination, Windows/path edge cases, empty input, None.
- Async functions that are declared `async` but never `await` anything (often a half-done conversion).
- Type hints promising more than the body delivers (returns `Optional[X]` but only ever returns `None`; declares it raises but never does).

## Category E — Inconsistent / half-wired integration
- A new code path added but not registered in the dispatch table / registry / `__all__`.
- Config keys read but never written, or written but never read.
- A "registration endpoint" comment where the code actually reuses an unrelated endpoint (e.g. piggybacking on heartbeat) — a sign the dedicated path was never built.
- Parameters accepted but ignored in the body.

## Category F — Comment/docstring vs. code contradiction
(Overlaps with Phase 4, but flag here when it signals incomplete logic.)
- Docstring describes behavior the code does not implement.
- Comment says "this also handles X" but no code handles X.
- "Temporary" / "placeholder" / "will be replaced" comments still present.

---

## Reporting template (per finding)

```
### [SEVERITY] <short title>
- Location: path/to/file.py:123
- Category: B — fake implementation
- Evidence:
    def validate_api_key(self, key: str) -> bool:
        return bool(key)          # only checks non-empty
- Why it's incomplete: signature/name promise real validation; body accepts any non-empty string.
- Suggested fix: validate against the key store / signature / expiry; reject unknown keys.
- Risk if shipped: auth bypass — any non-empty string authenticates.
```

## Judgment guardrails
- An abstract method, `Protocol`, or `.pyi` stub raising `NotImplementedError` / using `...` is **correct**, not a finding.
- A documented extension point (plugin authors override it) is not incomplete — check docstring/ABC.
- Test fixtures and mocks legitimately return canned data — scope Category B to non-test code unless the test asserts real behavior.
- When unsure, mark as **candidate / needs human review**, never as a confirmed fix.

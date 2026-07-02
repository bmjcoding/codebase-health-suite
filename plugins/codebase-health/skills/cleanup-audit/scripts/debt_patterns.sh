# Single source of truth for debt-detection regexes.
# Sourced by run_audit.sh (full-tree scan) and check_new_debt.sh (diff scan) —
# one definition so the audit and the prevention hook can never drift apart.
# Extended-regex (grep -E) syntax.

# Incompleteness markers — every marker the incomplete-logic taxonomy lists.
# Case-insensitive use expected (grep -i).
MARKER_RE='TODO|FIXME|XXX|HACK|STUB|WIP|TBD|PLACEHOLDER|@todo|NotImplementedError|unimplemented!?|todo!|panic!\("not|fix later|implement later|for now|stopgap|temporary (hack|fix|workaround)'

# Suppressed diagnostics (taxonomy Category G) — case-sensitive (these are exact
# tool directives).
SUPPRESS_RE='# ?noqa|# ?type: ?ignore|@ts-ignore|@ts-expect-error|eslint-disable|#\[allow\(|#nosec|//nolint|# pylint: ?disable|# pragma: no cover'

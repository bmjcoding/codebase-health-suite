# Single source of truth for debt-detection regexes.
# Sourced by run_audit.sh (full-tree scan) and check_new_debt.sh (diff scan) —
# one definition so the audit and the prevention hook can never drift apart.
# Extended-regex (grep -E) syntax.
#
# Every token is \b-anchored: without boundaries, on_swipe/wipe_cache match WIP,
# HACKATHON matches HACK, XXXL matches XXX, stubborn matches STUB — and the
# ratchet counts the whole loop trusts become noise. Precision fixtures for
# these live in test-fixtures/planted/planted_pkg/ui.py (must_not_flag).

# Incompleteness markers — every marker the incomplete-logic taxonomy lists.
# Case-insensitive use expected (grep -i).
MARKER_RE='\bTODO\b|\bFIXME\b|\bXXX\b|\bHACK\b|\bSTUB\b|\bWIP\b|\bTBD\b|\bPLACEHOLDER\b|@todo\b|\bNotImplementedError\b|\bunimplemented!?\(|\btodo!\(|panic!\("not|\bfix later\b|\bimplement later\b|\bfor now\b|\bstopgap\b|\btemporary (hack|fix|workaround|solution|implementation)\b'

# Suppressed diagnostics (taxonomy Category G) — case-sensitive (these are exact
# tool directives). File-level forms (@ts-nocheck, mypy: ignore-errors) matter
# most: they hide every diagnostic in the file.
SUPPRESS_RE='# ?noqa|# ?type: ?ignore|# ?mypy: ?ignore-errors|@ts-ignore|@ts-expect-error|@ts-nocheck|eslint-disable|biome-ignore|#\[allow\(|# ?nosec|//nolint|# pylint: ?disable|# pragma: no cover'

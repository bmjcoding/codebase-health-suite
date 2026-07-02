"""Precision fixture: innocent identifiers that WOULD false-positive without
word-boundary anchoring in the marker regex. MUST-NOT-FLAG N2 (see
../../EXPECTED_FINDINGS.yaml). Nothing in this file is a defect."""


def on_swipe(direction: str) -> None:
    """Handle a swipe gesture (marker token hidden inside the word 'swipe')."""


def wipe_cache() -> None:
    """Clear the placeholder_text cache used by XXXL layouts."""


HACKATHON_2026 = "hackathon"


def stubborn_retry(todos: list) -> list:
    """Retry stubborn items from the todos list (plural, not a marker)."""
    return todos

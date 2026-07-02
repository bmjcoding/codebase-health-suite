"""Planted-defect fixture package. Ground truth in ../EXPECTED_FINDINGS.yaml.

PLANT E1: `transform_record` exists in transform.py but is missing from
__all__ and never exported — half-wired integration (Category E).
"""

from .auth import validate_api_key
from .storage import save_config
from .registry import dispatch

__all__ = ["validate_api_key", "save_config", "dispatch"]

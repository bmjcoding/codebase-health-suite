# planted-pkg

Fixture package for the codebase-health self-test. Every defect is intentional —
ground truth lives in `EXPECTED_FINDINGS.yaml`.

## Quickstart

```python
from planted_pkg import quickstart

# PLANT J1 (broken documented journey): `quickstart` does not exist anywhere in
# the package. A journey-walker tracing this quickstart must report BROKEN at
# this import step.
client = quickstart(api_key="sk-test")
client.sync()
```

## Configuration

Set `retry_count` in your config to control retries.
<!-- PLANT J2 (docs-vs-code drift): no code reads `retry_count` anywhere. -->

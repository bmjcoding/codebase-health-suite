#!/usr/bin/env bash
# Generate the BLIND copy of the planted corpus for agent-level evals.
#
# The annotated corpus (test-fixtures/planted/) states each defect's category and
# expected grade in PLANT comments — fine for humans, useless as an eval (the
# agent just reads the answers). This script copies it to test-fixtures/blind/
# with every line mentioning PLANT/MUST-NOT-FLAG stripped, so agents judge the
# code, not the annotations. Regenerate after any fixture change; evaluate by
# running /audit against test-fixtures/blind/ and scoring vs EXPECTED_FINDINGS.yaml.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="$ROOT/test-fixtures/planted"
DST="$ROOT/test-fixtures/blind"

rm -rf "$DST"
cp -R "$SRC" "$DST"
find "$DST" -type f \( -name '*.py' -o -name '*.ts' -o -name '*.js' -o -name '*.md' -o -name '*.toml' \) | while read -r f; do
  grep -viE 'PLANT|MUST-NOT-FLAG|EXPECTED_FINDINGS' "$f" > "$f.tmp" && mv "$f.tmp" "$f"
done
echo "blind corpus written to $DST (annotations stripped)"

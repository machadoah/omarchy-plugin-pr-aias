#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

echo "== helper tests =="
python3 -m unittest tests.test_helper -v

echo "== source tests =="
python3 -m unittest tests.test_sources -v

echo "== model tests =="
if command -v node >/dev/null 2>&1; then
  node --test tests/model.test.js
else
  echo "node not found; skipping model tests" >&2
fi

echo "== offscreen QML flow tests =="
./tests/run_qml.sh

echo "== plugin validation =="
if command -v omarchy >/dev/null 2>&1; then
  omarchy plugin validate .
else
  echo "omarchy not found; skipping plugin validation" >&2
fi

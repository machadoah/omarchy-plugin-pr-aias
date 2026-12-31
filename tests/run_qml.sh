#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

if ! command -v quickshell >/dev/null 2>&1; then
  echo "quickshell not found; skipping offscreen QML flow tests" >&2
  exit 0
fi

shell_root=${OMARCHY_SHELL_DIR:-/usr/share/omarchy/shell}
for module in Commons Ui; do
  if [[ ! -d "$shell_root/$module" ]]; then
    echo "Omarchy shell module not found: $shell_root/$module" >&2
    exit 1
  fi
done

mkdir -p /tmp/opencode
scratch=$(mktemp -d /tmp/opencode/prs-qml-test.XXXXXX)
cleanup() { rm -rf -- "$scratch"; }
trap cleanup EXIT

mkdir -p "$scratch/Ui" "$scratch/cache"
for file in "$shell_root"/Ui/*; do
  [[ $(basename -- "$file") == KeyboardPanel.qml ]] && continue
  ln -s -- "$file" "$scratch/Ui/"
done
ln -s -- "$shell_root/Commons" "$scratch/Commons"
ln -s -- "$PWD" "$scratch/plugin"
cp -- tests/qml/KeyboardPanel.qml "$scratch/Ui/KeyboardPanel.qml"
cp -- tests/qml/shell.qml "$scratch/shell.qml"

set +e
output=$(XDG_CACHE_HOME="$scratch/cache" \
  QT_QPA_PLATFORM=offscreen \
  QT_QUICK_BACKEND=software \
  timeout 25 quickshell -p "$scratch" --no-color \
    --log-rules 'qt.qml.connections=false' 2>&1)
status=$?
set -e
printf '%s\n' "$output"

if [[ $status -ne 0 ]] || ! grep -q 'QML_FLOW_OK:' <<<"$output"; then
  echo "offscreen QML flow tests failed" >&2
  exit 1
fi

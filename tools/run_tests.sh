#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT_BIN="${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}"

if [[ ! -x "$GODOT_BIN" ]]; then
  echo "Godot binary not found at: $GODOT_BIN" >&2
  exit 1
fi

if [[ ! -d "$PROJECT_DIR/.godot/imported" ]] || [[ -z "$(ls -A "$PROJECT_DIR/.godot/imported" 2>/dev/null || true)" ]]; then
  echo "=== Importing project resources for headless run ==="
  "$GODOT_BIN" --headless --path "$PROJECT_DIR" --import >/dev/null 2>&1 || true
fi

TESTS=("$@")
if [[ ${#TESTS[@]} -eq 0 ]]; then
  while IFS= read -r f; do
    TESTS+=("$f")
  done < <(cd "$PROJECT_DIR" && find tests -name 'test_*.tscn' | sort)
fi

for test_scene in "${TESTS[@]}"; do
  echo "=== Running $test_scene ==="
  tmp_home="$(mktemp -d)"
  log_file="$tmp_home/output.log"
  set +e
  HOME="$tmp_home" "$GODOT_BIN" --headless --path "$PROJECT_DIR" "$test_scene" >"$log_file" 2>&1
  rc=$?
  set -e
  cat "$log_file"
  if [[ $rc -ne 0 ]]; then
    echo "FAIL: $test_scene exited with $rc" >&2
    rm -rf "$tmp_home"
    exit $rc
  fi
  if grep -E "SCRIPT ERROR:|Parse Error:|Failed to load script|ERROR:|leaked|ObjectDB instances leaked" "$log_file" >/dev/null; then
    echo "FAIL: $test_scene reported runtime/script errors or leaks" >&2
    rm -rf "$tmp_home"
    exit 1
  fi
  rm -rf "$tmp_home"
done

echo "ALL ${#TESTS[@]} TEST SUITE(S) PASSED"

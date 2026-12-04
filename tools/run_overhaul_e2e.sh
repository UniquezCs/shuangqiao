#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT_BIN="${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}"

TIER=""
SKIP_IMPORT=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --tier)
      if [[ $# -lt 2 ]]; then
        echo "Missing value for --tier <1|2|3|4|5>" >&2
        exit 2
      fi
      TIER="$2"
      shift 2
      ;;
    --skip-import)
      SKIP_IMPORT=1
      shift
      ;;
    -h|--help)
      echo "Usage: $0 [--tier <1|2|3|4|5>] [--skip-import]"
      exit 0
      ;;
    *)
      echo "Unknown argument: $1" >&2
      exit 2
      ;;
  esac
done

if [[ ! -x "$GODOT_BIN" ]]; then
  echo "Godot binary not found at: $GODOT_BIN" >&2
  exit 1
fi

if [[ $SKIP_IMPORT -eq 0 ]]; then
  echo "=== Importing project resources for Overhaul E2E run ==="
  tmp_imp_home="$(mktemp -d)"
  HOME="$tmp_imp_home" "$GODOT_BIN" --headless --path "$PROJECT_DIR" --import >/dev/null 2>&1 || true
  rm -rf "$tmp_imp_home"
fi

TESTS=()
if [[ -n "$TIER" ]]; then
  if [[ -f "$PROJECT_DIR/tests/e2e/test_overhaul_tier${TIER}.tscn" ]]; then
    TESTS+=("tests/e2e/test_overhaul_tier${TIER}.tscn")
  fi
else
  while IFS= read -r f; do
    TESTS+=("$f")
  done < <(cd "$PROJECT_DIR" && find tests/e2e -maxdepth 1 -name 'test_overhaul_tier*.tscn' | sort)
fi

if [[ ${#TESTS[@]} -eq 0 ]]; then
  echo "No Overhaul E2E test scenes found (tier='${TIER}')" >&2
  exit 1
fi

FAILED_SUITES=()
SCRIPT_ERR_SUITES=()

for test_scene in "${TESTS[@]}"; do
  echo "=== Running Overhaul E2E $test_scene ==="
  tmp_home="$(mktemp -d)"
  log_file="$tmp_home/output.log"
  set +e
  HOME="$tmp_home" python3 -c '
import subprocess, sys
proc = subprocess.Popen(sys.argv[1:])
try:
    sys.exit(proc.wait(timeout=240))
except subprocess.TimeoutExpired:
    proc.kill()
    proc.wait()
    print("TIMEOUT: test scene exceeded 240s", file=sys.stderr)
    sys.exit(124)
' "$GODOT_BIN" --headless --path "$PROJECT_DIR" "$test_scene" >"$log_file" 2>&1
  rc=$?
  set -e
  cat "$log_file"

  has_script_err=0
  if grep -E "SCRIPT ERROR:|Parse Error:|Failed to load script|ERROR:|leaked|ObjectDB instances leaked" "$log_file" >/dev/null; then
    has_script_err=1
    SCRIPT_ERR_SUITES+=("$test_scene")
    echo "FAIL: $test_scene reported runtime/script errors or leaks" >&2
  fi
  if ! grep -Eq "=== .* SUMMARY: PASS=[1-9][0-9]* FAIL=0 TOTAL=[1-9][0-9]* ===" "$log_file"; then
    has_script_err=1
    echo "FAIL: $test_scene did not report FAIL=0 summary" >&2
  fi

  if [[ $rc -ne 0 ]] || [[ $has_script_err -ne 0 ]]; then
    FAILED_SUITES+=("$test_scene (rc=$rc)")
  fi

  rm -rf "$tmp_home"
done

if [[ ${#SCRIPT_ERR_SUITES[@]} -ne 0 ]]; then
  echo "OVERHAUL E2E SCRIPT/LEAK ISSUE DETECTED IN: ${SCRIPT_ERR_SUITES[*]}" >&2
fi

if [[ ${#FAILED_SUITES[@]} -ne 0 ]]; then
  echo "OVERHAUL E2E SUITE(S) FAILED (${#FAILED_SUITES[@]}/${#TESTS[@]}): ${FAILED_SUITES[*]}" >&2
  exit 1
fi

echo "ALL ${#TESTS[@]} OVERHAUL E2E TEST SUITE(S) PASSED"

#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT_BIN="${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}"

TIER=""
SKIP_IMPORT=0
WITH_SCREENSHOTS=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --tier)
      if [[ $# -lt 2 ]]; then
        echo "Missing value for --tier <1|2|3|4>" >&2
        exit 2
      fi
      TIER="$2"
      shift 2
      ;;
    --skip-import)
      SKIP_IMPORT=1
      shift
      ;;
    --with-screenshots)
      WITH_SCREENSHOTS=1
      shift
      ;;
    -h|--help)
      echo "Usage: $0 [--tier <1|2|3|4>] [--skip-import] [--with-screenshots]"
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
  echo "=== Importing project resources for E2E run ==="
  tmp_imp_home="$(mktemp -d)"
  HOME="$tmp_imp_home" "$GODOT_BIN" --headless --path "$PROJECT_DIR" --import >/dev/null 2>&1 || true
  rm -rf "$tmp_imp_home"
fi

TESTS=()
if [[ -n "$TIER" ]]; then
  while IFS= read -r f; do
    TESTS+=("$f")
  done < <(cd "$PROJECT_DIR" && find tests/e2e -maxdepth 1 -name "test_tier${TIER}_*.tscn" | sort)
else
  while IFS= read -r f; do
    TESTS+=("$f")
  done < <(cd "$PROJECT_DIR" && find tests/e2e -maxdepth 1 -name 'test_*.tscn' | sort)
fi

if [[ ${#TESTS[@]} -eq 0 ]]; then
  echo "No E2E test scenes found (tier='${TIER}')" >&2
  exit 1
fi

FAILED_SUITES=()
SCRIPT_ERR_SUITES=()

for test_scene in "${TESTS[@]}"; do
  echo "=== Running E2E $test_scene ==="
  tmp_home="$(mktemp -d)"
  log_file="$tmp_home/output.log"
  set +e
  HOME="$tmp_home" "$GODOT_BIN" --headless --path "$PROJECT_DIR" "$test_scene" >"$log_file" 2>&1
  rc=$?
  set -e
  cat "$log_file"

  has_script_err=0
  if grep -E "SCRIPT ERROR:|Parse Error:|Failed to load script|ERROR:|leaked|ObjectDB instances leaked" "$log_file" >/dev/null; then
    has_script_err=1
    SCRIPT_ERR_SUITES+=("$test_scene")
    echo "FAIL: $test_scene reported runtime/script errors or leaks" >&2
  fi

  if [[ $rc -ne 0 ]] || [[ $has_script_err -ne 0 ]]; then
    FAILED_SUITES+=("$test_scene (rc=$rc)")
  fi

  rm -rf "$tmp_home"
done

if [[ $WITH_SCREENSHOTS -eq 1 ]]; then
  echo "=== Running R4 windowed screenshot capture ==="
  shot_home="$(mktemp -d)"
  shot_dir="$(mktemp -d)"
  shot_log="$shot_home/capture.log"
  set +e
  HOME="$shot_home" "$GODOT_BIN" --windowed --resolution 1280x720 --path "$PROJECT_DIR" -s res://tools/capture_r4_screenshots.gd -- --out-dir "$shot_dir" >"$shot_log" 2>&1
  s_rc=$?
  set -e
  cat "$shot_log"

  s_err=0
  if [[ $s_rc -ne 0 ]]; then
    s_err=1
  fi
  if grep -E "SCRIPT ERROR:|Parse Error:|Failed to load script|ERROR:|leaked|ObjectDB instances leaked" "$shot_log" >/dev/null; then
    s_err=1
  fi
  for png in \
    01_in_world_blanket.png \
    02_stall_modal_blanket.png \
    03_post_r_cancel_state.png \
    04_backpack_modal.png \
    05_shop_red_brick_transitions.png \
    06_outer_paving_roads_bottom.png \
    07_town_layout_overview.png; do
    if [[ ! -s "$shot_dir/$png" ]]; then
      echo "FAIL: missing or empty R4 screenshot: $png" >&2
      s_err=1
    fi
  done
  rm -rf "$shot_home" "$shot_dir"
  if [[ $s_err -ne 0 ]]; then
    FAILED_SUITES+=("capture_r4_screenshots.gd")
  fi
fi

if [[ ${#SCRIPT_ERR_SUITES[@]} -ne 0 ]]; then
  echo "E2E RUN ERROR: script/engine error or ObjectDB leak detected in: ${SCRIPT_ERR_SUITES[*]}" >&2
fi

if [[ ${#FAILED_SUITES[@]} -ne 0 ]]; then
  echo "E2E SUITE(S) FAILED (${#FAILED_SUITES[@]}/${#TESTS[@]}): ${FAILED_SUITES[*]}" >&2
  exit 1
fi

echo "ALL ${#TESTS[@]} E2E TEST SUITE(S) PASSED"

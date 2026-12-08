#!/usr/bin/env bash
# Kilometer 2 — compatibility entrypoint for the headless suites.
# Use the same strict engine-error, timeout, import and empty-suite rules as CI;
# otherwise this older runner could report green while CI detected an error.
#
# Usage:
#   GODOT_BIN=/path/to/godot bash qa/run_tests.sh
#   bash qa/run_tests.sh -k physics
#   bash qa/run_tests.sh --import
# Additional qa/ci.sh options are passed through. Smoke and gates are off by
# default; use `bash qa/ci.sh --gates` for the full release gate.
set -uo pipefail
PROJECT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)"
exec bash "$PROJECT_DIR/qa/ci.sh" --no-smoke "$@"

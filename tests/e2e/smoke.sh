#!/usr/bin/env bash
# Run tests/e2e/SmokeSpec.bx (TestBox and bx-playwright) against a running ContentBox.
# Usage: smoke.sh <output folder>
# Needs BoxLang with the bx-playwright module and Chromium, and CommandBox (bx-cli).
# Reads BASE, CB_USER, CB_EMAIL and CB_PASS, and E2E_HOME (working folder, default a temporary one).
set -euo pipefail

OUT="$1"
HERE="$(cd "$(dirname "$0")" && pwd)"
E2E_HOME="${E2E_HOME:-${RUNNER_TEMP:-/tmp}/contentbox-e2e}"

mkdir -p "$OUT" "$E2E_HOME/specs"
cp "$HERE/SmokeSpec.bx" "$E2E_HOME/specs/"
cd "$E2E_HOME"

# Git Bash on Windows does not resolve .bat files by their bare name
BOXLANG="$(command -v boxlang || command -v boxlang.bat)"
BOX="$(command -v box || command -v box.bat)"

# TestBox with its own dependencies, installed once per machine
if [ ! -d testbox ]; then
	"$BOX" install testbox@^7.3.0
fi

rm -rf report
mkdir report
OUT="$OUT" "$BOXLANG" testbox/system/runners/BoxLangRunner.bx --directory=specs --reportpath="$E2E_HOME/report" --write-report=false

# The runner clears its report folder, so the report cannot go straight into the output folder
cp "$E2E_HOME/report/TEST.properties" "$OUT/"

# The runner exits with 0 when specs fail or are skipped, so require that all four passed
if ! grep -q "^total.pass=4" "$OUT/TEST.properties"; then
	echo "The smoke test failed"
	exit 1
fi

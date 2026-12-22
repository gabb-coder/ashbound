#!/usr/bin/env bash
# Browser co-op check: the real game in Chromium pages that host, join by room
# code, walk, shoot, hide, crash and leave, each with its own fresh browser
# profile. What is checked is listed in tests/web/coop_smoke.mjs.
#
# Usage: tests/manual/web_smoke.sh
#
# Needs Node 22 and Chromium: CHROMIUM names the browser, or else Playwright's
# is used. It first makes the build it tests, with tools/web/build.sh, which
# downloads Godot unless GODOT and TEMPLATES name copies of it. To test a build
# that is there already: BUILD=build/web_smoke tests/manual/web_smoke.sh
#
# Set LAG and JITTER (milliseconds) and LOSS (percent) to run the same checks
# with every page receiving the others' messages through a poor connection:
#   LAG=120 JITTER=40 LOSS=10 tests/manual/web_smoke.sh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"

if [ -z "${BUILD:-}" ]; then
	LOG="$(mktemp)"
	SMOKE=1 tools/web/build.sh >"$LOG" 2>&1 || { cat "$LOG"; echo "the build failed"; exit 1; }
	rm -f "$LOG"
	export BUILD="$ROOT/build/web_smoke"
fi

# Stopping this has to stop the browsers too, which the checks see to.
node --test-reporter=spec tests/web/coop_smoke.mjs &
CHECKS=$!
trap 'kill "$CHECKS" 2>/dev/null' INT TERM
STATUS=0
wait "$CHECKS" || STATUS=$?
if [ "$STATUS" != 0 ]; then
	wait "$CHECKS" 2>/dev/null || true
	echo "some checks failed"
	exit 1
fi
echo "all checks passed"

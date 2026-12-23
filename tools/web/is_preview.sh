#!/usr/bin/env bash
# Says whether the browser build being made is a preview: "yes" or "no".
#
# Yes when PREVIEW=1, and on a preview deployment on Vercel, which sets
# VERCEL_ENV. PREVIEW=0 makes that one an ordinary build. Fails when a
# production deployment is asked to be a preview, so that none ever is.
set -euo pipefail

if [[ "${VERCEL_ENV:-}" == production ]]; then
	if [[ "${PREVIEW:-0}" != 0 ]]; then
		echo "A production deployment cannot be a preview build (PREVIEW=$PREVIEW)" >&2
		exit 1
	fi
	echo no
elif [[ -n "${PREVIEW:-}" ]]; then
	[[ "$PREVIEW" == 1 ]] && echo yes || echo no
elif [[ "${VERCEL_ENV:-}" == preview ]]; then
	echo yes
else
	echo no
fi

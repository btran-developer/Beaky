#!/bin/bash
# Checks the built app's promises on this Mac.
set -euo pipefail
cd "$(dirname "$0")/.."
dist/Beaky.app/Contents/MacOS/Beaky --flowtest
dist/Beaky.app/Contents/MacOS/Beaky --selftest

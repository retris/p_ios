#!/bin/sh
# Copies a pharmacy snapshot into the app and regenerates the expected opening hours.
#   scripts/update-data.sh                       keeps the current snapshot
#   scripts/update-data.sh path/to/pharmacies.json
set -eu
cd "$(dirname "$0")"
if [ $# -gt 0 ]; then cp "$1" ../App/Data/pharmacies.json; fi
npm ci --no-audit --no-fund
TZ=Europe/Helsinki node expected-hours.mjs

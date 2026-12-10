#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
LUA="${LUA:-luajit}"
for mode in normal debug; do
    if [ "$mode" = debug ]; then export ALLODS_DEBUG=1; else unset ALLODS_DEBUG; fi
    python gen/assemble.py "out/test-$mode/StatsCopy"
    "$LUA" test/run.lua "out/test-$mode/StatsCopy/Scripts/Main.lua"
done

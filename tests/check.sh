#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
for f in 'Composition Studio.lua' 'Codex Bridge.lua' 'Codex Revolt.lua' 'Codex Arrangement.lua' 'Codex Mix.lua' 'Codex MIDI.lua' 'Codex Instruments.lua' 'Codex Adaptive EQ.lua'; do luac -p "$f"; done
t=$(mktemp -d)
mkdir -p "$t/CompositionStudioBridge/results" "$t/CompositionStudioResults"
lua tests/revolt.lua
lua tests/arrangement.lua "$t"
mkdir -p "$t/mix" "$t/results"
lua tests/mix.lua "$t"
lua tests/eq.lua
python3 -B tests/mix.py
python3 -B tests/mcp.py

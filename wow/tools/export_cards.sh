#!/bin/sh
# Regenerates wow/Honeycomb/Data/Cards.lua: the WoW addon's one fixed card pool, made by
# the app's own card generator with a fixed seed (Leah's decision, 2026-11-23).
# Run from anywhere:  sh wow/tools/export_cards.sh
set -e
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SEED=310939249017   # 0x486F6E6579, "Honey"
OUT="$ROOT/wow/Honeycomb/Data/Cards.lua"
BIN="$(mktemp -d)/export_cards"
swiftc -O -o "$BIN" \
    "$ROOT/shared/Honeycomb/Models/HoneycombCardGenerator.swift" \
    "$ROOT/wow/tools/export_cards/main.swift"
"$BIN" "$SEED" > "$OUT"
echo "Wrote $(grep -c 'id = ' "$OUT") cards to $OUT"

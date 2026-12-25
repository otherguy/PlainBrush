#!/bin/sh
# Builds App/Models/*.usdz from the .sculta sources. Needs Sculta (https://github.com/wrong-nebula/sculta).
set -eu
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -r "$work"' EXIT
mkdir -p ../App/Models
for source in *.sculta; do
  name=${source%.sculta}
  sculta eval --strict --scene --smooth 40 --out "$work/$name.glb" "$source" > /dev/null
  python3 -I glb_to_usda.py "$work/$name.glb" "$work/$name.usda"
  usdcat "$work/$name.usda" --out "$work/$name.usdc"
  (cd "$work" && usdzip "$name.usdz" "$name.usdc" > /dev/null)
  mv "$work/$name.usdz" ../App/Models/
done

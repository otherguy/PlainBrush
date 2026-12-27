#!/bin/sh
# Builds App/Models/*.usdz from the .sculta sources. Needs Sculta (https://github.com/wrong-nebula/sculta).
set -eu
cd "$(dirname "$0")"
work=$(mktemp -d)
trap 'rm -r "$work"' EXIT
mkdir -p ../App/Models

# Builds the model with this name from the script on standard input.
build() {
  sculta eval --strict --scene --smooth 40 --out "$work/$1.glb" - > /dev/null
  python3 -I glb_to_usda.py "$work/$1.glb" "$work/$1.usda"
  usdcat "$work/$1.usda" --out "$work/$1.usdc"
  (cd "$work" && usdzip "$1.usdz" "$1.usdc" > /dev/null)
  # The file has the time of the build in it, so a model without a change keeps its old file.
  unzip -p "../App/Models/$1.usdz" 2> /dev/null | cmp -s - "$work/$1.usdc" || mv "$work/$1.usdz" ../App/Models/
}

for handle in diamondclean-9000 diamondclean-smart expertclean io kids plain prestige; do
  cat handles/signs.sculta "handles/$handle.sculta" | build "handle-$handle"
done
cat handles/signs.sculta handles/expertclean.sculta handles/expertclean-7300.sculta | build handle-expertclean-7300
for head in all-in-one diamond gum inter io optimal premium round sensitive tongue; do
  cat heads/neck.sculta "heads/$head.sculta" | build "head-$head"
done
for head in diamond inter; do
  {
    cat heads/neck.sculta "heads/$head.sculta" heads/compact.sculta
    sed -nE 's/^(tufts[0-9]) = .*/\1 = compact(\1)/p' "heads/$head.sculta"
  } | build "head-$head-compact"
done

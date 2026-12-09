#!/usr/bin/env bash
set -euo pipefail
source_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
output=$(realpath -m -- "${1:?Output directory required}")
stage=$(mktemp -d)
trap 'rm -rf -- "$stage"' EXIT

folder='Event Modulation Studio'
asset='Event-Modulation-Studio-0.6.0-test1.zip'
mkdir -p -- "$output" "$stage/$folder"
for file in 'Event Modulation Studio GUI.lua' engine.lua host.lua README.md; do
  cp -- "$source_dir/$file" "$stage/$folder/"
done
rm -f -- "$output/$asset"
(cd "$stage" && zip -q -X -r "$output/$asset" "$folder")
(cd "$output" && unzip -t "$asset" && sha256sum "$asset" > "$asset.sha256")

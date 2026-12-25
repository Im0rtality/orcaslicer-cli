#!/usr/bin/env bash
# Usage: test.sh <image> <version> <amd64|arm64>
set -euo pipefail
image="$1" version="$2" platform="linux/$3"
here="$(cd "$(dirname "$0")" && pwd)"
out="$(mktemp -d)"

fail() { echo "FAIL: $*" >&2; exit 1; }
# The hardened command from the README.
orca() {
  docker run --rm --platform "$platform" --user "$(id -u):$(id -g)" \
    --network none --read-only --tmpfs /tmp --cap-drop ALL \
    --security-opt no-new-privileges --memory 4g --pids-limit 256 \
    -v "$here:/in:ro" -v "$out:/out" "$image" "$@"
}

missing="$(docker run --rm --platform "$platform" --entrypoint sh "$image" -c \
  'LD_LIBRARY_PATH=/opt/orcaslicer/lib/orca-runtime:/opt/orcaslicer/bin ldd /opt/orcaslicer/bin/orca-slicer' \
  | grep 'not found' || true)"
[[ -z "$missing" ]] || fail "missing libraries: $missing"

help="$(orca --help 2>&1)" || fail "--help exited non-zero"
grep -qF "OrcaSlicer-${version}" <<<"$help" || fail "--help does not report ${version}"

orca --load-settings "/in/machine.json;/in/process.json" --load-filaments /in/filament.json \
  --slice 0 --outputdir /out --export-3mf cube.3mf /in/cube.stl || fail "slice exited non-zero"
# The 2.4.x CLI cannot render thumbnails (upstream bug, fixed in 2.5.0).
if [[ "$version" != 2.4.* ]]; then
  grep -qaF Metadata/plate_1.png "$out/cube.3mf" || fail "no thumbnail in the 3mf"
fi
[[ -s "$out/cube.3mf" ]] || fail "no 3mf"
[[ "$(grep -c '^;LAYER_CHANGE' "$out/plate_1.gcode")" == 50 ]] || fail "expected 50 layers"
grep -qE '^; filament used \[mm\] = [1-9]' "$out/plate_1.gcode" || fail "no filament used"

echo "PASS: ${image} (${platform}), output in ${out}"

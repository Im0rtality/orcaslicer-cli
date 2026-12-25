#!/usr/bin/env bats
# Usage: IMAGE=<image> VERSION=<version> ARCH=<amd64|arm64> bats test/image.bats

# The hardened command from the README.
orca() {
  docker run --rm --platform "linux/$ARCH" --user "$(id -u):$(id -g)" \
    --network none --read-only --tmpfs /tmp --cap-drop ALL \
    --security-opt no-new-privileges --memory 4g --memory-swap 4g --pids-limit 256 \
    -v "$BATS_TEST_DIRNAME:/in:ro" -v "$OUT:/out" "$IMAGE" "$@"
}

# Slice once, then let each test check one part of the result.
setup_file() {
  : "${IMAGE:?}" "${VERSION:?}" "${ARCH:?}"
  export OUT="$BATS_FILE_TMPDIR/out"
  export SLICE_STATUS=0
  mkdir "$OUT"
  orca --load-settings "/in/machine.json;/in/process.json" --load-filaments /in/filament.json \
    --slice 0 --outputdir /out --export-3mf cube.3mf /in/cube.stl \
    >"$BATS_FILE_TMPDIR/slice.log" 2>&1 || SLICE_STATUS=$?
}

@test "no shared libraries are missing" {
  run docker run --rm --platform "linux/$ARCH" --entrypoint sh "$IMAGE" -c \
    'LD_LIBRARY_PATH=/opt/orcaslicer/lib/orca-runtime:/opt/orcaslicer/bin ldd /opt/orcaslicer/bin/orca-slicer'
  [ "$status" -eq 0 ]
  missing="$(grep 'not found' <<<"$output" || true)"
  echo "$missing"
  [ -z "$missing" ]
}

@test "--help reports the expected version" {
  run orca --help
  [ "$status" -eq 0 ]
  grep -F "OrcaSlicer-$VERSION" <<<"$output"
}

@test "slices a cube without network, capabilities, or a writable root" {
  cat "$BATS_FILE_TMPDIR/slice.log"
  [ "$SLICE_STATUS" -eq 0 ]
}

@test "G-code has 50 layers and uses filament" {
  [ "$(grep -c '^;LAYER_CHANGE' "$OUT/plate_1.gcode")" -eq 50 ]
  grep -E '^; filament used \[mm\] = [1-9]' "$OUT/plate_1.gcode"
}

@test "exports a 3MF" {
  [ -s "$OUT/cube.3mf" ]
}

@test "3MF contains a thumbnail" {
  case "$VERSION" in 2.4.*) skip "upstream bug in 2.4.x, fixed in 2.5.0" ;; esac
  grep -qaF Metadata/plate_1.png "$OUT/cube.3mf"
}

@test "includes the AGPL license text" {
  docker run --rm --platform "linux/$ARCH" --entrypoint grep "$IMAGE" \
    -q "GNU AFFERO GENERAL PUBLIC LICENSE" /usr/share/licenses/orcaslicer/LICENSE
}

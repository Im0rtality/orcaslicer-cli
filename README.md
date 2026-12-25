# orcaslicer-cli

Unofficial Docker image of [OrcaSlicer](https://github.com/OrcaSlicer/OrcaSlicer) for command-line use. It contains the unmodified upstream AppImage, extracted, and the libraries it needs. It has no GUI, web UI, or API.

```bash
docker run --rm --user "$(id -u):$(id -g)" -v "$PWD:/work" ghcr.io/im0rtality/orcaslicer-cli:2.5.4 \
  --load-settings "machine.json;process.json" --load-filaments filament.json \
  --slice 0 --outputdir out --export-3mf model.3mf model.stl
```

All arguments go to OrcaSlicer. Use `--help` to list them. The bundled profiles are in `/opt/orcaslicer/resources/profiles`.

## Tags

| Tag | Meaning |
|---|---|
| `2.5.4` | One OrcaSlicer release |
| `2.5` | Newest release of that minor version |
| `latest` | Newest stable release |

Images support `linux/amd64` and `linux/arm64`. Upstream has published arm64 builds since 2.4.0, so older versions cannot be built. For repeatable output, pin the image digest.

## How updates work

A daily workflow looks for a new stable OrcaSlicer release. It verifies the SHA-256 digest of each AppImage, builds both architectures, and slices a test cube on each. It publishes the release tags only if both pass. Pre-releases are not published automatically.

## Build locally

You need Docker and an authenticated `gh`.

```bash
./build.sh 2.5.4 arm64 orcaslicer-cli:dev
./test/test.sh orcaslicer-cli:dev 2.5.4 arm64
```

## Packaging notes

- **Orca needs a display for thumbnails.** Without one, it slices normally and exits 0, but leaves the thumbnails out of the 3MF. The image therefore runs Orca under Xvfb, a virtual display. The G-code is the same either way.
- **`xvfb-run` must not be PID 1.** It waits for a "ready" signal that Xvfb does not send to PID 1, so the container hangs. The image starts it through `tini`. If you override the entrypoint, keep `tini` or add `docker run --init`.
- **The working directory must be writable.** Orca writes a log file there and aborts if it cannot.

## Problems

Report slicing and CLI problems to [OrcaSlicer](https://github.com/OrcaSlicer/OrcaSlicer/issues). Report packaging problems here.

## License

AGPL-3.0, the same as OrcaSlicer. The source for each image is the matching [upstream tag](https://github.com/OrcaSlicer/OrcaSlicer/tags).

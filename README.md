# orcaslicer-cli

Unofficial Docker image of [OrcaSlicer](https://github.com/OrcaSlicer/OrcaSlicer) for command-line use. It contains the unmodified upstream AppImage, extracted, and the libraries it needs. It has no GUI, web UI, or API. This project is not affiliated with or endorsed by the OrcaSlicer project.

## Usage

Slice a project saved from OrcaSlicer. The 3MF already contains the printer, process, and filament settings:

```bash
docker run --rm \
  -v "$PWD:/work" -w /work \
  ghcr.io/im0rtality/orcaslicer-cli:2.5.4 \
  --slice 0 --export-3mf sliced.3mf project.3mf
```

Slice an STL. It has no settings, so pass them as files:

```bash
docker run --rm \
  -v "$PWD:/work" -w /work \
  ghcr.io/im0rtality/orcaslicer-cli:2.5.4 \
  --load-settings "machine.json;process.json" \
  --load-filaments filament.json \
  --slice 0 --export-3mf sliced.3mf model.stl
```

The G-code is inside `sliced.3mf`. To also get it as a separate file, add `--outputdir` with an existing directory.

The settings files must be complete, with no `inherits` key. The files in [`test/`](test/) are a small working example. OrcaSlicer 2.5 packs its bundled profiles into a binary format, so they cannot be passed as files.

All arguments after the image name go to OrcaSlicer. Use `--help` to list them. The message `XDG_RUNTIME_DIR is invalid` is harmless.

On Linux, add `--user "$(id -u):$(id -g)"` if your user ID is not 1000.

For models from other people, use the command in the next section.

## Untrusted models

A crafted model can exploit a bug in a file parser. Treat the slicer as code that an attacker can control, and restrict the container. Put the model and the profiles in `in/`. The results go to `out/`.

```bash
mkdir -p out
docker run --rm --user "$(id -u):$(id -g)" \
  --network none --read-only --tmpfs /tmp --cap-drop ALL \
  --security-opt no-new-privileges --memory 4g --memory-swap 4g --pids-limit 256 \
  -v "$PWD/in:/in:ro" -v "$PWD/out:/out" \
  ghcr.io/im0rtality/orcaslicer-cli:2.5.4 \
  --load-settings "/in/machine.json;/in/process.json" \
  --load-filaments /in/filament.json \
  --slice 0 --outputdir /out --export-3mf sliced.3mf /in/model.stl
```

- No network, no capabilities, and a read-only root filesystem. Only `/tmp` and `/out` are writable.
- The input mount is read-only. Mount only the files that the job needs.
- Memory and process limits. Large models can need more than 4 GB.

Docker limits neither the run time nor the size of `/out`. Stop jobs that run too long, and watch the disk space. Use a new container and a new output directory for each untrusted model, and treat the output as untrusted too.

## Tags

| Tag | Meaning |
|---|---|
| `2.5.4` | One OrcaSlicer release |
| `2.5` | Newest stable release, while it is a 2.5 version |
| `latest` | Newest stable release |

Images support `linux/amd64` and `linux/arm64`. The oldest supported version is 2.4.0, the first with an upstream arm64 build. The 2.4.x CLI exports 3MF files without thumbnails because of an upstream bug, fixed in 2.5.0.

Tags can move to a rebuilt image. For repeatable output, pin the digest.

## Updates

- **New releases:** a daily workflow looks for a new stable OrcaSlicer release, builds both architectures, and slices a test cube on each. It publishes the release tags only if both pass. It checks each AppImage against the SHA-256 digest that GitHub lists. This detects a damaged download, but not a malicious upstream release.
- **Ubuntu security updates:** the newest release is rebuilt when its image is 30 days old. This does not update libraries inside the OrcaSlicer binary. Only a new OrcaSlicer release does that.
- **Older releases:** only some are published, and they are not rebuilt.
- **Pre-releases:** they are not published automatically.

## Packaging notes

- **Orca needs a display for thumbnails.** Without one, it slices normally and exits 0, but leaves the thumbnails out of the 3MF. The image therefore runs Orca under Xvfb, a virtual display. The G-code is the same either way.
- **`xvfb-run` must not be PID 1.** It waits for a "ready" signal that Xvfb does not send to PID 1, so the container hangs. The image starts it through `tini`. If you override the entrypoint, keep `tini` or add `docker run --init`.
- **The working directory must be writable.** Orca writes a log file there and aborts if it cannot. The default is `/tmp`.

## Build locally

You need Docker, [bats](https://github.com/bats-core/bats-core), and an authenticated `gh`.

```bash
./build.sh 2.5.4 arm64 orcaslicer-cli:dev
IMAGE=orcaslicer-cli:dev VERSION=2.5.4 ARCH=arm64 bats test/image.bats
```

## Changes

Open a pull request. It builds and tests the newest and the oldest supported OrcaSlicer version on both architectures, and publishes nothing. A merge that changes `Dockerfile` or `build.sh` rebuilds and publishes the newest release under its existing tags. The `org.opencontainers.image.revision` label shows the commit that built an image.

To test a branch without a pull request, run the workflow on that branch. Only runs on `main` publish.

## Problems

Report slicing and CLI problems to [OrcaSlicer](https://github.com/OrcaSlicer/OrcaSlicer/issues). Report packaging problems here.

## License

AGPL-3.0, the same as OrcaSlicer. The image contains the license text in `/usr/share/licenses/orcaslicer`. The source for each image is the [upstream tag](https://github.com/OrcaSlicer/OrcaSlicer/tags) with the same version, for example [`v2.5.4`](https://github.com/OrcaSlicer/OrcaSlicer/tree/v2.5.4).

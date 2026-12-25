#!/usr/bin/env bash
# Usage: build.sh <version> <amd64|arm64> <tag>
set -euo pipefail
version="$1" arch="$2" tag="$3"

case "$arch" in
  amd64) asset="OrcaSlicer_Linux_AppImage_Ubuntu2404_V${version}.AppImage" ;;
  arm64) asset="OrcaSlicer_Linux_AppImage_Ubuntu2404_aarch64_V${version}.AppImage" ;;
  *) echo "unsupported architecture: $arch" >&2; exit 1 ;;
esac

digest="$(gh api "repos/OrcaSlicer/OrcaSlicer/releases/tags/v${version}" \
  --jq ".assets[] | select(.name == \"${asset}\") | .digest")"
if [[ "$digest" != sha256:* ]]; then
  echo "no asset with a digest: ${asset}" >&2
  exit 1
fi

labels=()
if [[ -n "${GITHUB_REPOSITORY:-}" ]]; then
  repo="https://github.com/${GITHUB_REPOSITORY}"
  labels=(
    --label "org.opencontainers.image.source=${repo}"
    --label "org.opencontainers.image.url=${repo}"
    --label "org.opencontainers.image.revision=${GITHUB_SHA}"
  )
fi

docker buildx build --load --platform "linux/${arch}" --tag "$tag" \
  --build-arg "ORCA_VERSION=${version}" --build-arg "ORCA_SHA256=${digest#sha256:}" \
  ${labels[@]+"${labels[@]}"} - < "$(dirname "$0")/Dockerfile"

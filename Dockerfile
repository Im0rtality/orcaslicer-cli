# syntax=docker/dockerfile:1
FROM ubuntu:24.04 AS extract
ARG ORCA_VERSION
ARG ORCA_SHA256
ARG TARGETARCH
RUN apt-get update && apt-get install -y --no-install-recommends \
      binutils ca-certificates curl squashfs-tools
# unsquashfs instead of --appimage-extract: the AppImage cannot run under emulation.
RUN set -eu; \
    case "$TARGETARCH" in \
      amd64) arch="" ;; \
      arm64) arch="aarch64_" ;; \
      *) echo "unsupported architecture: $TARGETARCH" >&2; exit 1 ;; \
    esac; \
    curl -fsSL --retry 3 -o /tmp/orca.AppImage \
      "https://github.com/OrcaSlicer/OrcaSlicer/releases/download/v${ORCA_VERSION}/OrcaSlicer_Linux_AppImage_Ubuntu2404_${arch}V${ORCA_VERSION}.AppImage"; \
    echo "${ORCA_SHA256}  /tmp/orca.AppImage" | sha256sum -c -; \
    offset="$(readelf -h /tmp/orca.AppImage | awk '/Start of section headers/{s=$5} /Size of section headers/{z=$5} /Number of section headers/{n=$5} END{print s+z*n}')"; \
    unsquashfs -q -n -o "$offset" -d /opt/orcaslicer /tmp/orca.AppImage; \
    chmod -R a+rX /opt/orcaslicer

FROM ubuntu:24.04
ARG ORCA_VERSION
# libglu1-mesa: only 2.4.x needs it.
# Xvfb: without a display, Orca exits 0 but leaves the thumbnails out of the 3MF.
RUN apt-get update && apt-get upgrade -y && apt-get install -y --no-install-recommends \
      libegl1 libgl1 libglu1-mesa libgstreamer-plugins-base1.0-0 libgtk-3-0t64 \
      libmspack0t64 libopengl0 libsecret-1-0 libsm6 \
      libwebkit2gtk-4.1-0 tini xauth xvfb \
    && rm -rf /var/lib/apt/lists/*
COPY --from=extract /opt/orcaslicer /opt/orcaslicer
COPY LICENSE /usr/share/licenses/orcaslicer/LICENSE
LABEL org.opencontainers.image.title="orcaslicer-cli" \
      org.opencontainers.image.description="Unofficial OrcaSlicer image for command-line use. OrcaSlicer source: https://github.com/OrcaSlicer/OrcaSlicer/tree/v${ORCA_VERSION}" \
      org.opencontainers.image.version="${ORCA_VERSION}" \
      org.opencontainers.image.licenses="AGPL-3.0"
# Orca writes config to $HOME and logs to the working directory. With both in /tmp,
# a read-only container needs only one tmpfs.
ENV HOME=/tmp
WORKDIR /tmp
USER ubuntu
# tini: xvfb-run waits forever for Xvfb when it runs as PID 1.
# -g: stop Orca and Xvfb too, not only xvfb-run.
ENTRYPOINT ["tini", "-g", "--", "xvfb-run", "-a", "/opt/orcaslicer/AppRun"]

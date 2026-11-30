#!/usr/bin/env bash
# Builds the Windows binaries on any machine with Docker.
set -euo pipefail
repo="$(cd "$(dirname "$0")/.." && pwd)"
docker build -t ffmpeg-build-win64 "$repo/windows"
docker run --rm -e BUILD_COMMIT="$(git -C "$repo" rev-parse HEAD 2>/dev/null || echo unknown)" -v "$repo:/repo" \
    ffmpeg-build-win64 bash /repo/windows/build.sh

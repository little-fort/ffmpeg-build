#!/usr/bin/env bash
# Makes the release's source bundle: FFmpeg's signed tarball, the patches, these scripts and each build's configure line
# and toolchain record. Usage: source-bundle.sh <dir with the builds' outputs> <out file>
set -euo pipefail
repo="$(cd "$(dirname "$0")/.." && pwd)"
source "$repo/versions.env"
builds="$1"
target="$2"
name="ffmpeg-$FFMPEG_VERSION-lf$BUILD_REVISION-source"
stage="$(mktemp -d)"
trap 'rm -rf "$stage"' EXIT
mkdir -p "$stage/$name/build-records"
"$repo/common/fetch-ffmpeg.sh" none "$stage/fetch" >/dev/null
cp "$stage/fetch/dl/ffmpeg-$FFMPEG_VERSION.tar.xz" "$stage/fetch/dl/ffmpeg-$FFMPEG_VERSION.tar.xz.asc" "$stage/$name/"
git -C "$repo" archive --format=tar --prefix=scripts/ HEAD | tar -x -C "$stage/$name"
find "$builds" -name 'BUILDINFO-*.txt' -exec cp {} "$stage/$name/build-records/" \;
cat > "$stage/$name/README.txt" <<EOF
The source of the FFmpeg $FFMPEG_VERSION builds released as v$FFMPEG_VERSION-lf$BUILD_REVISION.

ffmpeg-$FFMPEG_VERSION.tar.xz      FFmpeg's release tarball, unmodified (signature: the .asc file, key $FFMPEG_KEY_FPR)
scripts/                    the build scripts; scripts/patches/ holds every change made to FFmpeg's source
build-records/              each build's configure line, toolchain versions and pinned components

To rebuild, see scripts/README.md.
EOF
tar -C "$stage" -cJf "$target" "$name"
echo "wrote $target"

#!/usr/bin/env bash
# Downloads FFmpeg's release tarball, checks its SHA-256 and its signature by FFmpeg's release key, and unpacks it into
# <work dir> with the common patches and then the platform's applied. Usage: fetch-ffmpeg.sh <platform> <work dir>
set -euo pipefail
repo="$(cd "$(dirname "$0")/.." && pwd)"
source "$repo/versions.env"
platform="$1"
work="$2"
tarball="ffmpeg-$FFMPEG_VERSION.tar.xz"
mkdir -p "$work/dl"
cd "$work/dl"
[ -f "$tarball" ] || curl -fsSL -o "$tarball" "https://ffmpeg.org/releases/$tarball"
[ -f "$tarball.asc" ] || curl -fsSL -o "$tarball.asc" "https://ffmpeg.org/releases/$tarball.asc"

if command -v sha256sum >/dev/null; then
    echo "$FFMPEG_SHA256  $tarball" | sha256sum -c -
else
    echo "$FFMPEG_SHA256  $tarball" | shasum -a 256 -c -
fi

# The signature must be good and made by the pinned key, not merely by some key in the file. gpgv needs no agent.
keyring="$(mktemp)"
trap 'rm -f "$keyring"' EXIT
gpg --dearmor < "$repo/keys/ffmpeg-release.asc" > "$keyring"
if ! gpgv --keyring "$keyring" --status-fd 1 "$tarball.asc" "$tarball" 2>/dev/null | grep -q "^\[GNUPG:\] VALIDSIG $FFMPEG_KEY_FPR "; then
    echo "$tarball: no valid signature by $FFMPEG_KEY_FPR" >&2
    exit 1
fi

rm -rf "$work/ffmpeg-$FFMPEG_VERSION"
tar -xf "$tarball" -C "$work"
for p in "$repo/patches/common"/*.patch "$repo/patches/$platform"/*.patch; do
    [ -e "$p" ] || continue
    echo "applying $(basename "$p")"
    patch -d "$work/ffmpeg-$FFMPEG_VERSION" -p1 --forward --quiet < "$p"
done

#!/usr/bin/env bash
# Builds ffmpeg and ffprobe for Apple silicon with VideoToolbox, AudioToolbox and the patches in patches/macos. Needs
# Xcode (DEVELOPER_DIR picks which) and GnuPG. The zip and the build record go to out/.
set -euo pipefail
repo="$(cd "$(dirname "$0")/.." && pwd)"
source "$repo/versions.env"
work="$repo/work/macos"
out="$repo/out"
name="ffmpeg-$FFMPEG_VERSION-lf$BUILD_REVISION-macos-arm64-lgpl"
mkdir -p "$work" "$out/logs"

# Runs a noisy step with its output in out/logs/<name>.log; on failure, prints the end of that log.
step() {
    local log="$out/logs/$1.log"
    shift
    if ! "$@" > "$log" 2>&1; then
        echo "failed: $* (end of $log follows)" >&2
        tail -n 60 "$log" >&2
        [ -f "$work/ffmpeg-$FFMPEG_VERSION/ffbuild/config.log" ] && tail -n 40 "$work/ffmpeg-$FFMPEG_VERSION/ffbuild/config.log" >&2
        exit 1
    fi
}

"$repo/common/fetch-ffmpeg.sh" macos "$work"
src="$work/ffmpeg-$FFMPEG_VERSION"
# --disable-autodetect: nothing is picked up from the build machine (Homebrew's libraries included), threads included.
configure_args=(
    --prefix="$work/install" --arch=arm64 --cc=clang
    --extra-cflags="-mmacosx-version-min=$MACOS_MIN" --extra-ldflags="-mmacosx-version-min=$MACOS_MIN"
    --disable-autodetect --disable-debug --disable-doc --disable-ffplay --enable-static --disable-shared
    --disable-indevs --enable-indev=lavfi --disable-outdevs
    --enable-pthreads
    --enable-videotoolbox --enable-audiotoolbox
)
configure() { (cd "$src" && ./configure "${configure_args[@]}"); }
step ffmpeg-configure configure
step ffmpeg-make make -C "$src" -j"$(sysctl -n hw.ncpu)"
step ffmpeg-install make -C "$src" install

"$repo/common/check-build.sh" "$src" macos
"$repo/common/check-deps.sh" macos "$work/install/bin/ffmpeg" "$work/install/bin/ffprobe"

stage="$work/stage/$name"
rm -rf "$work/stage"
mkdir -p "$stage/bin" "$stage/LICENSES"
cp "$work/install/bin/ffmpeg" "$work/install/bin/ffprobe" "$stage/bin/"
cp "$src/COPYING.LGPLv2.1" "$stage/LICENSES/FFmpeg-COPYING.LGPLv2.1.txt"
cp "$src/LICENSE.md" "$stage/LICENSES/FFmpeg-LICENSE.md"
record="$stage/BUILDINFO-macos-arm64.txt"
{
    echo "FFmpeg $FFMPEG_VERSION, build lf$BUILD_REVISION, macos-arm64 (macOS $MACOS_MIN or later)"
    echo "Scripts: ${BUILD_COMMIT:-unknown}"
    echo "Built: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo
    echo "Patches:"
    for p in "$repo/patches/macos"/*.patch; do echo "  $(basename "$p") $(shasum -a 256 "$p" | cut -d' ' -f1)"; done
    echo
    echo "Configure:"
    printf '  %s\n' "${configure_args[@]}"
    echo
    echo "Toolchain:"
    xcodebuild -version | sed 's/^/  /'
    clang --version | head -n 1 | sed 's/^/  /'
    echo "  macOS $(sw_vers -productVersion) $(uname -m)"
} > "$record"
cp "$record" "$out/"
(cd "$work/stage" && rm -f "$out/$name.zip" && zip -qry "$out/$name.zip" "$name")
echo "wrote $out/$name.zip"

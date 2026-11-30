#!/usr/bin/env bash
# Builds ffmpeg.exe and ffprobe.exe for 64-bit Windows, inside the image from windows/Dockerfile, with this repository
# mounted at /repo. The zip and the build record go to /repo/out.
set -euo pipefail
repo=/repo
source "$repo/versions.env"
work=/build
deps=/opt/deps
out="$repo/out"
name="ffmpeg-$FFMPEG_VERSION-lf$BUILD_REVISION-win64-lgpl"
mkdir -p "$work" "$deps" "$out"
jobs="$(nproc)"
mkdir -p "$out/logs"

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

# Clones a tag shallowly and fails unless it is the pinned commit.
clone() {
    git -c advice.detachedHead=false clone --quiet --depth 1 --branch "$2" "${@:5}" "$1" "$4" 2>&1 | grep -v "is not a commit" || true
    if [ "$(git -C "$4" rev-parse HEAD)" != "$3" ]; then
        echo "$1 $2 is not $3" >&2
        exit 1
    fi
}

# nv-codec-headers: headers and a pkg-config file only (FFmpeg loads the driver's libraries at run time).
clone "$NVCODEC_REPO" "$NVCODEC_TAG" "$NVCODEC_COMMIT" "$work/nvcodec"
step nvcodec make -C "$work/nvcodec" PREFIX="$deps" install

# AMF: only its public headers (the repository also carries large binaries).
clone "$AMF_REPO" "$AMF_TAG" "$AMF_COMMIT" "$work/amf" --filter=blob:none --sparse
git -C "$work/amf" sparse-checkout set amf/public/include
mkdir -p "$deps/include/AMF"
cp -r "$work/amf/amf/public/include/." "$deps/include/AMF/"

# libvpl, Intel's Quick Sync dispatcher, static (after BtbN's 50-onevpl.sh).
clone "$LIBVPL_REPO" "$LIBVPL_TAG" "$LIBVPL_COMMIT" "$work/libvpl"
sed -i 's/^#if _MSC_VER < 1400$/#if defined(_MSC_VER) \&\& _MSC_VER < 1400/' "$work/libvpl/libvpl/src/windows/mfx_dispatcher_defs.h"
step libvpl-configure cmake -S "$work/libvpl" -B "$work/libvpl/build" -GNinja -DCMAKE_TOOLCHAIN_FILE="$repo/windows/toolchain.cmake" \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$deps" -DCMAKE_INSTALL_LIBDIR=lib \
    -DBUILD_SHARED_LIBS=OFF -DBUILD_TESTS=OFF -DBUILD_EXAMPLES=OFF
step libvpl-build ninja -C "$work/libvpl/build" install
echo "Libs.private: -lstdc++" >> "$deps/lib/pkgconfig/vpl.pc"

"$repo/common/fetch-ffmpeg.sh" win64 "$work"
src="$work/ffmpeg-$FFMPEG_VERSION"
# --disable-autodetect: nothing is picked up from the build machine, threads included, so each part is named here.
configure_args=(
    --prefix="$work/install"
    --target-os=mingw32 --arch=x86_64 --cross-prefix=x86_64-w64-mingw32- --enable-cross-compile
    --pkg-config=pkg-config --pkg-config-flags=--static
    --extra-cflags="-I$deps/include" --extra-ldflags="-L$deps/lib -static"
    --disable-autodetect --disable-debug --disable-doc --disable-ffplay --enable-static --disable-shared
    --disable-indevs --enable-indev=lavfi --disable-outdevs
    --enable-w32threads
    --enable-ffnvcodec --enable-cuda --enable-cuda-llvm --enable-nvenc
    --enable-libvpl
    --enable-amf
    --enable-mediafoundation --enable-d3d11va --enable-d3d12va --enable-dxva2
)
configure() { (cd "$src" && PKG_CONFIG_LIBDIR="$deps/lib/pkgconfig" ./configure "${configure_args[@]}"); }
step ffmpeg-configure configure
step ffmpeg-make make -C "$src" -j"$jobs"
step ffmpeg-install make -C "$src" install

"$repo/common/check-build.sh" "$src" win64
"$repo/common/check-deps.sh" win64 "$work/install/bin/ffmpeg.exe" "$work/install/bin/ffprobe.exe"

# The zip: the programs, their licences and the build record.
stage="$work/stage/$name"
mkdir -p "$stage/bin" "$stage/LICENSES"
cp "$work/install/bin/ffmpeg.exe" "$work/install/bin/ffprobe.exe" "$stage/bin/"
cp "$src/COPYING.LGPLv2.1" "$stage/LICENSES/FFmpeg-COPYING.LGPLv2.1.txt"
cp "$src/LICENSE.md" "$stage/LICENSES/FFmpeg-LICENSE.md"
cp "$work/libvpl/LICENSE" "$stage/LICENSES/libvpl-LICENSE.txt"
cp "$work/amf/LICENSE.txt" "$stage/LICENSES/AMF-LICENSE.txt"
sed -n '1,/\*\//p' "$deps/include/ffnvcodec/nvEncodeAPI.h" > "$stage/LICENSES/nv-codec-headers-LICENSE.txt"
cp /usr/share/doc/mingw-w64-x86-64-dev/copyright "$stage/LICENSES/mingw-w64-copyright.txt"
record="$stage/BUILDINFO-win64.txt"
{
    echo "FFmpeg $FFMPEG_VERSION, build lf$BUILD_REVISION, win64"
    echo "Scripts: ${BUILD_COMMIT:-unknown}"
    echo "Built: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo
    echo "Components: nv-codec-headers $NVCODEC_TAG ($NVCODEC_COMMIT), AMF $AMF_TAG ($AMF_COMMIT), libvpl $LIBVPL_TAG ($LIBVPL_COMMIT)"
    echo
    echo "Configure:"
    printf '  %s\n' "${configure_args[@]}"
    echo
    echo "Toolchain:"
    x86_64-w64-mingw32-gcc --version | head -n 1
    clang --version | head -n 1
    echo
    echo "Packages:"
    dpkg-query -W -f='  ${Package} ${Version}\n' mingw-w64 mingw-w64-x86-64-dev gcc-mingw-w64-x86-64-posix g++-mingw-w64-x86-64-posix binutils-mingw-w64-x86-64 clang llvm nasm cmake
} > "$record"
cp "$record" "$out/"
(cd "$work/stage" && rm -f "$out/$name.zip" && zip -qr "$out/$name.zip" "$name")
echo "wrote $out/$name.zip"

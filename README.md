# ffmpeg-build

LGPL builds of [FFmpeg](https://ffmpeg.org) used by Little Fort Software's products, with the scripts that make them
and the exact source they come from.

## What a release contains
- `ffmpeg-<version>-win64-lgpl.zip`: `ffmpeg.exe` and `ffprobe.exe` for 64-bit Windows.
- `ffmpeg-<version>-macos-arm64-lgpl.zip`: `ffmpeg` and `ffprobe` for Apple silicon, macOS 15.0 or later.
- `ffmpeg-<version>-source.tar.xz`: everything the binaries were built from: FFmpeg's signed release tarball, our
  patches, these scripts, each build's configure line and toolchain versions.
- `SHA256SUMS`.

## Licence
The binaries are FFmpeg, licensed under the GNU LGPL version 2.1 or later. They are built without `--enable-gpl`,
`--enable-version3` and `--enable-nonfree`, and link no GPL library. Each zip's `LICENSES` folder holds the
licences of FFmpeg and of the components built into it. The scripts in this repository are MIT-licensed (`LICENSE`);
parts derive from [BtbN/FFmpeg-Builds](https://github.com/BtbN/FFmpeg-Builds).

## What the builds include
- **Windows:** NVIDIA NVENC and the CUDA filters (nv-codec-headers `n13.0.19.1`, so NVIDIA driver 570 or newer),
  Intel Quick Sync (libvpl), AMD AMF, Media Foundation, D3D11VA, D3D12VA and DXVA2. Cross-compiled with mingw-w64.
- **macOS:** VideoToolbox and AudioToolbox, with one patch of its own (`patches/macos/`): the VideoToolbox H.264
  encoder reads its own SEI messages correctly, so it can carry closed captions instead of failing at the first
  captioned keyframe.
- **Both:** two patches (`patches/common/`):
  - the `movie` filter source skips a packet its decoder rejects as invalid data, as the ffmpeg tool's own decoding
    does, instead of ending the source at a broadcast's first corrupt picture;
  - the closed caption decoder's real-time mode stamps each event with the time of the change it shows, not the time
    of the change before it.

Nothing is detected from the build machine (`--disable-autodetect`): every component is listed in the scripts, and
each build is checked for the components it must have and for dynamic libraries outside the operating system.

## Building
- Windows, on any machine with Docker: `windows/build-in-docker.sh`. Output in `out/`.
- macOS, on Apple silicon with Xcode and GnuPG: `macos/build.sh`. Output in `out/`.
- The pinned versions and checksums are in `versions.env`. The GitHub workflow builds both and publishes a release for
  each `v*` tag.

# The Windows cross-build environment: Ubuntu 26.04's mingw-w64 (13.0) with GCC's POSIX-thread variant, and clang for
# FFmpeg's CUDA filters (compiled to PTX). The image is pinned by digest; build.sh records the package versions.
FROM ubuntu:26.04@sha256:d66b366dac61b575bee2aef07e9c26e8070096fbe84a3d4d3eb0da069b5d76db
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        build-essential pkgconf nasm cmake ninja-build git ca-certificates curl xz-utils gpg gpgv patch zip \
        mingw-w64 gcc-mingw-w64-x86-64-posix g++-mingw-w64-x86-64-posix binutils-mingw-w64-x86-64 \
        clang llvm \
    && rm -rf /var/lib/apt/lists/* \
    && update-alternatives --set x86_64-w64-mingw32-gcc /usr/bin/x86_64-w64-mingw32-gcc-posix \
    && update-alternatives --set x86_64-w64-mingw32-g++ /usr/bin/x86_64-w64-mingw32-g++-posix

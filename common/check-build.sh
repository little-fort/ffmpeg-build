#!/usr/bin/env bash
# Fails unless a configured FFmpeg tree has every component the products use (required-common.txt and
# required-<platform>.txt) and none of the licence flags. Usage: check-build.sh <configured source dir> <platform>
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
build="$1"
platform="$2"
fail=0
for list in "$here/required-common.txt" "$here/required-$platform.txt"; do
    while read -r name; do
        case "$name" in '' | '#'*) continue ;; esac
        if ! grep -qE "^#define $name 1$" "$build/config.h" "$build/config_components.h"; then
            echo "missing: $name" >&2
            fail=1
        fi
    done < "$list"
done
for name in CONFIG_GPL CONFIG_VERSION3 CONFIG_NONFREE; do
    if ! grep -qE "^#define $name 0$" "$build/config.h"; then
        echo "licence flag set: $name" >&2
        fail=1
    fi
done
[ "$fail" = 0 ] && echo "components: all present; LGPL"
exit "$fail"

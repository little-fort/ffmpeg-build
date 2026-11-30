#!/usr/bin/env bash
# Lists each binary's dynamic dependencies and fails on any outside the operating system, so a build never needs a
# library the user does not have. Usage: check-deps.sh <win64|macos> <binary>...
set -euo pipefail
platform="$1"
shift
fail=0
for bin in "$@"; do
    echo "$(basename "$bin"):"
    if [ "$platform" = win64 ]; then
        for dll in $(x86_64-w64-mingw32-objdump -p "$bin" | sed -n 's/^[[:space:]]*DLL Name: //p'); do
            echo "  $dll"
            case "$(echo "$dll" | tr '[:upper:]' '[:lower:]')" in
                kernel32.dll | user32.dll | gdi32.dll | advapi32.dll | bcrypt.dll | ole32.dll | oleaut32.dll | shell32.dll | \
                    shlwapi.dll | ws2_32.dll | secur32.dll | crypt32.dll | ncrypt.dll | psapi.dll | msvcrt.dll | ucrtbase.dll | \
                    mfplat.dll | mf.dll | mfuuid.dll | strmiids.dll | d3d11.dll | d3d12.dll | dxgi.dll | api-ms-win-*) ;;
                *)
                    echo "  ^ not part of Windows" >&2
                    fail=1
                    ;;
            esac
        done
    else
        while read -r lib; do
            echo "  $lib"
            case "$lib" in
                /usr/lib/* | /System/Library/*) ;;
                *)
                    echo "  ^ not part of macOS" >&2
                    fail=1
                    ;;
            esac
        done < <(otool -L "$bin" | tail -n +2 | awk '{print $1}')
    fi
done
exit "$fail"

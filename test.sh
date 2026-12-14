#!/bin/bash
# Non-device tests. Only synthetic inputs and the installed Xcode SDKs are used.
set -euo pipefail
umask 077
cd "$(dirname "$0")"
tmp=$(mktemp -d /private/tmp/fm24-check.XXXXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
export CLANG_MODULE_CACHE_PATH="$tmp/Cache"

for file in ./*.sh; do bash -n "$file"; done
plutil -lint shim/Info-ios.plist shim/entitlements.plist
/usr/bin/python3 -I -B tests/test_tools.py

xcrun --sdk macosx clang -Ishim/overrides -O2 -Wall -Wextra -Werror -std=c99 \
    tests/test_bc.c -o "$tmp/texture"
"$tmp/texture"
xcrun --sdk macosx clang -O1 -arch arm64 -mcpu=apple-m1 -DVECTOR_TEST \
    shim/overrides/AppKit_Vector.m -o "$tmp/vector"
"$tmp/vector"
xcrun --sdk macosx clang -fobjc-arc -framework Foundation tools/macinfo.m -o "$tmp/macinfo"
xcrun --sdk iphoneos clang -target arm64-apple-ios17 -mcpu=apple-a12 \
    -fobjc-arc -O1 -fsyntax-only shim/overrides/*.m
if [[ "${1:-}" == "--metal" ]]; then
    xcrun --sdk macosx clang -Ishim/overrides -O2 -Wall -Wextra -Werror -fobjc-arc \
        -framework Foundation -framework Metal tests/test_metal.m -o "$tmp/metal"
    "$tmp/metal"
fi
echo "Source checks passed."

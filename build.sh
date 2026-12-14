#!/bin/bash
# Prepare a personal device build. Nothing is installed or uploaded here.
set -euo pipefail
umask 077

if [[ $# != 1 || ! -d "$1" || "$1" != *.app ]]; then
    echo 'Usage: bash build.sh "/path/to/Debug-iphoneos/Development.app"' >&2
    exit 2
fi
development=$1
[[ "$development" == /* ]] || development="$PWD/$development"
game_root=${FM24_HOME:-"$HOME/Library/Application Support/Steam/steamapps/common/Football Manager 2024"}
[[ "$game_root" == /* ]] || game_root="$PWD/$game_root"
game="$game_root/fm.app"
cd "$(dirname "$0")"

if [[ $(uname -m) != arm64 ]] || ! xcrun --sdk iphoneos --show-sdk-path >/dev/null; then
    echo 'Use a native Apple silicon shell and select full Xcode with the iOS SDK.' >&2
    exit 2
fi
if [[ ! -f "$game/Contents/MacOS/fm" || ! -d "$game_root/data" ]]; then
    echo 'Set FM24_HOME to the Steam installation folder containing fm.app and data.' >&2
    exit 2
fi
checksum=$(shasum -a 256 "$game/Contents/MacOS/fm" | cut -d' ' -f1)
if [[ "$checksum" != f0ba078c384f1095320ed4059a18fe4de4701cae5661a117417b2624d12b16e2 ]]; then
    echo 'Unsupported game executable. Expected the Steam Mac 24.4.2 build 2081827.' >&2
    exit 2
fi

# Keep all generated code, profiles, source assets and caches outside the checkout.
private=$(mktemp -d /private/tmp/fm24-ipad.XXXXXXXX)
dest="$private/work"
mkdir "$dest"
trap 'rm -rf -- "$dest"; rmdir "$private" 2>/dev/null || true' EXIT
export CLANG_MODULE_CACHE_PATH="$dest/Cache"
/usr/bin/python3 -I -B prepare.py "$development" "$dest"
bid=$(plutil -extract CFBundleIdentifier raw "$development/Info.plist")
TEAM=$(plutil -extract com\\.apple\\.developer\\.team-identifier raw "$dest/lab.plist")
IDENTITY=$(cat "$dest/identity")
test -n "$TEAM" && test -n "$IDENTITY" && test -n "$bid" || exit 1
export TEAM IDENTITY
/usr/bin/python3 -I -B -u tools/convert_app.py "$game" "$dest/FM24.app" "$bid" --profile "$dest/profile" \
    --exclude Frameworks/Breakpad.framework/Versions/A/Resources/Inspector \
    --exclude Frameworks/Breakpad.framework/Versions/A/Resources/crash_report_sender.app
bash icon.sh "$dest" "$game"
bash flatten.sh "$dest"
bash compare.sh "$dest" "$game"
test "$(plutil -extract CFBundleIdentifier raw "$dest/FM24.app/Info.plist")" = "$bid"
mv "$dest/FM24.app" "$private/FM24.app"
printf 'Verified private device build at %s/FM24.app\n' "$private"

#!/bin/bash
set -eu
dest="$1"
sourceDir="$2/Contents"
for rel in fm Frameworks/libsteam_api.dylib Frameworks/libEOSSDK-Mac-Shipping.dylib Frameworks/libbidstack-cpp-sdk.dylib Frameworks/Breakpad.framework/Breakpad Frameworks/Breakpad.framework/Resources/breakpadUtilities.dylib; do
  src="$sourceDir/${rel/Breakpad.framework\//Breakpad.framework/Versions/A/}"
  if [[ "$rel" = "fm" ]]; then src="$sourceDir/MacOS/fm"; fi
  echo "$rel"
  if [[ "$(lipo -archs "$src")" != "arm64" ]]; then
    lipo "$src" -thin arm64 -output "$dest/reference.arm64"
    src="$dest/reference.arm64"
  fi
  case "$rel" in
    */Breakpad) to=Frameworks/libBreakpad.dylib ;;
    */breakpadUtilities.dylib) to=Frameworks/breakpadUtilities.dylib ;;
    *) to="$rel" ;;
  esac
  /usr/bin/python3 -I compare.py "$src" "$dest/FM24.app/$to"
done

#!/bin/bash
set -euo pipefail
out="$1"
dest="$1"
app="$dest/FM24.app"
fw="$app/Frameworks/Breakpad.framework"
identity=$(cat "$out/identity")
if test -d "$fw"; then
  mv "$fw" "$dest/Breakpad.framework"
  cp "$dest/Breakpad.framework/Breakpad" "$app/Frameworks/libBreakpad.dylib"
  cp "$dest/Breakpad.framework/Resources/breakpadUtilities.dylib" "$app/Frameworks/breakpadUtilities.dylib"
  install_name_tool -id @rpath/breakpadUtilities.dylib "$app/Frameworks/breakpadUtilities.dylib"
  install_name_tool -id @rpath/libBreakpad.dylib -change @executable_path/Frameworks/Breakpad.framework/Resources/breakpadUtilities.dylib @rpath/breakpadUtilities.dylib "$app/Frameworks/libBreakpad.dylib"
  install_name_tool -change @executable_path/Frameworks/Breakpad.framework/Breakpad @rpath/libBreakpad.dylib "$app/fm"
  codesign -f --timestamp=none -s "$identity" "$app/Frameworks/libBreakpad.dylib" "$app/Frameworks/breakpadUtilities.dylib"
fi
codesign -f --timestamp=none -s "$identity" --entitlements "$out/lab.plist" "$app"
codesign --verify --deep --strict "$app"

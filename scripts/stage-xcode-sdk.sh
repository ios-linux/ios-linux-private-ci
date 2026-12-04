#!/usr/bin/env bash
set -euo pipefail

app=/Applications/Xcode_27.2.app
export DEVELOPER_DIR="$app/Contents/Developer"
out="$RUNNER_TEMP/input"
mkdir -m 700 "$out"
xcodebuild -version | tee "$RUNNER_TEMP/xcode-version.txt"
grep -Fx 'Xcode 27.2' "$RUNNER_TEMP/xcode-version.txt"
grep -Fx 'Build version 27B52' "$RUNNER_TEMP/xcode-version.txt"
[[ "$(uname -m)" == arm64 ]]

# Use the union of SDK inputs consumed by xtool 1.24.0 and xcross v2.1.3.
cd "$app"
paths=(Contents/Info.plist Contents/version.plist)
for platform in iPhoneOS iPhoneSimulator MacOSX; do
  root="Contents/Developer/Platforms/$platform.platform"
  paths+=("$root/Info.plist" "$root/Developer/SDKs")
  for subtree in Library/Frameworks Library/PrivateFrameworks usr/lib; do
    path="$root/Developer/$subtree"
    if [[ -d "$path" ]]; then
      paths+=("$path")
    fi
  done
done
toolchain=Contents/Developer/Toolchains/XcodeDefault.xctoolchain
paths+=("$toolchain/Info.plist" "$toolchain/usr/lib/swift")
for subtree in lib/swift_static lib/clang include lib/swift-5.5/iphoneos \
  lib/swift-5.5/iphonesimulator lib/swift-6.2/iphoneos lib/swift-6.2/iphonesimulator; do
  path="$toolchain/usr/$subtree"
  if [[ -d "$path" ]]; then
    paths+=("$path")
  fi
done
export COPYFILE_DISABLE=1
/usr/bin/time -p tar -cf - "${paths[@]}" | zstd -T2 -3 -o "$out/xcode-sdk-input.tar.zst"
cd "$out"
shasum -a 256 xcode-sdk-input.tar.zst | tee sdk.sha256
bytes=$(stat -f %z xcode-sdk-input.tar.zst)
printf 'sdk_archive_bytes=%s\n' "$bytes"
test "$bytes" -le 350000000

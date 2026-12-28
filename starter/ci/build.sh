#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
: "${THEOS:?Set THEOS to a Theos checkout with its submodules}"
out=$PWD/build
mkdir -p "$out"
work=$(mktemp -d "$out/run.XXXXXXXX")
mkdir -p "$work/Payload" "$work/artifacts"

xcodebuild -version
xcrun --sdk iphoneos --show-sdk-version
xcodebuild -project app/TweakMod.xcodeproj -target TweakMod -configuration Release \
    -sdk iphoneos ARCHS=arm64 CODE_SIGNING_ALLOWED=NO \
    CONFIGURATION_BUILD_DIR="$work/Payload" OBJROOT="$work/objects" build
(
    cd "$work"
    /usr/bin/zip -qry artifacts/TweakMod-unsigned.ipa Payload/TweakMod.app
)

make -C marker package FINALPACKAGE=1 THEOS_PACKAGE_DIR="$work/artifacts"
python3 ci/check.py "$work/artifacts"
(
    cd "$work/artifacts"
    shasum -a 256 ./*.ipa ./*.deb > SHA256SUMS
)
if [[ -e "$out/artifacts" ]]; then
    mv "$out/artifacts" "$work/previous-artifacts"
fi
mv "$work/artifacts" "$out/artifacts"

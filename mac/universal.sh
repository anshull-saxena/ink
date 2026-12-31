#!/bin/bash
# Requires both rustup Apple targets and a macOS SDK.
set -eu
cd "$(dirname "$0")/.."
export MACOSX_DEPLOYMENT_TARGET=13.0
mac/build.sh
for arch in aarch64 x86_64; do
  cargo build --locked --offline --release --lib --target "$arch-apple-darwin"
  cpu=$arch
  if [[ $cpu == aarch64 ]]; then cpu=arm64; fi
  swiftc -O -swift-version 5 -target "$cpu-apple-macosx13.0" -import-objc-header ink.h mac/*.swift "target/$arch-apple-darwin/release/libink_dictation.a" -o "target/Ink-$cpu"
done
lipo -create target/Ink-arm64 target/Ink-x86_64 -output dist/Ink.app/Contents/MacOS/Ink
codesign --force -s - dist/Ink.app
codesign --verify --strict dist/Ink.app

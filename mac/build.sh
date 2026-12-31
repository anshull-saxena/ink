#!/bin/bash
# Local, ad-hoc signed development bundle. Provision the pinned setup assets separately.
set -eu
cd "$(dirname "$0")/.."
cargo build --release --locked --offline --lib
contents=dist/Ink.app/Contents
mkdir -p "$contents/MacOS" "$contents/Resources" dist/Setup
python3 Scripts/packs.py
cp mac/Info.plist "$contents/"
cp mac/Ink.icns "$contents/Resources/"
cp vendor/tinyasr/LICENSE "$contents/Resources/TinyASR-LICENSE"
cp vendor/tinyasr/README.md "$contents/Resources/TinyASR-NOTICES.txt"
swiftc -O -swift-version 5 -import-objc-header ink.h mac/*.swift target/release/libink_dictation.a -o "$contents/MacOS/Ink"
codesign --force -s - dist/Ink.app

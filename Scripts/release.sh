#!/bin/bash
# Package the explicitly listed binaries; never glob dist (which may contain test tools).
set -eu
cd "$(dirname "$0")/.."
release=$PWD/dist/release
mkdir -p "$release"
export COPYFILE_DISABLE=1
case $1 in
  setup) python3 Scripts/packs.py; (cd dist; zip -q -X "$release/Ink-Setup.zip" Setup/{en,hi}.tzf LICENSE NOTICE.md TinyASR-LICENSE TinyASR-README.md) ;;
  mac) codesign --verify --strict dist/Ink.app; for cpu in arm64 x86_64; do /usr/bin/lipo dist/Ink.app/Contents/MacOS/Ink -verify_arch "$cpu"; done; (cd dist && zip -q -X -r "$release/Ink-macOS.zip" Ink.app) ;;
  windows) (cd dist && zip -q -X "$release/Ink-Windows-x86_64.zip" Ink.exe) ;;
  linux) for arch in x86_64 aarch64; do
      dir="dist/ink-linux-$arch"
      chmod 755 "$dir/ink"
      (cd "$dir" && zip -q -X "$release/Ink-Linux-$arch.zip" ink)
    done ;;
  *) exit 1 ;;
esac

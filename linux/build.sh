#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
python3 Scripts/packs.py
cargo build --locked --offline --lib --release
linux/link.sh

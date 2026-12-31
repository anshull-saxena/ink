#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
mkdir -p dist
cc -O2 -Wall -Wextra -Wno-unused-parameter -Wno-deprecated-declarations -fstack-protector-strong -o dist/ink linux/main.c target/release/libink_dictation.a $(pkg-config --cflags --libs gtk+-3.0 x11 xi xtst libpulse-simple) -ldl -lpthread -lm -s

#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
python3 Scripts/packs.py
cargo build --locked --offline --release --lib --target x86_64-pc-windows-gnu
cc=x86_64-w64-mingw32-gcc
rc=x86_64-w64-mingw32-windres
if ! command -v "$cc" >/dev/null; then cc=gcc; fi
if ! command -v "$rc" >/dev/null; then rc=windres; fi
[[ $("$cc" -dumpmachine) == x86_64-w64-* ]] || exit 1
(cd windows && "$rc" ink.rc -O coff -o ../target/ink.res.o)
"$cc" -std=c11 -Wall -Wextra -Wno-unused-parameter -O2 -static -finput-charset=UTF-8 -municode -mwindows -s windows/main.c target/ink.res.o target/x86_64-pc-windows-gnu/release/libink_dictation.a -o dist/Ink.exe -lwinmm -lgdi32 -lcomctl32 -lbcrypt -lntdll -luserenv -lws2_32 -ldbghelp -lsynchronization -lm

# Build Ink

Developer preview. Use a recent stable Rust toolchain (edition 2024), Python 3.10+ and Git. There is no Electron or npm step. Start from a native checkout, not a source archive of OpenWhispr.

```sh
git clone https://github.com/anshull-saxena/ink.git
cd ink
cargo test --workspace --locked --offline
python3 Scripts/packs.py --fetch
```

The last command fetches **two** quantized packs (~62 MiB compressed total) from a pinned Hugging Face revision. Verify the [source and hashes](Scripts/packs.py). The build reads these from `packs/` and stages the verified, expanded files under `dist/Setup`. One is installed at a time; changing the language in the menu installs the other from `Setup`. The running app has no downloader. To build offline, supply `packs/en.tzf.gz` and `packs/hi.tzf.gz` from the same revision and omit `--fetch`.

## macOS (Apple Silicon)

Install Xcode Command Line Tools with `xcode-select --install` if needed. Run:

```sh
mac/build.sh
open dist/Ink.app
```

This is a local ad-hoc signed build, not a notarized release. Leave `Setup` beside the app until setup completes. Grant Microphone and Accessibility to Ink, then quit and reopen. A rebuild or move can invalidate permissions.

## Windows 10/11 x64

Use Git Bash or an MSYS2 UCRT64 shell with Python 3 and Rust on PATH. Install the 64-bit MinGW-w64 toolchain (`pacman -S mingw-w64-ucrt-x86_64-toolchain` in MSYS2). Confirm `x86_64-w64-mingw32-gcc` and `x86_64-w64-mingw32-windres` are available. Alternatively cross-compile with LLVM-MinGW on a Mac or Linux host.

```sh
rustup target add x86_64-pc-windows-gnu
windows/build.sh
```

Open `dist/Ink.exe` with `dist/Setup` beside it. No administrator privileges are required. Enable Windows desktop microphone access.

## Linux (Debian/Ubuntu, X11)

Use an Xorg session with PulseAudio or PipeWire’s PulseAudio service. XWayland alone cannot provide global shortcuts and reliable insertion into native Wayland clients.

```sh
sudo apt install build-essential pkg-config libgtk-3-dev libxi-dev libxtst-dev libpulse-dev
linux/build.sh
./dist/ink
```

The Linux binary links to system libraries. Build on the target CPU and distribution. No root access or input-device groups are needed to run Ink.

## After launch

See the [first-run guide](docs/setup.md). Keep the sibling `Setup` directory if you want to change the language later. Keep the notices when redistributing. Build outputs and speech weights are intentionally not committed.

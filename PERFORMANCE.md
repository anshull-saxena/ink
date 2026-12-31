# What we measured

These are warm measurements of short **synthetic** sentences. They are not accuracy scores, estimates for an older laptop or results for mixed-language speech. The test clips aren't shipped with Ink.

## Decoder • Apple M5 Pro, macOS, four threads

The [Rust probe](examples/probe.rs) loads once, then makes five independent sessions. It feeds audio faster than real time, in 20 ms chunks. Speed includes finalization; it excludes loading, audio hardware, permissions and typing.

| Input | Audio | Model load (once) | Median speed | Median finish | Max process RSS |
| --- | ---: | ---: | ---: | ---: | ---: |
| English | 4.72 s | 127 ms | 20.93× | 63 ms | 107.2 MiB |
| Hindi | 3.23 s | 167 ms | 26.25× | 60 ms | 94.2 MiB |

- English speeds: 22.18, 20.93, 20.86, 20.27, 21.77×. Finish: 62.91, 62.31, 66.21, 68.07, 59.58 ms. Median **62.91 ms** (about 63 ms).
- Hindi speeds: 25.53, 25.67, 26.25, 27.06, 27.03×. Finish: 59.59, 63.65, 61.56, 57.95, 58.57 ms.
- First partial appeared after feeding 640 ms of audio in both cases. This is **audio position**, not wall-clock first-token latency. Ink doesn't type partials.

### Reproduce with your own audio

After [staging the installer packs](INSTALL.md), supply 16 kHz mono little-endian float32 samples with **no WAV header**. For example, with FFmpeg as a test tool only:

```sh
ffmpeg -i example.wav -ar 16000 -ac 1 -f f32le example.raw
cargo build --release --locked --offline --example probe
/usr/bin/time -l target/release/examples/probe dist/Setup/en.tzf en example.raw
```

Use `hi.tzf hi` for Hindi. GNU time uses `-v` instead of `-l`. The probe prints the transcript to stdout; use non-sensitive material.

## Linux • shortcut to text

Debian 12 ARM64 under virtualization on the Mac. Xvfb, PulseAudio monitor, Ink and a separate GTK entry in a container capped at **512 MiB**. The host kernel and VM are outside that limit. After a warm-up, `xdotool` held Ctrl+Super, `paplay` fed the English sample through the monitor, and the harness waited 230 ms after playback before releasing. Timings run from immediately before issuing release to the GTK entry’s `changed` event. That 230 ms of trailing silence is **not** included.

| Trial | 1 | 2 | 3 | 4 | 5 |
| --- | ---: | ---: | ---: | ---: | ---: |
| Release to text, ms | 137.4 | 204.2 | 135.7 | 118.2 | 101.4 |

Median **135.7 ms**. Peak Ink RSS **102.4 MiB** (`VmHWM`, 104812 KiB). All five insertions were “Please send the revised presentation to the design team before our meeting tomorrow morning.” No out-of-memory kills. The X11 clipboard briefly carries the transcript and restores asynchronously after the measured interval.

## What still needs testing

The Windows x64 replay executable decoded both samples under Wine 10 and CPU emulation. That isn't representative of Windows latency. Native Win32 and AppKit hold-to-paste timings, real voices, mixed accents, long recordings, battery draw, idle CPU, noisy microphones and physical 512 MB PCs remain unmeasured. No p95 claim from five runs. [Help test](CONTRIBUTING.md).

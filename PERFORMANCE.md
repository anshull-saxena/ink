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

## Decoder on a quiet Mac • 100 runs

31 December 2026, Ink 0.1.4, Apple M5 Pro on mains power, four threads. Twenty clips of 2.4 to 6.3 seconds: ten made-up sentences, each read by the macOS voices Samantha (US English) and Rishi (Indian English). Five sessions per clip with the [Rust probe](examples/probe.rs).

| | Quiet Mac | Same Mac, busy |
| --- | ---: | ---: |
| Finish after the last audio, median | **53 ms** | 145 ms |
| 95 of 100 runs within | 74 ms | 199 ms |
| Slowest run | **78 ms** | 332 ms |
| Speed, median | **25.9×** | 10.1× |

For the quiet run we paused a virtual machine, a local model server and two other speech benchmarks. macOS’s own background work kept running. The busy run had all of them going. Finish time excludes the microphone, focus checks and the paste. In the busy run’s transcripts, 5 of 20 clips had a wrong or added word, such as “launch” for “lunch”. That is too few clips, and synthetic voices, for an accuracy score.

## Size next to other apps

31 December 2026, Apple Silicon builds, 1 MB = 1,000,000 bytes.

| App | Download | On disk | Speech model in the download? |
| --- | ---: | ---: | --- |
| Handy 0.10.3 | 15.4 MB | not measured | No |
| VoiceInk 2.31 | 44.0 MB | not measured | No |
| **Ink 0.1.4** | **67.3 MB** | **86.4 MB** | Yes, English and Hindi |
| Wispr Flow 1.6.1959 | 335.0 MB | 653.1 MB | No, it uses the cloud |
| OpenWhispr 1.12.8 | 376.2 MB | not measured | No |

Downloads are the sizes their servers report. Disk space is `du` on one Mac, without settings or caches. Ink’s download is `Ink-macOS.zip` plus `Ink-Setup.zip`.

**Wispr Flow’s 700 ms** in the README chart is [its own stated limit](https://wisprflow.ai/post/technical-challenges) for speech recognition, AI formatting and the network together. A [case study by its host](https://www.baseten.co/resources/customers/wispr-flow/) calls it the 99th percentile. We have not timed Wispr Flow. Ink skips the network and the AI formatting, so the two do different amounts of work.

Redraw the charts with `uv run --with fonttools Scripts/readme-art.py` and a folder holding [Funnel Display](https://fonts.google.com/specimen/Funnel+Display) and [DM Mono](https://fonts.google.com/specimen/DM+Mono).

## Linux • shortcut to text

Debian 12 ARM64 under virtualization on the Mac. Xvfb, PulseAudio monitor, Ink and a separate GTK entry in a container capped at **512 MiB**. The host kernel and VM are outside that limit. After a warm-up, `xdotool` held Ctrl+Super, `paplay` fed the English sample through the monitor, and the harness waited 230 ms after playback before releasing. Timings run from immediately before issuing release to the GTK entry’s `changed` event. That 230 ms of trailing silence is **not** included.

| Trial | 1 | 2 | 3 | 4 | 5 |
| --- | ---: | ---: | ---: | ---: | ---: |
| Release to text, ms | 137.4 | 204.2 | 135.7 | 118.2 | 101.4 |

Median **135.7 ms**. Peak Ink RSS **102.4 MiB** (`VmHWM`, 104812 KiB). All five insertions were “Please send the revised presentation to the design team before our meeting tomorrow morning.” No out-of-memory kills. The X11 clipboard briefly carries the transcript and restores asynchronously after the measured interval.

## What still needs testing

The Windows x64 replay executable decoded both samples under Wine 10 and CPU emulation. That isn't representative of Windows latency. Native Win32 and AppKit hold-to-paste timings, real voices, mixed accents, long recordings, battery draw, idle CPU, noisy microphones and physical 512 MB PCs remain unmeasured. No p95 claim from five runs. [Help test](CONTRIBUTING.md).

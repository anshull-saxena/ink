![You speak. Ink types. Offline dictation for Mac, Windows and Linux.](docs/ink.jpg)

# Ink by [Cleanseal](https://cleanseal.in)

Hold a shortcut, speak, and release. Ink types at your cursor. A thin straight bar grows as you speak. A thicker bar means hands-free. Your audio stays on your computer.

## Install Ink

Copy one command into your terminal. It detects your CPU, verifies the downloads and opens Ink. No Rust, Git or account needed.

**macOS** (Apple Silicon or Intel) **or Linux** (X11, x86-64 or ARM64) · Terminal

```sh
curl -fsSL https://raw.githubusercontent.com/anshull-saxena/ink/v0.1.4/install.sh | sh
```

**Windows 10 or 11** (x64) · PowerShell

```powershell
irm https://raw.githubusercontent.com/anshull-saxena/ink/v0.1.4/install.ps1 | iex
```

[Review shell installer](install.sh) · [Review PowerShell installer](install.ps1) · [Download manually](https://github.com/anshull-saxena/ink/releases/tag/v0.1.4) · [Build from source](INSTALL.md)

**Developer preview.** The binaries are not publisher-signed or notarized. Linux requires an Xorg session and PulseAudio or PipeWire-Pulse. On Debian/Ubuntu the installer may ask for permission to install missing libraries. The full speech-to-editor test used Linux X11; Mac and Windows still need hands-on hardware testing.

## Welcome to Ink

Choose English or Hindi once. The animated setup walks you through microphone access, your desktop shortcut and a first dictation. Already installed? Click the Mac menu bar microphone or right-click the Windows/Linux tray icon for **Setup** or **Quit Ink**. On X11 without a tray, right-click the edge bar.

<details><summary>See the four setup screens on Mac</summary>

![Mac welcome, language choice, permissions and shortcuts](docs/setup.png)

</details>

## Coming soon: Hinglish in one sentence

> “Kal ki meeting reschedule kar do. I’ll send the updated deck.”

That’s the kind of sentence we’re building **`hinglish-tiny-tdt`** for. Our upcoming open-source model is designed to follow English and Hindi switches in either direction, write both in Latin script, and use pauses, pitch changes and context to place punctuation and paragraph breaks. No language toggle, cloud call or separate rewriting pass.

**Design targets, not measured results:**

| What matters | Release target |
| --- | --- |
| Complete offline bundle | ≤15 MiB, including the tokenizer and speech detector |
| Streaming response | p95 under 300 ms from an audio chunk to partial text, not final paste |
| CPU throughput | Over 12.5× real time on one M5 Pro thread (RTF <0.08); stretch goal over 20× |
| Peak memory | Under 250 MB RSS during ten minutes of continuous speech |

For teams handling private conversations, the goal is local processing on ordinary CPUs without uploading audio or relying on a paid API. [Design and planned validation](docs/hinglish.md). **Ink today uses TinyASR in one language at a time.** The example illustrates intended behavior, not model output.

## First dictation

Choose **English or Hindi** once, allow microphone access and click into a text field. On Mac, enable Ink under **Privacy & Security → Accessibility**. Look for a faint vertical line on the right edge near the bottom. Drag it to another corner, click it, or hold Fn. The bar stays straight and orange while listening, including during pauses. Ink temporarily disables the macOS Globe action while its shortcut is active and restores it on quit. [First run and removal](docs/setup.md) · [Privacy](docs/privacy-and-safety.md)

| Desktop | Hold to talk | Hands-free |
| --- | --- | --- |
| macOS | Fn / Globe | Double Fn or Fn + Space |
| Windows | Ctrl + Windows | Ctrl + Windows + Space |
| Linux (X11) | Ctrl + Super | Ctrl + Super + Space |

**Mac:** If no text field is available, Ink copies the full transcript and shows a temporary preview. Paste with ⌘V.

For hands-free, let go and speak. Press the hold shortcut again to finish. You can also click the button to start and stop. **Esc** discards the recording. Choose **Quit Ink** from the menu bar or tray.

## How Ink works

- **One local recognizer.** [Telegram TinyASR](https://huggingface.co/TelegramMessenger/TinyASR) listens in the language you choose. No mid-sentence language switching, model browser or cloud fallback.
- **Text without a rewrite.** The recognizer supplies punctuation. Ink doesn’t send your words to another model to polish them, remove hesitations or infer corrections.
- **No account or history.** There’s no analytics service or recording archive. [How clipboard access works](docs/privacy-and-safety.md).

## How fast is it?

On an M5 Pro, the English decoder processed a 4.72-second clip at **20.93× real time** (median of five runs) with **63 ms** spent finishing after the final audio chunk. That excludes microphone and insertion time.

A separate Linux test measured **136 ms** median from the release command to text appearing in another app. Five runs, one synthetic sentence, a virtual desktop with a 512 MiB container limit. This isn’t a promise for a 512 MB computer. [Measurements and reproduction steps](PERFORMANCE.md).

## How it works

The native host feeds 16 kHz mono samples into a Rust streaming session. A simple energy threshold marks pauses. Releasing the shortcut finalizes the utterance; the host checks focus and sends the result. The same model stays in memory for the next sentence.

| Part | Source |
| --- | --- |
| Recording controls and streaming | [Rust](src) · [Native interface](ink.h) |
| Native button, microphone and insertion | [AppKit](mac) · [Win32](windows) · [GTK](linux) |
| Recognition | [TinyASR adaptation](vendor/tinyasr) · [Pinned setup assets](Scripts/packs.py) |

## Help build it

Try one of the [desktop checks](CONTRIBUTING.md) in a text editor you use. Tell us which shortcut you pressed, what you expected and what appeared. Please use invented text, not a private recording.

[Report a bug](https://github.com/anshull-saxena/ink/issues/new?template=bug_report.md) · [Suggest a change](https://github.com/anshull-saxena/ink/issues/new?template=feature_request.md) · [Contribute](CONTRIBUTING.md)

## License

Ink is [MIT](LICENSE). TinyASR code and weights are [Apache 2.0](vendor/tinyasr/LICENSE). [Sources and modifications](NOTICE.md).

Also by Cleanseal: [Cue](https://github.com/anshull-saxena/cue), a macOS voice-control app. Ink only types.

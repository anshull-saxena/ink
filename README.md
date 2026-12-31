<p align="center">
  <img src="docs/hero.svg" width="100%" alt="You speak. Ink types. Hold Fn and talk, a thin bar on the screen edge follows your voice, let go and the text appears in Notes.">
</p>

# Ink by [Cleanseal](https://cleanseal.in)

Hold a key, speak, let go. Ink types at your cursor, on Mac, Windows and Linux. It runs entirely on your computer: no account, no cloud, no word limit.

**53 ms** from your last word to finished text · **67 MB** to download, English and Hindi included · **Free** and open source

## Install Ink

Copy one command into your terminal. It detects your CPU, verifies the downloads and opens Ink. No Rust, Git or account needed.

**macOS** (Apple Silicon or Intel) **or Linux** (X11, x86-64 or ARM64) · Terminal

```sh
curl -fsSL https://raw.githubusercontent.com/anshull-saxena/ink/v0.1.5/install.sh | sh
```

**Windows 10 or 11** (x64) · PowerShell

```powershell
irm https://raw.githubusercontent.com/anshull-saxena/ink/v0.1.5/install.ps1 | iex
```

[Review shell installer](install.sh) · [Review PowerShell installer](install.ps1) · [Download manually](https://github.com/anshull-saxena/ink/releases/tag/v0.1.5) · [Build from source](INSTALL.md)

**Developer preview.** The binaries are not publisher-signed or notarized. Linux requires an Xorg session and PulseAudio or PipeWire-Pulse. On Debian/Ubuntu the installer may ask for permission to install missing libraries. The full speech-to-editor test used Linux X11; Mac and Windows still need hands-on hardware testing.

## Where Ink stands

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/benchmark-dark.svg">
  <img src="docs/benchmark-light.svg" width="100%" alt="Disk space: Ink 86 MB, Wispr Flow 653 MB. Download: Ink 67 MB with its speech models. Handy 15, VoiceInk 44 and OpenWhispr 376 MB, each plus a speech model downloaded separately. Wispr Flow 335 MB. Wait after you stop talking: Ink 53 ms typical and 78 ms at the slowest of 100, Wispr Flow a stated limit of 700 ms.">
</picture>

**Handy and VoiceInk look smaller because their speech models aren’t in the download. You fetch those separately before you can dictate offline. Ink’s 67 MB already includes English and Hindi, so there’s nothing else to fetch.**

| | Ink | Wispr Flow |
| --- | --- | --- |
| Where your voice goes | Stays on your computer | [To the cloud](https://wisprflow.ai/post/technical-challenges) |
| Price | Free | [Free up to 2,000 words a week](https://docs.wisprflow.ai/articles/4760791189) on Mac and Windows, then [$12 a month](https://wisprflow.ai/pricing) paid yearly |
| Source code | Open, MIT | Closed |
| Rewrites and tidies your words | No | **Yes, with AI** |
| Phones | No | **iPhone and Android** |
| Linux | **Yes**, X11 | Not listed |
| Maturity | Developer preview | **Finished product** |

**Pick Wispr Flow** if you want AI to polish what you say, or you dictate on a phone. **Pick Ink** if your words should stay on your machine. We haven’t compared accuracy between the two.

For Hindi, the authors of Ink’s speech model report [10.4% word errors against 26.1% for Apple’s recognizer](https://huggingface.co/TelegramMessenger/TinyASR) on the FLEURS test. That is their result for the model, not a test of Ink’s live mode. [How we measured everything](PERFORMANCE.md)

## Welcome to Ink

Choose English or Hindi; you can change it any time from Ink’s menu. The animated setup walks you through microphone access, your desktop shortcut and a first dictation. Already installed? Click the Mac menu bar microphone or right-click the Windows/Linux tray icon for **Language**, **Setup** or **Quit Ink**. Right-clicking the edge bar opens the same menu. On Mac you can also turn on **Open at Login** there.

<details><summary>See the four setup screens on Mac</summary>

![Mac welcome, language choice, permissions and shortcuts](docs/setup.png)

</details>

## First dictation

Choose **English or Hindi**, allow microphone access and click into a text field. On Mac, enable Ink under **Privacy & Security → Accessibility**. Look for a faint vertical line on the right edge near the bottom. Drag it to another corner, click it, or hold Fn. The bar stays straight and orange while listening, including during pauses. Ink temporarily disables the macOS Globe action while its shortcut is active and restores it on quit. [First run and removal](docs/setup.md) · [Privacy](docs/privacy-and-safety.md)

| Desktop | Hold to talk | Hands-free |
| --- | --- | --- |
| macOS | Fn / Globe | Double Fn or Fn + Space |
| Windows | Ctrl + Windows | Ctrl + Windows + Space |
| Linux (X11) | Ctrl + Super | Ctrl + Super + Space |

If Ink can’t type where you are, it copies what you said and tells you, so nothing is lost. Paste with ⌘V, or Ctrl + V on Windows and Linux.

For hands-free, let go and speak. Press the hold shortcut again to finish. You can also click the bar to start and stop. **Esc** discards the recording. Choose **Quit Ink** from the menu bar or tray.

## How Ink works

- **One local recognizer.** [Telegram TinyASR](https://huggingface.co/TelegramMessenger/TinyASR) listens in the language you choose. Switch between English and Hindi from the menu, not mid-sentence. No model browser or cloud fallback.
- **Text without a rewrite.** The recognizer supplies punctuation. Ink doesn’t send your words to another model to polish them, remove hesitations or infer corrections.
- **No account or history.** There’s no analytics service or recording archive. [How clipboard access works](docs/privacy-and-safety.md).

## How it works

The native host feeds 16 kHz mono samples into a Rust streaming session. A simple energy threshold marks pauses. Releasing the shortcut finalizes the utterance; the host checks focus and sends the result. The same model stays in memory for the next sentence.

| Part | Source |
| --- | --- |
| Recording controls and streaming | [Rust](src) · [Native interface](ink.h) |
| Native button, microphone and insertion | [AppKit](mac) · [Win32](windows) · [GTK](linux) |
| Recognition | [TinyASR adaptation](vendor/tinyasr) · [Pinned setup assets](Scripts/packs.py) |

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

## Help build it

Try one of the [desktop checks](CONTRIBUTING.md) in a text editor you use. Tell us which shortcut you pressed, what you expected and what appeared. Please use invented text, not a private recording.

[Report a bug](https://github.com/anshull-saxena/ink/issues/new?template=bug_report.md) · [Suggest a change](https://github.com/anshull-saxena/ink/issues/new?template=feature_request.md) · [Contribute](CONTRIBUTING.md)

## License

Ink is [MIT](LICENSE). TinyASR code and weights are [Apache 2.0](vendor/tinyasr/LICENSE). [Sources and modifications](NOTICE.md).

Also by Cleanseal: [Cue](https://github.com/anshull-saxena/cue), a macOS voice-control app. Ink only types.

<p align="center"><img src="docs/icon.png" width="96" height="96" alt=""></p>
<h1 align="center">Ink</h1>
<p align="center">
  <b>Speak where you’d type.</b><br>
  Hold a key, say a sentence, and release. Ink puts the words at your cursor.<br>
  A small, offline dictation app by <a href="https://cleanseal.in">Cleanseal</a>.
</p>
<p align="center">
  <a href="INSTALL.md">Install</a> · <a href="docs/setup.md">First run</a> · <a href="PERFORMANCE.md">Benchmarks</a> · <a href="docs/privacy-and-safety.md">Privacy</a> · <a href="#help-build-it">Help build it</a>
</p>
<p align="center">
  <img src="docs/demo.gif" width="760" alt="Ink’s orange waveform responds to speech. The message field fills when the keys are released."><br>
  <sub>Linux X11. Actual button and text field, cropped onto a title card. Synthetic voice through a virtual microphone.</sub>
</p>

## Try it

[Build Ink](INSTALL.md) and choose **English or Hindi** on first launch. Click into a message, document or prompt. Keep the cursor there until the text appears.

| Desktop | Hold to talk | Hands-free |
| --- | --- | --- |
| macOS | Fn / Globe | Fn + Space |
| Windows | Ctrl + Windows | Ctrl + Windows + Space |
| Linux (X11) | Ctrl + Super | Ctrl + Super + Space |

For hands-free, let go and speak. Press the hold shortcut again to finish. You can also click the button to start and stop. **Esc** discards the recording. Right-click the idle button to quit.

**Developer preview.** Mac Apple Silicon, Windows x64 and Linux ARM64 builds have been produced. The complete microphone-to-editor path was tested on Linux X11 in a virtual desktop. Native Windows and Mac microphone, shortcut and editor compatibility still need hands-on testing. No signed installer or native Wayland support yet.

## What’s in the button?

- **One local recognizer.** [Telegram TinyASR](https://huggingface.co/TelegramMessenger/TinyASR) listens in the language you choose. No mid-sentence language switching, model browser or cloud fallback.
- **Text without a rewrite.** The recognizer supplies punctuation. Ink doesn’t send your words to another model to polish them, remove hesitations or infer corrections.
- **No account or history.** There’s no tray, settings window, analytics or recording archive. [How clipboard access works](docs/privacy-and-safety.md).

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

# First run

1. Start Ink beside the `Setup` folder. Choose **English** or **हिन्दी**. The recognizer accepts one language per session; selecting English does not enable English/Hindi switching. This is the only language prompt.
2. Grant microphone access. On Mac, enable Ink in **System Settings → Privacy & Security → Accessibility** (not the general Accessibility page). Ink checks again automatically. Set the Globe key action to “Do Nothing” if it opens the emoji picker. Quit other dictation apps using Fn before testing.
3. Focus a blank text document. On Mac, hover just above the Dock in the bottom-right corner of the work area for a quarter second. Drag the round mic to snap it to another corner. It disappears when you move away. On Windows and Linux the mic stays at the bottom center. Click the mic, say “I’ll call you tomorrow”, then click it again. Keep the editor focused while the dots show.
4. Try holding [your shortcut](../README.md#first-dictation) instead. The waveform follows your voice and flattens in silence. Release to finish. Esc cancels. Right-click the idle button to quit.

If nothing appears, check the default input and use an ordinary, non-elevated text editor. Desktop shortcuts may conflict. On X11 copy some plain text first if Ink says “Paste unavailable”; rich clipboard formats can prevent insertion. Avoid password fields.

On Mac, tap Fn twice within 400 ms to start hands-free, then press Fn once to finish. Without a writable field, Ink copies the full transcript and shows a six-second preview. Click the preview to dismiss it. Paste with ⌘V. A detected password field blocks dictation instead.

## Remove Ink

Quit Ink. For a terminal install, delete the app folder and its shortcut:

- Mac: `~/Applications/Ink-0.1.2` (older copies may be under `Ink-0.1.0` or `Ink-0.1.1`)
- Windows: `%LOCALAPPDATA%\Programs\Cleanseal\Ink-0.1.2` and the Ink shortcut in Start.
- Linux: `~/.local/share/cleanseal/Ink-0.1.2` and `~/.local/share/applications/in.cleanseal.ink.desktop` (or under `$XDG_DATA_HOME`).

For a source build, delete your local build. Also remove the following installed file. To repeat setup instead, keep the original `Setup` directory beside the executable and relaunch after removing this file.

| Platform | Installed file |
| --- | --- |
| macOS | `~/Library/Application Support/in.cleanseal.ink/speech.tzf` |
| Windows | `%LOCALAPPDATA%\Cleanseal Ink\speech.tzf` |
| Linux | `$XDG_DATA_HOME/in.cleanseal.ink/speech.tzf` (usually `~/.local/share/in.cleanseal.ink/speech.tzf`) |

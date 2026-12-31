# First run

1. Start Ink beside the `Setup` folder. Choose **English** or **हिन्दी**. The recognizer accepts one language per session; selecting English does not enable English/Hindi switching. This is the only language prompt.
2. Grant microphone access. On Mac, enable Ink in **System Settings → Privacy & Security → Accessibility** (not the general Accessibility page). Ink checks again automatically. Ink temporarily sets the Globe action to Do Nothing once its shortcut listener is active. Normal quit restores the previous setting unless you changed it. If Emoji still opens, check System Settings → Keyboard → Press 🌐 key to → Do Nothing. Quit other dictation apps using Fn before testing.
3. Focus a blank text document. On Mac, look for the faint vertical line at the right edge, about 92 points above the Dock. It brightens on hover and follows speech while recording. Drag the line to another corner. On Windows and Linux the mic stays at the bottom center. Click the control, say “I’ll call you tomorrow”, then click it again. Keep the editor focused while the dots show.
4. Try holding [your shortcut](../README.md#first-dictation) instead. The waveform follows your voice and flattens in silence. Release to finish. Esc cancels. Right-click the idle control to quit.

If nothing appears, check the default input and use an ordinary, non-elevated text editor. Desktop shortcuts may conflict. On X11 copy some plain text first if Ink says “Paste unavailable”; rich clipboard formats can prevent insertion. Avoid password fields.

On Mac, tap Fn twice within 400 ms to start hands-free, then press Fn once to finish. Without a writable field, Ink copies the full transcript and shows a six-second preview. Click the preview to dismiss it. Paste with ⌘V. A detected password field blocks dictation instead.

## Remove Ink

Quit Ink. For a terminal install, delete the app folder and its shortcut:

- Mac: `~/Applications/Ink-0.1.3` (older copies may be under `Ink-0.1.0`, `Ink-0.1.1` or `Ink-0.1.2`)
- Windows: `%LOCALAPPDATA%\Programs\Cleanseal\Ink-0.1.2` and the Ink shortcut in Start.
- Linux: `~/.local/share/cleanseal/Ink-0.1.2` and `~/.local/share/applications/in.cleanseal.ink.desktop` (or under `$XDG_DATA_HOME`).

For a source build, delete your local build. Also remove the following installed file. To repeat setup instead, keep the original `Setup` directory beside the executable and relaunch after removing this file.

| Platform | Installed file |
| --- | --- |
| macOS | `~/Library/Application Support/in.cleanseal.ink/speech.tzf` |
| Windows | `%LOCALAPPDATA%\Cleanseal Ink\speech.tzf` |
| Linux | `$XDG_DATA_HOME/in.cleanseal.ink/speech.tzf` (usually `~/.local/share/in.cleanseal.ink/speech.tzf`) |

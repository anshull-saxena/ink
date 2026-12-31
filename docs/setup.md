# First run

![Four steps in the Mac welcome guide](setup.png)

1. Open Ink, read the welcome, then choose English or Hindi. Keep the installer’s `Setup` folder beside the app. Upgrades reuse the installed language.
2. Check permissions below. You can return to the guide from Ink’s menu, or by opening Ink again. The menu also changes the language, as long as the installer’s `Setup` folder is still beside the app.
3. Click into an empty note, hold [your shortcut](../README.md#first-dictation), say “I’ll call you tomorrow,” and release. The straight orange line grows with your voice. It stays orange while listening even if you pause. A thicker line means hands-free. Esc cancels.

**Mac:** Grant Microphone and Accessibility under System Settings → Privacy & Security. After an update you may need to remove an old Ink entry and enable the new app. Quit other apps using Fn. Ink temporarily changes the Globe action to Do Nothing while it owns the shortcut. Normal quit restores your setting. Double-tap Fn for hands-free; tap once to finish. Two dictations in a row get a space between them. If no writable field is available, Ink copies the transcript and shows a temporary preview. If you switch microphones or headphones while talking, Ink carries on with the new one. Recognized password fields are excluded. Drag the line to change corner. Click the microphone in the menu bar, or right-click the line, for Language, Open at Login, Setup & Permissions or Quit Ink. If you downloaded Ink by hand, macOS may hide the `Setup` folder from it; Ink then asks you to choose that folder.

**Windows:** Enable microphone access for desktop apps under Settings → Privacy & security → Microphone. Check the default recording device. Use an ordinary non-elevated editor. If Ink can’t type there, it copies the words instead. Right-click the notification icon (possibly under hidden icons) or line to open the guide or quit.

**Linux:** Sign into an Xorg session with PulseAudio or PipeWire-Pulse. Choose the correct input in Sound settings and check the input meter. Ink pastes your words and then puts back what you had copied. Right-click the line for the language, Setup & Microphone or Quit Ink if your desktop does not show the tray icon.

## Remove Ink

Quit Ink. For a terminal install, delete the app folder and its shortcut:

- Mac: `~/Applications/Ink-0.1.6` (older copies may be under `Ink-0.1.0`, `Ink-0.1.1`, `Ink-0.1.2`, `Ink-0.1.3`, `Ink-0.1.4` or `Ink-0.1.5`)
- Windows: `%LOCALAPPDATA%\Programs\Cleanseal\Ink-0.1.6` and the Ink shortcut in Start.
- Linux: `~/.local/share/cleanseal/Ink-0.1.6` and `~/.local/share/applications/in.cleanseal.ink.desktop` (or under `$XDG_DATA_HOME`).

For a source build, delete your local build. Also remove the following installed file. To repeat setup instead, keep the original `Setup` directory beside the executable and relaunch after removing this file.

| Platform | Installed file |
| --- | --- |
| macOS | `~/Library/Application Support/in.cleanseal.ink/speech.tzf` |
| Windows | `%LOCALAPPDATA%\Cleanseal Ink\speech.tzf` |
| Linux | `$XDG_DATA_HOME/in.cleanseal.ink/speech.tzf` (usually `~/.local/share/in.cleanseal.ink/speech.tzf`) |

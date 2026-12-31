# What Ink can see

The build script contacts Hugging Face only when explicitly asked to fetch installer weights. The desktop app has no account, network service, history database, audio files, telemetry or auto-updater. Inference happens in process. Live samples and text occupy memory; the OS can page memory out or include it in crash reports.

- The app watches keyboard events globally for the shortcut and cancellation. It does not record typed text. On Mac, while its shortcut is active, Ink temporarily sets the standalone Globe key action to Do Nothing. It saves the previous setting locally for restoration on normal quit or on the next launch after a crash. It requests microphone samples only during recording. Click-to-talk and hands-free stay on until stopped or canceled.
- macOS Accessibility lets Ink check focus and post Command-V to the same editor. If no editable field is available, focus changed, or the paste was not read, Ink copies the transcript to the system clipboard and shows a brief preview. This replaces the previous clipboard contents and may sync via Universal Clipboard. Recognized secure fields are excluded. Windows sends Unicode key events. Linux uses the X11 clipboard and Ctrl-V, refusing known rich formats rather than flattening them.
- Clipboard restoration is best effort after about 650 ms. Clipboard managers and other apps may see or retain a transcript. An app that reads late may miss a paste. Closing Ink abruptly can prevent restoration.
- Ink checks the target before insertion. X11 can check the window but not reliably distinguish fields in the same browser window. Never dictate passwords, secrets or commands into a terminal. Esc cancels before insertion; it cannot undo text already sent. Check the result before sending a message.

Remove [the installed pack](setup.md#remove-ink) and revoke OS permissions when uninstalling. Use synthetic examples when reporting problems.

# What Ink can see

The build script contacts Hugging Face only when explicitly asked to fetch installer weights. The desktop app has no account, network service, history database, audio files, telemetry or auto-updater. Inference happens in process. Live samples and text occupy memory; the OS can page memory out or include it in crash reports.

- The app watches keyboard events globally for the shortcut and cancellation. It does not record typed text. It requests microphone samples only during recording. Click-to-talk and hands-free stay on until stopped or canceled.
- macOS Accessibility lets Ink inspect focus and replace selected text. When direct replacement is unavailable it temporarily uses the pasteboard and posts Command-V. Windows sends Unicode key events. Linux uses the X11 clipboard and Ctrl-V, refusing known rich formats rather than flattening them.
- Clipboard restoration is best effort after about 650 ms. Clipboard managers and other apps may see or retain a transcript. An app that reads late may miss a paste. Closing Ink abruptly can prevent restoration.
- Ink checks the target before insertion. X11 can check the window but not reliably distinguish fields in the same browser window. Never dictate passwords, secrets or commands into a terminal. Esc cancels before insertion; it cannot undo text already sent. Check the result before sending a message.

Remove [the installed pack](setup.md#remove-ink) and revoke OS permissions when uninstalling. Use synthetic examples when reporting problems.

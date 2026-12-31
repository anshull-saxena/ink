# Help test Ink

[Build locally](INSTALL.md). Run `cargo test --workspace --locked --offline` and rebuild the native host you touched. Small fixes to capture, recognition, latency, or insertion are particularly welcome. Keep one selected pack, no network at runtime, and no background recording.

## Manual pass

1. On a clean install choose one language. Close and relaunch without `Setup`. Confirm there is no second prompt.
2. In a scratch document, hold the shortcut, say a made-up sentence, release. Confirm it appears once. Test the button and hands-free shortcuts too.
3. Repeat with silence, Escape, a denied microphone, another app focused before release and another copy during the paste delay. Record any unexpected text, missing clipboard data, or stuck recording.
4. Run repeated short and long utterances. Measure **release to insertion**, not just decoder time. Include CPU, OS, display server, RAM, sample duration, count, and warm/cold state. See [the measurement notes](PERFORMANCE.md).

Never attach personal recordings, tokens, real messages or unredacted logs. For sensitive security reports use GitHub private vulnerability reporting if enabled rather than posting a public exploit or user data.

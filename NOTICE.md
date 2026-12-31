# Sources and licenses

Ink’s original code and visuals are © 2026 Cleanseal, MIT. The app is built independently of Electron and the OpenWhispr runtime.

- The streaming decoder is adapted from [TinyASR](https://github.com/dkaraush/tinyasr/tree/c2e03f26442ab2e4b9e14c3919a85eede2f86d84), [Apache 2.0](vendor/tinyasr/LICENSE). [Changes](vendor/tinyasr/README.md) include removing other models and adapting the streaming and ARM paths.
- The installer builder uses [TelegramMessenger/TinyASR](https://huggingface.co/TelegramMessenger/TinyASR/tree/0b8ad96c026b90e3d47e20fa2b3d7b0c87a68239), Apache 2.0, `en-ru-uk.tzf.gz` (English) and `hi-mr-ur.tzf.gz` (Hindi). The archives are decompressed without changing the weights. The pinned model card documents training data, including [YODAS](https://huggingface.co/datasets/espnet/yodas3). No sample recordings or weights are committed.
- Keep Ink’s license, this notice, the TinyASR license and modification notice with redistributions. GTK and PulseAudio are dynamically linked system dependencies on Linux.

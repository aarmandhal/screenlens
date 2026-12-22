# ScreenLens

![ci](https://github.com/aarmandhal/screenlens/actions/workflows/ci.yml/badge.svg)

Translate on-screen text and live system audio into your language, on Windows and macOS, fully on-device.

- **See mode:** select a region of the screen; ScreenLens reads the text (OCR), translates it, and draws the translation in a click-through overlay.
- **Hear mode:** captures whatever your computer is playing, transcribes it with Whisper, and shows live translated captions.

> 🚧 Under construction. First beta planned for late January 2027.

## Stack
C# / .NET 10, Avalonia 12, Whisper.net, ONNX Runtime (OPUS-MT), a Swift helper for macOS, Cloudflare Workers for the optional backend.

## Build
Requires the .NET 10 SDK (pinned in `global.json`) and, on macOS, Xcode for the Swift helper.

    dotnet build
    dotnet test
    cd native/macos-helper && swift build

## Licence
MIT. Translation models: OPUS-MT (CC-BY-4.0) by Helsinki-NLP.
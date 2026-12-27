# ADR-0002: Put platform code behind interfaces, with a Swift helper on macOS

- **Status:** Accepted
- **Date:** 2026-12-26

## Context

Screen capture, system audio, text recognition and click-through overlays work
differently on Windows and macOS. On macOS, the APIs for these features are designed
mainly for Swift. The rest of the app should not need to know which system it runs on.

Two spikes tested the riskiest parts before any features were built.

## Decision

- `ScreenLens.Core` defines the interfaces and never references UI or
  operating-system APIs.
- `ScreenLens.Platform.Windows` implements them in C#.
- `ScreenLens.Platform.MacOS` implements them by talking to `slhelper`, a small Swift
  program that the app starts and supervises.
- Overlays are Avalonia windows made click-through with native calls.

### Helper protocol, version 1

- **App to helper (stdin):** one JSON command per line.
- **Helper to app (stdout):** frames made of a 1-byte type, a 4-byte little-endian
  length, then the payload.
- **Frame types:** 1 = JSON, 2 = PNG image, 3 = 16 kHz mono 32-bit float audio.
- **Logs:** stderr only, because any other text on stdout corrupts the frames.
- **First frame:** a `hello` message containing the protocol version.

## Spike results

### Overlay (`spike/overlay-clickthrough`)

- **macOS:** works, using `setIgnoresMouseEvents:` on the native window.
- **Windows:** TODO: add the result of the laptop test. Uses the `WS_EX_LAYERED` and
  `WS_EX_TRANSPARENT` window styles.
- A click-through window can't be dragged, so the app needs a way to switch
  click-through on and off. This will be a global hotkey.

### macOS audio (`spike/macos-helper-audio`)

- **It works.** A Core Audio process tap captured system audio in Swift, and a C#
  program saved 10 seconds of it as a playable `.wav` file.
- The tap delivered 48 kHz mono audio, which the helper converted to 16 kHz.
- **Permission belongs to the app that launches the helper.** The recording worked from
  Terminal but was silent from the Antigravity IDE.
- **Missing permission causes silence, not an error.**
- **Microphone prompt:** macOS also asked for microphone access.
  TODO: record whether removing the output device from the aggregate device stops this.

## Alternatives considered

- **Calling Apple's APIs directly from C#:** needs much more interop code and is harder
  to debug than a separate process.
- **Two separate native apps:** would duplicate all the shared logic.
- **A native overlay window on each system:** kept as the fallback if the Avalonia
  overlay causes problems.

## Consequences

**Good**

- Core can be unit tested on any system.
- A helper crash doesn't take down the app, which can restart it.

**Bad**

- macOS has a second language, build step and process to maintain.
- The C# and Swift sides of the protocol must be kept in step.

**Follow-up work**

- The first-run check must warn the user when audio is playing but every sample is zero.
- Confirm in week 5 that the packaged app asks for permission as ScreenLens.
- Use ScreenCaptureKit audio on macOS versions where process taps aren't available. The
  helper currently requires 14.2, while the AudioCap sample lists 14.4, so test the
  minimum version.

## Open question

`ScreenLens.App` targets `net10.0`, so it can't reference
`ScreenLens.Platform.Windows`, which targets `net10.0-windows10.0.19041.0`. The likely
answer is for App to build for both targets and reference the Windows project only in
the Windows build. Decide this in week 2.
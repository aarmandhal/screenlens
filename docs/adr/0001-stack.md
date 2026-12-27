# ADR-0001: Use .NET 10, Avalonia 12 and on-device ML

- **Status:** Accepted
- **Date:** 2026-12-26

## Context

ScreenLens translates on-screen text (See mode) and system audio (Hear mode) on
Windows and macOS. It has to:

- capture the screen and audio of any app, not only browser tabs
- share most of its code between both systems
- cost nothing to run
- keep the user's screen content and audio private

Building real experience with .NET is also a goal of this project.

## Decision

- **Language and runtime:** C# on .NET 10, the long-term support release. The SDK
  is pinned in `global.json`.
- **UI:** Avalonia 12 with CommunityToolkit.Mvvm.
- **Machine learning:** runs on the user's computer. Whisper (through Whisper.net)
  handles speech, and ONNX Runtime handles translation.
- **Form factor:** a desktop app that runs from the tray or menu bar.

## Alternatives considered

- **Chrome extension:** only reaches browser tabs, not games, calls or video players.
- **Electron or Tauri:** both would work, but neither builds .NET experience.
- **WPF:** Windows only.
- **.NET MAUI:** a poor fit for click-through overlays on macOS.
- **Cloud speech and translation by default:** costs money for each user and sends
  private content off the device.

## Consequences

**Good**

- One language and one UI codebase cover both systems.
- There are no server costs for the main features, and they work offline.

**Bad**

- Users must download models before first use.
- Speed depends on the user's computer.
- Avalonia has no built-in click-through, so overlays need native code (ADR-0002).
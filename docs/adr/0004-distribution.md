# ADR-0004: Distribute through GitHub Releases with Velopack

- **Status:** Accepted, with macOS auto-update still to be verified
- **Date:** 2026-12-26

## Context

ScreenLens needs installers and updates on both systems without any paid services.
Trusted code signing usually costs money, and the Apple Developer Program costs 99 USD
a year.

## Decision

- Publish releases on GitHub Releases, built only by GitHub Actions and never from a
  personal computer.
- Use Velopack to create the installers and deliver updates.
- Release for `win-x64`, `osx-arm64` and `osx-x64`.
- Ship the MVP without paid signing. Windows builds are unsigned. macOS builds are
  ad-hoc signed, because Apple silicon won't run code that has no signature.

## Alternatives considered

- **Microsoft Store and Mac App Store:** add fees, reviews and sandbox limits.
- **Paid signing from the start:** not worth the cost before there are real users.
- **winget and Homebrew:** planned after v0.1.0.

## Consequences

**Good**

- Hosting and builds are free for a public repository.
- Every release can be traced to a tagged commit.

**Bad**

- Windows shows a SmartScreen warning, and macOS makes users choose "Open Anyway".
  The README and website need clear instructions for both.
- macOS may reset permissions after an update, because an ad-hoc signature changes with
  each build. The app must check permissions every time it starts.

**Not verified yet**

- Whether Velopack updates work on macOS with ad-hoc signing. If they don't, the app
  will show an "update available" notice that opens the download page.

Revisit paid signing if the app gains real users.
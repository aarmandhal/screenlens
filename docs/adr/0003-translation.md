# ADR-0003: Translate on the device with OPUS-MT, using English as the pivot

- **Status:** Accepted
- **Date:** 2026-12-26

## Context

Users choose a target language: English, Spanish, French, Italian, German or Portuguese.
Source text can also be Japanese, Chinese or Korean. A separate model for every pair
would mean too many downloads, and no single small, free, offline model handles every
pair well.

## Decision

Use OPUS-MT models in ONNX format, run with ONNX Runtime. English is the pivot, meaning
the middle step between two other languages.

**See mode**

1. If a direct model exists for the language pair, use it.
2. Otherwise, translate the source to English, then English to the target.

**Hear mode**

1. Whisper turns speech in any supported language into English text.
2. If the target isn't English, one OPUS-MT model translates the English text.
3. If the speech is already in the target language, Whisper only transcribes it.

**Models** are downloaded when a language first needs them, pinned to an exact revision
and checked against a SHA-256 hash.

**Cloud translation** is not in the MVP. If added later, it will be optional and off by
default.

## Alternatives considered

- **NLLB-200:** its licence doesn't allow commercial use.
- **M2M100 on the device:** about 2 GB at full precision, which is too large.
- **Cloud translation by default:** has running costs and sends user text to a server.
- **A direct model for every pair:** too many models to download and maintain.

## Consequences

**Good**

- Models are small, free and work offline.
- Adding a target language usually needs only one new model from English.

**Bad**

- Two steps take longer than one and can add up errors.
- OPUS-MT is weaker on slang and game dialogue than commercial services.
- OPUS-MT uses the CC-BY-4.0 licence, so the README and About box must credit it.

**Still to check**

- Which English-to-Portuguese model has an ONNX version.
- Real translation speed, which hasn't been measured yet.
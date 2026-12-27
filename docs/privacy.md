# ScreenLens privacy

> **Draft, 26 December 2026.** ScreenLens hasn't been released yet. This describes how
> the first version is designed to work, and will be checked against the app before
> release.

## In short

ScreenLens reads your screen and listens to your computer's audio only to translate them.
That work happens on your computer. Your screen, audio and translations are not sent to us.

## What stays on your computer

- Screen images and the text found in them
- Audio and captions
- Translations, including a saved cache that avoids repeating work
- Your settings, profiles and saved screen regions

## What is sent only if you turn it on

**Anonymous usage counts**, at most one record per day:

- a random ID created for your installation
- app version, and whether you use Windows or macOS
- the date
- how many times you used each mode
- your chosen target language

**Feedback**, when you send it:

- your message and its category
- app version, and whether you use Windows or macOS
- contact details, only if you add them

## Connections the app makes

- **Model downloads:** from Hugging Face, or GitHub as a backup, when you choose a
  language that needs one.
- **Update checks:** from GitHub.
- **Usage counts and feedback:** to our service on Cloudflare, only if you opt in.

These services can see your IP address, as with any internet connection.

## IP addresses

We don't store your IP address. To limit abuse, our service stores a scrambled version
(a salted hash) that changes every day.

## Permissions

- **Screen Recording (macOS):** to read text in the area you select.
- **System Audio Recording (macOS):** to caption what your computer is playing.
- **Accessibility (macOS):** for keyboard shortcuts that work in any app.

ScreenLens doesn't record your microphone.

## Website

The website uses Cloudflare Web Analytics, which doesn't use cookies, and Cloudflare
Turnstile to protect its forms from spam.

## Questions

Open an issue at https://github.com/aarmandhal/screenlens/issues. Issues are public, so
please don't include private information.
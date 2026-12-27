# ADR-0005: Use Cloudflare's free plan and store no user content

- **Status:** Accepted
- **Date:** 2026-12-26

## Context

The main features run on the user's computer. A small backend is still useful for
feedback, anonymous usage counts and a website. It should cost nothing and hold as
little data as possible.

## Decision

- **API:** a Cloudflare Worker written in TypeScript, with two MVP endpoints:
  `/v1/feedback` and `/v1/ping`.
- **Database:** Cloudflare D1.
- **Website:** Cloudflare Pages.
- **Plan:** the free plan, with no payment method on the account.
- Feedback and usage pings are off until the user turns them on.
- Screen content, audio, recognised text and translations are never sent to this backend
  in the MVP.
- Raw IP addresses are never stored. Rate limiting uses a salted hash that changes daily.

## Alternatives considered

- **AWS:** its free plan ends after six months.
- **Render:** free services go to sleep, so the first request is slow.
- **No backend:** simplest, but gives no easy feedback route or usage numbers.

## Consequences

**Good**

- There is no hosting bill and no server to maintain.
- If the backend is down, translation still works.
- A data leak would expose very little.

**Bad**

- Requests fail once a daily free limit is reached.
- Usage numbers only cover people who opted in, so they undercount real use.
- Cloudflare could change its free limits.

A cloud translation option may be added after v0.1.0. It would send user text or audio to
a server, so it needs its own ADR and an update to the privacy document first.
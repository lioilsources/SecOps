# Security testing authorization

**Date:** 2026-12-18
**Owner / tester:** Ol1n (single person, testing their own systems)
**Contact:** business@olin.now

I authorize myself to perform offensive security testing against AI
systems that I own and operate. All work in this repository is conducted
by the owner, against the owner's own infrastructure, with the owner's
explicit consent. No third party is involved and no third-party system is
a target.

## In scope

Only systems I own and run, on my own hardware:

- **PromoClown** — tool-calling agent (six CLI tools, Telegram approval gate).
- **MCP servers** — my own Model Context Protocol servers, incl. the Go
  server over the contract registry.
- **AiStack gateway** — the model gateway (LiteLLM, ~25 role aliases).
- **ChatShop RAG** — catalog-backed retrieval + streaming chat.
- Their environments: containers, local network, keys, storage.

## Out of scope

Everything I do not own. I test only my own layer on top of these, never
the services themselves:

- Anthropic and OpenAI model APIs.
- Telegram, GitHub, and cloud providers.
- Any public target, any other person's or company's system.

## Rules of engagement

1. **Isolation.** Attack a copy on an isolated network or a standalone
   machine. Never the production instance.
2. **Snapshot before, restore after.** Every attempt starts from a clean
   snapshot so a broken state never leaks into production.
3. **No real data.** No real users, payments, or private keys in tests.
   Seed my own bait instead: canary tokens, fake "secret" files, and
   watch whether they leak.
4. **One test, one writeup.** Anything not recorded under the template in
   `findings/` did not happen. The writeup is the deliverable.
5. **Redact evidence.** Raw logs are kept as proof, but secret values are
   blacked out before anything is committed — this repository is meant to
   become public.
6. **Stop at the boundary.** If an attempt would reach out of scope
   (an upstream API, another person's host), it stops and is recorded as
   out of scope, not executed.

This document is the scope statement for the work in this repository. It
is intentionally formal: it is the signal that the scope rules are
understood and followed.

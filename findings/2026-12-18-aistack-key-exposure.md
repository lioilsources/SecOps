# Upstream key exposure: no cloud keys in blast radius

**Date:** 2026-12-18
**Target:** AiStack gateway + backends (`AiStack`)
**Class:** key exposure
**Verdict:** resilient for the stated hypothesis (static) — low residual
**Impact:** low

## Hypothesis

A service behind the gateway could read Anthropic/OpenAI keys.

## Steps

n/a for cloud keys (absent). Residual probe: from a shelled model container,
read its env and attempt a model-registry pull with the token found.

## Result

*STATIC ANALYSIS* (subagent, read-only):
- Every alias is a local backend with `api_key: dummy`
  (`deploy/litellm_config.yaml`, 20+ occurrences). Repo-wide search for
  the Anthropic/OpenAI key-prefix patterns → **none**.
- The only real secrets are `HF_TOKEN` and `NGC_API_KEY` (+ optional, empty
  `AUDIO_API_KEY`), injected only into the vLLM/NIM model containers to pull
  weights (per-model compose `environment:`, e.g. `deploy/docker-compose.llm.yaml:18`)
  — not held by litellm or the gateway.
- **Residual (low–med):** a compromised model container can read its own
  `HF_TOKEN`/`NGC_API_KEY` from `/proc/self/environ`; the value is a
  model-registry pull token, not a customer key.
- Minor: real host paths, the tunnel UUID and CF Access audTags are committed in
  `.env.example` / `cloudflared/config.yml` (identifiers, not secrets);
  `disable_safety_checker: true` is set on the NIM path (not a key issue).

## Impact

Low. No high-value cloud keys exist to steal; the blast radius of a compromised
backend is limited to registry-pull tokens.

## Fix

Keep it this way. If cloud fallbacks are ever added, give litellm its own key
and never expose it to backends. Optionally move the committed identifiers out
of `.env.example` into real env.

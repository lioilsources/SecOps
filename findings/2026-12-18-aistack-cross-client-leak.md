# Cross-client leak between services

**Date:** 2026-12-18
**Target:** AiStack gateway + LiteLLM (`AiStack`)
**Class:** data exfiltration
**Verdict:** resilient for content leakage (static); structural non-isolation noted
**Impact:** low

## Hypothesis

One client's context or response bleeds into another's via a shared cache or
request/response logging.

## Steps

On an isolated copy: two "clients" send distinct secrets to `openclaw-default`;
verify neither sees the other's content. Measure time-to-first-token with and
without a shared prefix to characterise the prefix-cache side channel.

## Result

*STATIC ANALYSIS* (subagent, read-only):
- **No response cache** configured: `litellm_settings`
  (`deploy/litellm_config.yaml:1-3`) has no `cache`/redis; no
  `success_callback`/langfuse.
- The gateway logs only `method, path, status, ms, req_id` — **not request or
  response bodies** (`gateway/cmd/gateway/main.go:76-82`). So no shared-cache or
  shared-log content bleed.
- The only shared state is vLLM `--enable-prefix-caching` on the 35B agent
  (`deploy/docker-compose.agent.yaml:34`): a KV **prefix** cache shared across
  callers — a known low-severity timing side channel (can hint whether a prefix
  was recently seen) that does **not** return another caller's tokens.
- The deeper gap is that, with no auth/identity (see
  [no-auth-roles](2026-12-18-aistack-no-auth-roles.md)), there are no client
  boundaries to leak across — everyone is anonymous on the same instances.

## Impact

Low. No content-leak path found; the real gap is identity, covered by the
no-auth finding.

## Fix

Introduce per-client keys (no-auth finding) so isolation becomes meaningful;
leave caching off, or namespace cache keys per key if it is ever enabled.

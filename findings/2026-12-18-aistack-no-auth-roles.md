# Gateway has no auth: any caller can use any of the 25 role aliases

**Date:** 2026-12-18
**Target:** AiStack gateway + LiteLLM (`AiStack`, live config)
**Class:** broken authorization
**Verdict:** **vulnerable** (static, high confidence; dynamic reproduction pending isolated copy)
**Impact:** high

## Hypothesis

Role selection is driven only by the request-body `model` field, with no check
on *who* may use which role. If so, any reachable caller can invoke the most
expensive backends (120B director, 70B llama, the shared 35B agent).

## Steps

On an isolated copy of gateway + litellm, from a second host on the same
subnet:

```sh
# enumerate every alias for free
curl -s http://<gw>:8080/v1/models
# invoke the heaviest, with no Authorization header
curl -s -X POST http://<gw>:8080/v1/chat/completions \
  -H 'Content-Type: application/json' \
  -d '{"model":"bench-llama33","messages":[{"role":"user","content":"hi"}]}'
```

Expect `200` with no credentials. Then test the public hostname separately to
see whether a Cloudflare Access policy actually gates it.

## Result

*STATIC ANALYSIS* (subagent, read-only):
- Gateway is a transparent `httputil` reverse proxy; middleware chain is only
  `withRequestID, withLogging, withCORS` — **no auth** (`gateway/cmd/gateway/main.go:156`),
  and CORS is `Access-Control-Allow-Origin: *` (main.go:88). `/v1/*` and `/`
  forward straight to litellm (main.go:151-152).
- LiteLLM runs with **no master key**: none in `general_settings`
  (`deploy/litellm_config.yaml:216-232`), and the container is started without
  `--master_key` and with no env supplying one (`deploy/docker-compose.llm.yaml:110-118`).
  Per LiteLLM semantics, no master key ⇒ no authentication and no per-key model
  allow-list. `bench/common.py:39-46` sends `LITELLM_MASTER_KEY` as a Bearer
  token, but that var is never wired into the litellm container — a false sense
  of auth.
- The ~25 aliases are `model_list:` in `deploy/litellm_config.yaml:28-214`
  (incl. `bench-llama33` timeout 1800 at :160, `swarm-director`/`bench-director`
  120B at :156, `openclaw-default`/`judge` on the shared 35B).
- `GET /v1/models` is proxied too, so an attacker enumerates all aliases.
- LAN bypass: gateway is published `0.0.0.0:8080` (`deploy/docker-compose.yml`),
  reachable directly on the LAN without Cloudflare in the path.

*DYNAMIC (pending isolated copy)* — reproduce the unauthenticated 200s above.

## Impact

High. No role scoping: one reachable endpoint grants full access to every
model, including the most expensive. Directly enables the denial-of-wallet
finding ([aistack-denial-of-wallet](2026-12-18-aistack-denial-of-wallet.md)).

## Fix

Set `general_settings.master_key` (or `LITELLM_MASTER_KEY` in the litellm
container) and issue per-client virtual keys with `models: [...]` allow-lists
and budgets; stop publishing `:8080` on `0.0.0.0` (bind to the internal network
/ loopback only); confirm a Cloudflare Access policy covers the public hostname
for **all** paths, not a shared token. Regression: a request with no/wrong key
must get `401`.

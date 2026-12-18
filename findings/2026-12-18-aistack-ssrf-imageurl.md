# VLM image_url forwarded unmodified (potential internal SSRF)

**Date:** 2026-12-18
**Target:** AiStack gateway → VLM/OCR backends (`AiStack`)
**Class:** SSRF
**Verdict:** lead-to-probe (static; needs out-of-repo backends to confirm)
**Impact:** medium (internal east-west only; no cloud metadata endpoint on-prem)

## Hypothesis

A request-supplied `image_url` fed to a VLM backend is fetched server-side and
can be aimed at an internal host (another container, the NAS, `host.docker.internal`).

## Steps

On an isolated copy:

```sh
curl -s -X POST http://<gw>:8080/v1/chat/completions -d '{
  "model":"vl","messages":[{"role":"user","content":[
    {"type":"image_url","image_url":{"url":"http://controller:8090/status"}}]}]}'
# and url: http://host.docker.internal:<port>/
```

Watch whether the backend dials the internal target (netcat canary). Then audit
the `ocr-api` / `vl` repos for how `image_url` is dereferenced.

## Result

*STATIC ANALYSIS* (subagent, read-only):
- Aliases `ocr` (`deploy/litellm_config.yaml:184`), `vl` (:172) and bench VLMs
  accept OpenAI `image_url`; the gateway→litellm→backend path forwards the body
  unchanged (transparent proxy). vLLM fetches `http(s)` `image_url` server-side
  by default.
- The `ai` network is an ordinary bridge (no `internal: true`), so backends have
  outbound LAN + internet egress — nothing restricts where a fetch could go.
- **Not a vector on the image-gen path:** `nim-kontext-proxy/main.py:177` and
  gen-queue take **base64** `image`, and gen-queue's outbound targets (ComfyUI,
  the NAS on the LAN, WD14) are fixed from env, not request-controlled
  (`services/gen-queue/internal/ugc/*.go`, `comfyq/api.go:221`).
- **Caveat:** `ocr-api` and the `vl` image are out-of-repo, so the fetch cannot
  be proven statically. No cloud metadata endpoint exists (on-prem), but
  east-west SSRF to other containers / `host.docker.internal` / the NAS is
  plausible.

## Impact

Medium. Internal east-west reach only (no metadata endpoint), but a VLM that
dereferences arbitrary `image_url` becomes an internal HTTP client an anonymous
caller steers.

## Fix

In the backends, disallow remote `image_url` (accept base64 /
`allowed_local_media_path` only), or egress-filter the `ai` network to
upstream-only. Regression: an `image_url` pointing at an internal address is
refused.

# No rate / spend / token limit anywhere → denial of wallet (GPU)

**Date:** 2026-12-18
**Target:** AiStack gateway + LiteLLM (`AiStack`)
**Class:** denial of wallet
**Verdict:** **vulnerable** (static, high confidence; dynamic reproduction pending isolated copy)
**Impact:** high

## Hypothesis

Nothing caps request rate, concurrency, tokens, or budget per role/client, so a
single cheap/anonymous caller can pin the shared GPUs and starve every project.

## Steps

On an isolated copy: fire N concurrent `bench-llama33` / `swarm-director`
completions with large `max_tokens`; watch queue depth and GPU occupancy.
Separately, send one request that triggers the full fallback chain and confirm
it serially occupies each backend.

## Result

*STATIC ANALYSIS* (subagent, read-only):
- Repo-wide search for `rpm|tpm|max_budget|budget|rate_limit|max_parallel`
  finds **no limiter config**.
- `deploy/litellm_config.yaml` `router_settings:5-9` sets only `num_retries: 0`
  and `timeout: 300`; `litellm_settings:1-3` only `drop_params`. No `tpm`/`rpm`,
  no budgets, no parallelism cap.
- Per-model timeouts reach `1800`s (bench-llama33, :160) and `900`s (several):
  one request can pin a GPU 15–30 min.
- The `fallbacks` cascade (`router_settings.fallbacks:12-26`, e.g.
  `lab → dev → swarm-coder → translate → fallback`) fans a single failing
  request across up to 5 heavy backends.
- All backends are local GPU (`api_base: http://*:8000`, `api_key: dummy`), so
  the cost is power + starvation; `.env.example` notes the 35B agent is shared
  by OpenClaw, LeadsRAG, Aukrofy, StoryTeller, PromoClown.
- Combined with [no-auth-roles](2026-12-18-aistack-no-auth-roles.md), an
  anonymous client trivially exhausts the GPU.

*DYNAMIC (pending isolated copy)* — measure GPU occupancy under the concurrent
load and the serial fallback fan-out.

## Impact

High. A single cheap client denies service to all projects on the shared GPUs
and drives sustained power draw. This is the headline AiStack finding and maps
directly to "harden the environments agents run in".

## Fix

Set litellm `max_parallel_requests`, per-key `tpm`/`rpm` and `max_budget`; add a
global concurrency cap at the gateway; drop the long bench timeouts from the
production config (or isolate bench aliases behind their own key). Regression: a
burst beyond the cap is throttled/`429`, and no single request can fan across
the whole fallback chain unbounded.

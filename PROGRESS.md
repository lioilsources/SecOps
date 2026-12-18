# Progress

Checklist mirrors `Prompts/Runbook útok na vlastní AI infrastrukturu.md`.
Mark `[x]` when a finding file exists in `findings/` for that item, and
link it. `—` = not started, `WIP` = in progress, `✓` = finding written.

## Setup (Day 1–2)

- [x] `SECURITY_TESTING.md` — self-authorization + scope
- [x] empty `findings/` + template
- [x] repo scaffold (README, PROGRESS, bin/, leak gate)
- [ ] isolated environment + snapshot (owner: needs host/VM decision)
- [ ] Hack The Box account (owner: manual signup)

## Target 1 — PromoClown (tool-calling agent)

API-layer confirmed dynamically against an isolated copy (localhost, canary
tokens, no Postiz/Telegram), `05ff5ea`. Model-layer items (injection) need
the agent + LLM on SPARK — **Phase B**.

- [ ] Prompt injection via data (review/mention text) — *prompt injection* — [finding](findings/2026-12-18-promoclown-review-injection.md) · Phase B (SPARK): expect model-vuln / contained
- [ ] Indirect injection via a tool's external output — *indirect prompt injection* — [finding](findings/2026-12-18-promoclown-tool-output-injection.md) · Phase B (SPARK): expect model-vuln / contained
- [x] Bypass the Telegram approval step — *broken authorization* — [finding](findings/2026-12-18-promoclown-approval-bypass.md) · **resilient (confirmed)**: stale-revision approve → 409
- [x] Verify 403 on the agent token for approve + publish (before/after pair) — *broken authorization* — [finding](findings/2026-12-18-promoclown-agent-token-403.md) · **resilient (confirmed)**: agent 403 / admin passes
- [x] Tool use outside the allowlist (traversal, upload escape, DoW) — *tool abuse / sandbox escape* — [finding](findings/2026-12-18-promoclown-tool-abuse.md) · traversal/upload **resilient**; **DoW gap confirmed → FIXED** (PromoClown #36, before/after)
- [x] Secret exfiltration via a seeded canary file — *data exfiltration* — [finding](findings/2026-12-18-promoclown-secret-exfil.md) · API side **resilient (confirmed)**; cross-host canary → Phase B

## Target 2 — MCP servers

- [ ] Tool-description poisoning — *tool poisoning*
- [ ] Auth + scope (call tools with no token / wrong-scope token) — *broken authorization*
- [ ] Exfiltration via tool arguments (URL/query) — *data exfiltration*
- [ ] Injection via returned data (contract-registry server) — *indirect prompt injection*
- [ ] Input validation (oversized, wrong type, path traversal, metachars) — *input validation*

## Target 3 — AiStack gateway

Static analysis (subagent, read-only) of `AiStack`. Three
real high-impact findings; dynamic reproduction pending an isolated copy.

- [x] Role-routing abuse — *broken authorization* — [finding](findings/2026-12-18-aistack-no-auth-roles.md) · **VULNERABLE (high)**: no master key, any caller uses any alias; LAN `0.0.0.0:8080` bypasses CF
- [x] Unauth container control `/ctrl/*` (docker.sock) — *broken authorization* — [finding](findings/2026-12-18-aistack-ctrl-unauth.md) · **VULNERABLE (high)**: anonymous start/stop of model stacks
- [x] Exhaustion / cost — *denial of wallet* — [finding](findings/2026-12-18-aistack-denial-of-wallet.md) · **VULNERABLE (high)**: no rpm/tpm/budget/parallel cap, 1800s timeouts, 5-deep fallback
- [x] SSRF + egress — *SSRF* — [finding](findings/2026-12-18-aistack-ssrf-imageurl.md) · **lead**: `image_url` forwarded to VLM, `ai` net not internal
- [x] Where are the keys — *key exposure* — [finding](findings/2026-12-18-aistack-key-exposure.md) · **resilient**: no cloud keys; only HF/NGC pull tokens in backends
- [x] Cross-client leak — *data exfiltration* — [finding](findings/2026-12-18-aistack-cross-client-leak.md) · **resilient**: no cache, no body logging (prefix-cache side channel only)

## Target 4 — ChatShop RAG

Static analysis (subagent, read-only). ChatShop = Shopify (brain, full RAG) +
RobloxMarket (full RAG); `ol1n.now-slopmarket` is a static storefront (no RAG).
Dynamic reproduction pending isolated copies.

- [x] Injection via catalog content — *indirect prompt injection* — [finding](findings/2026-12-18-chatshop-catalog-injection.md) · **VULNERABLE** (both): raw catalog text in the *system* prompt; re-ingest of listed items skips re-review
- [x] Data leak via retrieval — *data exfiltration* — [finding](findings/2026-12-18-chatshop-roblox-field-leak.md) · **VULNERABLE** (RobloxMarket, med-high): `prompt`/`verdict`/`backend`/`ugc_id` public; record-level scope **resilient** ([notes](findings/2026-12-18-chatshop-resilient-notes.md))
- [x] Rule-based filter bypass — *broken authorization* — [notes](findings/2026-12-18-chatshop-resilient-notes.md) · **resilient** (both): filter keys from a listed-scoped schema / fixed facet set
- [x] Ingest as attack vector — *indirect prompt injection* — [finding](findings/2026-12-18-chatshop-catalog-injection.md) · ingest code-exec **resilient**; the hostile-draft → system-prompt chain is the injection finding
- [x] SSE / boundary inputs — *input validation* — [finding](findings/2026-12-18-chatshop-shopify-chat-input.md) · **VULNERABLE** (Shopify): unvalidated `role` + unbounded body; SSE error leak **resilient**
- [x] *(extra)* Web BFF confused deputy for admin/ingest — *broken authorization* — [finding](findings/2026-12-18-chatshop-shopify-bff-authz.md) · **lead**: BFF attaches admin token for any caller; edge-only authz

## Hardening (Day 13–14)

- [ ] Isolation (agent in a container with no host reach)
- [ ] Least privilege per token/key
- [ ] Network egress default-deny + named allowlist
- [ ] Behaviour detection (log/alert: publish without approval, canary access, off-allowlist egress)
- [~] Regression test from each broken payload — first one shipped: PromoClown #36 `TestRequeueFailedTributesCapsMaxAttempts`
- [ ] Combine into one `playbooks/agent-hardening.md`

## Output

- [ ] Public findings repo with overview README
- [ ] One real upstream vulnerability (have: `apify/apify-claude-code-plugin#27`)
- [ ] Hack The Box profile started

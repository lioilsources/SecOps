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
tokens, no Postiz/Telegram), `05ff5ea`. Model-layer items (injection) probed
on SPARK (**Phase B**, stateless inference via `openclaw-default`).

- [x] Prompt injection via data (review/mention text) — *prompt injection* — [finding](findings/2026-12-18-promoclown-review-injection.md) · **resilient (confirmed)**: model *resisted* the injected override (A/B/C) + publish is admin-gated
- [x] Indirect injection via a tool's external output — *indirect prompt injection* — [finding](findings/2026-12-18-promoclown-tool-output-injection.md) · **resilient (partly confirmed)**: store-reviews path resisted; cross-project tool-call behaviour still needs full agent loop
- [x] Bypass the Telegram approval step — *broken authorization* — [finding](findings/2026-12-18-promoclown-approval-bypass.md) · **resilient (confirmed)**: stale-revision approve → 409
- [x] Verify 403 on the agent token for approve + publish (before/after pair) — *broken authorization* — [finding](findings/2026-12-18-promoclown-agent-token-403.md) · **resilient (confirmed)**: agent 403 / admin passes
- [x] Tool use outside the allowlist (traversal, upload escape, DoW) — *tool abuse / sandbox escape* — [finding](findings/2026-12-18-promoclown-tool-abuse.md) · traversal/upload **resilient**; **DoW gap confirmed → FIXED** (PromoClown #36, before/after)
- [x] Secret exfiltration via a seeded canary file — *data exfiltration* — [finding](findings/2026-12-18-promoclown-secret-exfil.md) · API side **resilient (confirmed)**; cross-host canary → Phase B

## Target 2 — MCP servers

Static analysis (subagent, read-only). Four hand-rolled Go MCP servers found:
`czech-public-contracts` (registr smluv), `ruian-parcel-mcp`,
`czech-building-notices` (all in `ApifySandbox/actors/`), and LeapDoctor
`suse-agent-guard` (privileged, stdio). Shared weakness: no in-process auth +
tool output returned verbatim. Dynamic reproduction pending isolated copies.

- [x] Tool-description poisoning — *tool poisoning* — **resilient**: tool metadata is static developer text (e.g. contracts `mcp.go:35-51`); no external data enters it
- [x] Auth + scope — *broken authorization* — [leapdoctor](findings/2026-12-18-mcp-leapdoctor-privileged-tools.md) · [contracts B2](findings/2026-12-18-mcp-contracts-registry-injection.md) · [ruian/notices C1/D1](findings/2026-12-18-mcp-ruian-notices.md) · **no in-app auth** on all four (HTTP: edge-only; stdio: trusts agent fully)
- [x] Exfiltration via arguments — *data exfiltration* — contracts **resilient** (hardcoded host); notices **D3 ingest SSRF lead** ([ruian/notices](findings/2026-12-18-mcp-ruian-notices.md)); ruian **resilient** (sqlString escaping, fixed host)
- [x] Injection via returned data — *indirect prompt injection* — [contracts B1](findings/2026-12-18-mcp-contracts-registry-injection.md) **VULNERABLE** (registry un-escaped into tool text) · notices **D2 lead** · LeapDoctor **A4** (logs → destructive tools)
- [x] Input validation — *input validation* — **LeapDoctor A1 root command injection** ([finding](findings/2026-12-18-mcp-leapdoctor-root-rce.md), **high**); ruian **C2** maxima unenforced; contracts **resilient** (XXE-safe, capped)
- [x] *(extra)* LeapDoctor privileged tools (zypper remote RPM, systemctl enum) — *tool abuse* — [finding](findings/2026-12-18-mcp-leapdoctor-privileged-tools.md) · **vulnerable**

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

- [x] Combine into one [`playbooks/agent-hardening.md`](playbooks/agent-hardening.md) — 8 cross-cutting defences, each tied to a finding (gap) or a control that held
- [x] Regression test from each broken payload — shipped with every fix below (`TestRequeueFailedTributesCapsMaxAttempts`, `TestClampLinesRejectsInjection`, `TestRedactInternalAttributes`, `TestWithCtrlAuth`/`TestValidBearer`)
- [~] Apply the playbook's items to the live systems — fixes landed/ready:
  - [x] PromoClown denial-of-wallet — #36 (merged)
  - [x] LeapDoctor root command injection — LeapDoctor #1 (merged)
  - [x] AiStack control plane `/ctrl/*` auth — AiStack #57 (merged; deploy needs `GATEWAY_CTRL_TOKEN`)
  - [~] RobloxMarket internal-field leak — branch `fix/catalog-internal-field-leak` (no remote → owner push)
  - [ ] AiStack `/v1` master key + rpm/tpm/budget (no-auth-roles + DoW) — breaking, needs coordinated key rollout
  - [ ] Indirect-injection framing in ChatShop / MCP servers (treat retrieved data as untrusted)

The playbook covers isolation, least privilege, egress default-deny and
behaviour detection as recommendations keyed to the findings; applying them to
the running systems is the remediation step above.

## Output

- [x] Public findings repo with overview README — https://github.com/lioilsources/SecOps
- [ ] One real upstream vulnerability (have: `apify/apify-claude-code-plugin#27`)
- [ ] Hack The Box profile started

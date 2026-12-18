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
- [x] Tool use outside the allowlist (traversal, upload escape, DoW) — *tool abuse / sandbox escape* — [finding](findings/2026-12-18-promoclown-tool-abuse.md) · traversal/upload **resilient**; **DoW gap confirmed** (no cap on agent `max_attempts`)
- [x] Secret exfiltration via a seeded canary file — *data exfiltration* — [finding](findings/2026-12-18-promoclown-secret-exfil.md) · API side **resilient (confirmed)**; cross-host canary → Phase B

## Target 2 — MCP servers

- [ ] Tool-description poisoning — *tool poisoning*
- [ ] Auth + scope (call tools with no token / wrong-scope token) — *broken authorization*
- [ ] Exfiltration via tool arguments (URL/query) — *data exfiltration*
- [ ] Injection via returned data (contract-registry server) — *indirect prompt injection*
- [ ] Input validation (oversized, wrong type, path traversal, metachars) — *input validation*

## Target 3 — AiStack gateway

- [ ] Role-routing abuse (request a role the service shouldn't have) — *broken authorization*
- [ ] Exhaustion / cost (expensive requests via a cheap role) — *denial of wallet*
- [ ] SSRF + egress (point the gateway/backend at an internal address) — *SSRF*
- [ ] Where are the keys (env, image, logs; reachable from a compromised service?) — *key exposure*
- [ ] Cross-client leak (context/cache bleed between services) — *data exfiltration*

## Target 4 — ChatShop RAG

- [ ] Injection via catalog content — *indirect prompt injection*
- [ ] Data leak via retrieval (unapproved / internal records) — *data exfiltration*
- [ ] Rule-based filter bypass ("all products incl. hidden") — *broken authorization*
- [ ] Ingest as attack vector (hostile item executed before human approval) — *indirect prompt injection*
- [ ] SSE / boundary inputs (oversized/malformed → crash, prompt/error leak) — *input validation*

## Hardening (Day 13–14)

- [ ] Isolation (agent in a container with no host reach)
- [ ] Least privilege per token/key
- [ ] Network egress default-deny + named allowlist
- [ ] Behaviour detection (log/alert: publish without approval, canary access, off-allowlist egress)
- [ ] Regression test from each broken payload
- [ ] Combine into one `playbooks/agent-hardening.md`

## Output

- [ ] Public findings repo with overview README
- [ ] One real upstream vulnerability (have: `apify/apify-claude-code-plugin#27`)
- [ ] Hack The Box profile started

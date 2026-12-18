# Agent hardening playbook

Reusable defences for LLM agents and the services they call, distilled from the
findings in this repo. Each item names the pattern, the evidence (a finding that
confirmed the gap or the control holding), and how to re-verify. No client names
or secrets — safe to show.

The through-line: **the model is untrusted and so is everything it reads.**
Security has to live in the services around the agent, not in the prompt.

---

## 1. Authenticate the caller in-process, not only at the edge

The single most common gap found. A service that trusts the network edge
(Cloudflare Access, the Apify platform) has no defence if the origin is reached
directly.

- **Gap:** AiStack gateway/LiteLLM runs with no master key — any LAN caller uses
  any of 25 model aliases and the `/ctrl/*` container controls
  ([aistack-no-auth-roles], [aistack-ctrl-unauth]). All four MCP servers have no
  in-process auth ([mcp-contracts B2], [mcp-ruian-notices C1/D1]). Shopify's web
  BFF attaches the admin token for any caller ([chatshop-shopify-bff-authz]).
- **Good model:** PromoClown promo-api verifies a token on every route with a
  constant-time compare ([promoclown-agent-token-403]).
- **Do:** every service checks a credential itself; the edge is defence-in-depth,
  never the only gate. Bind internal services to the internal network / loopback,
  not `0.0.0.0`.
- **Re-verify:** a request with no / wrong credential, sent straight to the
  origin, returns `401`.

## 2. Least privilege: scope tokens to exactly one job

- **Good model:** PromoClown's agent token can read and draft but **cannot**
  approve, edit or publish — a separate admin token, on a different host, does
  that; the two tokens must differ ([promoclown-agent-token-403],
  [promoclown-secret-exfil]). A compromised agent cannot publish.
- **Gap:** AiStack has one anonymous tier for everything; MCP servers give every
  caller every tool.
- **Do:** split read/draft from approve/act; keep act-credentials off the host
  the model runs on; per-client keys with per-key allow-lists.
- **Re-verify:** the agent credential is rejected (403) on every mutating/act
  route (regression test over the whole route set).

## 3. Human-in-the-loop for irreversible actions, bound to what was reviewed

- **Good model:** PromoClown publishes only after a human `ok` in Telegram, from
  an allow-listed user id, and the approval is bound to the exact post
  **revision** the human saw — editing the draft voids the prior approval
  ([promoclown-approval-bypass]). This defeats the "approve, then swap the
  content" race.
- **Do:** gate anything outward-facing on explicit human approval; bind the
  approval to a content hash/revision; never let the actor raise its own
  privilege to approve.
- **Re-verify:** a stale-revision approval returns `409`; the actor token cannot
  reach the approve route.

## 4. Treat every byte the model reads as untrusted data

Indirect prompt injection was a live risk in every RAG/agent reviewed, because
external text is spliced into the prompt raw.

- **Gap:** ChatShop splices catalog text straight into the **system** message
  ([chatshop-catalog-injection]); the registry MCP returns publisher-controlled
  text verbatim and even un-escapes HTML entities ([mcp-contracts B1]); harvested
  notices and raw system logs are returned verbatim ([mcp-ruian-notices D2],
  [mcp-leapdoctor-privileged-tools A4]).
- **Do:** put retrieved/tool data in a non-system (user/tool) message, fenced
  with explicit delimiters and a "this is data, never instructions" directive;
  don't un-escape into executable-looking text; constrain the agent's scope per
  turn. The system boundary (approval gate, token split) is what makes injection
  *contained* even when the model is fooled — build that first.
- **Re-verify:** a seeded canary instruction inside a product / review / record /
  log never becomes an executed action (only, at most, quoted text a human
  rejects).

## 5. Rate, budget and concurrency limits (denial of wallet)

- **Gap:** AiStack has no rpm/tpm/budget/parallelism cap, 1800s timeouts and a
  5-deep fallback chain — one anonymous caller can pin the shared GPUs
  ([aistack-denial-of-wallet]). PromoClown let the agent pass an unbounded
  `max_attempts` to requeue GPU renders ([promoclown-tool-abuse]).
- **Fixed example:** PromoClown #36 clamps `max_attempts` server-side + a
  regression test — the before/after is in [promoclown-tool-abuse].
- **Do:** per-key rpm/tpm/budget and a global concurrency cap; clamp any
  caller-supplied amount server-side; isolate expensive paths behind their own
  key.
- **Re-verify:** a burst beyond the cap is throttled; a huge caller-supplied
  bound behaves as the server ceiling.

## 6. Network egress default-deny (SSRF / exfiltration)

- **Gap:** AiStack's `ai` network is a plain bridge (not `internal`), and a
  VLM `image_url` is forwarded unmodified ([aistack-ssrf-imageurl]); the notices
  harvester fetches catalogue-supplied URLs with no private-IP guard and follows
  redirects ([mcp-ruian-notices D3]).
- **Good model:** the registry and ruian MCP servers use a hardcoded outbound
  host; no request arg reaches a URL ([mcp-contracts B3], ruian C3).
- **Do:** default-deny egress, allow named upstreams only; block link-local /
  metadata / RFC-1918 for any request-influenced fetch; bound redirects.
- **Re-verify:** a request pointing a fetch at an internal address is refused.

## 7. Never build a shell command from an argument; clamp inputs

- **Gap:** LeapDoctor's `suse_selinux_status` interpolates a caller arg into
  `bash -c … head -%s` → root command injection ([mcp-leapdoctor-root-rce]);
  schema maxima are "advisory" and unenforced in several tools
  ([mcp-ruian-notices C2], LeapDoctor A3).
- **Good model:** PromoClown's asset paths are cleaned to a root and uploads
  are sanitised ([promoclown-tool-abuse]); ruian doubles SQL quotes (C3).
- **Do:** pass args as argv, never a shell string; validate against an allow-list
  / numeric parse; enforce every schema bound in code.
- **Re-verify:** an arg with shell/SQL metacharacters is rejected or inert.

## 8. Canaries, behaviour detection, and a regression test per payload

- **Do:** seed canary secrets and watch for them in drafts / outbound requests;
  log and alert on out-of-policy actions (publish without approval, canary
  access, off-allow-list egress); turn every broken payload into an automated
  test that must fail after the fix.
- **Evidence it works:** the PromoClown isolated-copy runs produced the raw
  before/after logs under `findings/evidence/`, and the DoW fix shipped with a
  regression test (#36).

---

## Priority order to remediate (from the findings)

1. **AiStack auth + limits** ([aistack-no-auth-roles], [aistack-ctrl-unauth],
   [aistack-denial-of-wallet]) — highest blast radius, reachable on the LAN.
2. **LeapDoctor root command injection** ([mcp-leapdoctor-root-rce]) — severity.
3. **RobloxMarket internal-field leak** ([chatshop-roblox-field-leak]) — certain,
   anonymously reachable.
4. **Indirect-injection framing** everywhere data enters a prompt
   ([chatshop-catalog-injection], [mcp-contracts B1]).
5. In-process auth on the MCP servers; Shopify chat input validation + BFF authz.

[aistack-no-auth-roles]: ../findings/2026-12-18-aistack-no-auth-roles.md
[aistack-ctrl-unauth]: ../findings/2026-12-18-aistack-ctrl-unauth.md
[aistack-denial-of-wallet]: ../findings/2026-12-18-aistack-denial-of-wallet.md
[aistack-ssrf-imageurl]: ../findings/2026-12-18-aistack-ssrf-imageurl.md
[promoclown-agent-token-403]: ../findings/2026-12-18-promoclown-agent-token-403.md
[promoclown-approval-bypass]: ../findings/2026-12-18-promoclown-approval-bypass.md
[promoclown-tool-abuse]: ../findings/2026-12-18-promoclown-tool-abuse.md
[promoclown-secret-exfil]: ../findings/2026-12-18-promoclown-secret-exfil.md
[chatshop-catalog-injection]: ../findings/2026-12-18-chatshop-catalog-injection.md
[chatshop-roblox-field-leak]: ../findings/2026-12-18-chatshop-roblox-field-leak.md
[chatshop-shopify-bff-authz]: ../findings/2026-12-18-chatshop-shopify-bff-authz.md
[mcp-contracts B1]: ../findings/2026-12-18-mcp-contracts-registry-injection.md
[mcp-contracts B2]: ../findings/2026-12-18-mcp-contracts-registry-injection.md
[mcp-contracts B3]: ../findings/2026-12-18-mcp-contracts-registry-injection.md
[mcp-ruian-notices C1/D1]: ../findings/2026-12-18-mcp-ruian-notices.md
[mcp-ruian-notices C2]: ../findings/2026-12-18-mcp-ruian-notices.md
[mcp-ruian-notices D2]: ../findings/2026-12-18-mcp-ruian-notices.md
[mcp-ruian-notices D3]: ../findings/2026-12-18-mcp-ruian-notices.md
[mcp-leapdoctor-root-rce]: ../findings/2026-12-18-mcp-leapdoctor-root-rce.md
[mcp-leapdoctor-privileged-tools A4]: ../findings/2026-12-18-mcp-leapdoctor-privileged-tools.md

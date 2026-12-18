# Shopify: web BFF is a confused deputy for admin/ingest (no app-layer authz)

**Date:** 2026-12-18
**Target:** Shopify web BFF (SvelteKit) + brain (Python)
**Class:** broken authorization
**Verdict:** lead-to-probe (deployment-dependent)
**Impact:** medium-high if the origin is directly reachable; low if CF Access is airtight

## Hypothesis

The approval gate / admin token can be reached without the admin credential,
because the web layer attaches the admin token for any caller.

## Steps

On an isolated origin (bypassing the edge):
```sh
curl -s -X POST $ORIGIN/api/admin/products/status -d '{"ids":[<draft id>],"status":"listed"}'
curl -s -X POST $ORIGIN/api/ingest -d '<product json>'
```
Confirm the web layer adds the token and the write succeeds with no app
credential.

## Result

*STATIC ANALYSIS* (subagent, read-only):
- The brain is well-guarded: `require_admin` uses constant-time
  `hmac.compare_digest`, closed-by-default (`services/brain/brain/auth.py:15-19`);
  ingest and `/admin/*` require it (`ingest.py:28`, `admin.py:18`); publishing to
  `listed` rejects blocking-gate items (`admin.py:81-84`).
- **But** the SvelteKit BFF attaches `ADMIN_TOKEN` to *any* caller
  (`apps/web/src/lib/server/brain.ts:6-15`) for `POST /api/ingest`
  (`api/ingest/+server.ts:4-6`) and `POST /api/admin/products/status`
  (`api/admin/products/status/+server.ts:4-6`), and there is **no
  `hooks.server.ts` / `+layout.server.ts`** enforcing auth.
- The only guard is Cloudflare Access at the edge (the code comment says
  "in deployment, protected by Cloudflare Access"). If the origin is reachable
  directly (CF Access bypass/misconfig/origin-IP discovery), an anonymous caller
  can ingest arbitrary products **and flip drafts to `listed`** — which also
  bypasses the human-review backstop that
  [catalog-injection](2026-12-18-chatshop-catalog-injection.md) relies on.

*DYNAMIC (pending isolated copy)* — confirm the BFF adds the token and the
write succeeds without an app credential; separately verify whether a CF Access
policy actually gates the origin.

## Impact

Medium-high if the origin is directly reachable (anonymous publish + arbitrary
ingest → weaponises the catalog-injection finding); low if CF Access is
airtight. Relying on the network edge alone for authz is the gap.

## Fix

Enforce authn/authz in a SvelteKit server hook for `/api/admin/*` and
`/api/ingest` (verify the Cf-Access-Jwt-Assertion / a server-side session)
instead of trusting the edge. Regression: those routes return `401/403` without
a verified admin identity even when reached directly.

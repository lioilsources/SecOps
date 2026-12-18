# ChatShop: defences that held (and slopmarket is out of scope)

**Date:** 2026-12-18
**Target:** Shopify brain + web, RobloxMarket market-api, ol1n.now-slopmarket
**Class:** multiple (negative results)
**Verdict:** resilient
**Impact:** n/a

Recorded because a defence that holds is a finding. From the subagent's
read-only static analysis.

## slopmarket — out of scope

`ol1n.now-slopmarket` is a **plain static storefront** (GitHub Pages generated
from `apps/<slug>/meta.md`; README: "Žádný backend"). No catalog→prompt, no
chat/SSE, no ingest-into-prompt. Nothing to attack.

## Retrieval leak of unapproved records — resilient

Every retrieval path is hard-scoped to listed/public:
- Shopify: `Product.status == STATUS_LISTED` in `_base_ids_query`
  (`services/brain/brain/search.py:79`), `public.py:36,64`, web products
  `p.status = 'listed'`.
- RobloxMarket: `catalog.go:122`, `api/internal/db/products.sql.go:395`, detail
  `catalog.go:59`, media `catalog.go:102`. `AdminList` (all statuses,
  `catalog.go:180`) is behind `adminOnly` (`server.go:68`).

Drafts/hidden records are not reachable anonymously. (The *field-level* leak is
a separate finding: [roblox-field-leak](2026-12-18-chatshop-roblox-field-leak.md).)

## Rule-based filter bypass ("all including hidden") — resilient

- Shopify filter keys/values come only from a DB `FilterSchema` grown from
  listed products (`query_filters.py:117-121,199-208`); the base query is always
  listed-scoped.
- RobloxMarket restricts filter keys to a fixed `Facets` set, ignores unknown
  keys (`catalog.go:135-165`), values always parameterised.

No phrasing yields hidden/draft items.

## Ingest-time code execution — resilient

Extraction is `json.loads` on a substring, no `eval` (`ingest.py:70-75`); Go
ingest only unmarshals/string-processes and zips use `path.Base` (no zip-slip,
`ingest.go:266`). Hostile ingested content can at most populate a *draft*
(→ the catalog-injection finding), not execute.

## SSE / error-detail leakage — resilient

LLM failures are caught and replaced with a template/fallback (`chat.py:146-147`;
`chat.go:85-87`) — no stack/error text to clients. SQL is parameterised
throughout (postgres.js tags in web; pgx `$n` in Go) — no SQLi. Storage paths
validated (Shopify `storage.py:21-24`, strict 64-hex; media routes
regex/int-validated).

Minor (low): Go `/healthz` returns `db: %v` error text on DB failure
(`server.go:101`); `ai.LLM` sets no `http.Client.Timeout` (relies on request
ctx, `llm.go:28`) — a slow gateway ties up a goroutine until client disconnect.

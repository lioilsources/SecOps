# RobloxMarket: internal fields (prompt, QA verdict, pipeline) leak to the public catalog

**Date:** 2026-12-18
**Target:** RobloxMarket `market-api` (Go)
**Class:** data exfiltration (field-level broken authorization)
**Verdict:** **vulnerable** (static, high confidence; dynamic reproduction pending isolated copy)
**Impact:** medium-high
**Status:** **FIX READY** — branch `fix/catalog-internal-field-leak` (`redactInternalAttributes` in `scanCards` + `TestRedactInternalAttributes`); strips `ugc_id`/`prompt`/`backend`/`source_pipeline`/`verdict`/`verdict_reasons`. RobloxMarket has no git remote, so the branch awaits a push by the owner (Go vet/build/unit test green; full `make test` = Postgres e2e + svelte-check pending owner env).

## Hypothesis

Internal-only fields that should never leave the DB are retrievable by
anonymous users through the public catalog.

## Steps

On an isolated copy: ingest/list one asset, then

```sh
curl -s $API/api/products | jq '.[0].attributes'
curl -s $API/api/products/<slug> | jq '.attributes'
```

Assert absence of `prompt`, `verdict`, `verdict_reasons`, `backend`,
`source_pipeline`, `ugc_id`. Repeat via the chat `products` SSE frame.

## Result

*STATIC ANALYSIS* (subagent, read-only):
- Ingest writes **everything** into the single `attributes` JSONB —
  `api/internal/ingest/ingest.go:316-335` packs `prompt` (the generation
  prompt), `verdict` + `verdict_reasons` (internal QA), `backend` /
  `source_pipeline` / `ugc_id` (internal architecture) alongside public fields.
- The public `Card` ships that blob verbatim: `Attributes json.RawMessage`
  (`api/internal/catalog/catalog.go:63`), populated raw at `catalog.go:85-86`.
- Returned to anonymous clients by `GET /api/products`
  (`api/internal/httpapi/catalog.go:33-38`), `GET /api/products/{slug}`
  (`catalog.go:77,89`), and the chat `products` SSE event
  (`api/internal/httpapi/chat.go:81`).
- Contrast: Shopify deliberately splits public `attributes` from a private
  `source_meta` column (`services/brain/brain/models.py:74-77`) and never
  serialises `source_meta`. RobloxMarket has **no such split** — the
  `catalog.go:34` comment ("style deliberately absent from facets") shows the
  author restricted *filtering* but not *disclosure*.

*DYNAMIC (pending isolated copy)* — confirm the internal keys appear in the
anonymous responses above.

## Impact

Medium-high. Every listed product leaks a reproducible generation prompt (IP: a
competitor can regenerate equivalents), internal QA judgments, and internal
pipeline identifiers, to any anonymous visitor.

## Fix

Whitelist public attribute keys when building `Card.Attributes` (the `Facets`
set + `style`), or move `prompt`/`verdict*`/`backend`/`source_pipeline`/`ugc_id`
to a private column (mirror Shopify's `source_meta`) and strip before
serialising in `NewCard`/`scanCards`. Regression: a listed product's public
JSON contains no internal key.

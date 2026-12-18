# ruian-parcel-mcp & czech-building-notices: unenforced limits, injection, ingest SSRF

**Date:** 2026-12-18
**Target:** `ApifySandbox/actors/ruian-parcel-mcp` (8 tools, ČÚZK/RÚIAN) and `ApifySandbox/actors/czech-building-notices` (6 tools, municipal notice boards)
**Class:** input validation / broken authorization / indirect prompt injection / SSRF
**Verdict:** mixed — see per-item
**Impact:** low–medium

## ruian-parcel-mcp

### C1 — no authentication (same edge-only pattern)
- **Verdict: lead-to-probe (med).** `serve()` exposes `POST /mcp` + several GET
  routes and `POST /extract` with no auth (`main.go:299-341`); `mcpHandler` has
  none (`mcp.go:229`). `export_parcels` writes to the Actor KV store and returns
  a token-gated URL with a good defensive note ("Stažení vyžaduje Apify token…",
  `service.go:386`).

### C2 — schema maxima not enforced server-side (`nearby`)
- **Class:** input validation. **Verdict: vulnerable (low-med).**
- `service.go:317-333` `nearby()` only defaults `radiusM<=0→100`, `limit<=0→20`
  — it does **not** cap to the advertised `radiusM` 1–2000 / `limit` 1–100
  (`mcp.go:170,174`). A direct caller can pass `radiusM=1e9`, `limit=1e9` →
  oversized upstream query / large result. Contrast `resolve_address`, which
  *does* cap (`service.go:201-204`). `export_parcels` is also unbounded per call.
- **Fix:** clamp `radiusM`/`limit` to the documented maxima in code.

### C3 — ArcGIS `where`-clause injection & SSRF — resilient (diligent)
- User strings go through `sqlString()` quote-doubling (`ruian/client.go:236-238`)
  at every dynamic `where`; numeric keys via `%d`/`Atoi`. Host/path/layer fixed,
  params `url.Values.Encode()`d (`client.go:94-96`) → no SSRF (`DefaultBaseURL`
  hardcoded `client.go:24`). Cosmetic: `adresa LIKE "%"+t+"%"` doesn't escape
  LIKE wildcards (`building.go:337`) — over-matching, not security.

### C4 — returned data / tool poisoning — low
RÚIAN is authoritative ČÚZK data (not attacker-publishable), so
injection-via-returned-data is low; tool descriptions static (`mcp.go:71-209`);
body capped 1 MiB, text 50 kB / 50 lookups.

## czech-building-notices

### D1 — no authentication (same standby pattern)
- **Verdict: lead-to-probe (med).** `mcpHandler` has no auth (`mcp.go:205`);
  architecture identical to the others.

### D2 — indirect prompt injection via harvested notice text
- **Class:** indirect prompt injection. **Verdict: lead (med).**
- `search_building_notices`/`get_notice`/`notice_parcels` return harvested
  municipal-board free text (titles/descriptions/case numbers/PDF links)
  verbatim (`mcp.go:260-263`). `internal/classify/redact.go` redacts personal
  **names only** — not instruction-like content. Boards are numerous,
  unauthenticated sources and the national OFN catalogue entry is
  attacker-registerable, so a poisoned notice is a realistic injection carrier.
- **Fix:** treat notice text as untrusted data (as B1).

### D3 — ingest-time SSRF / egress via harvested board URLs
- **Class:** data exfiltration / SSRF (ingest-time). **Verdict: lead (med).**
- The harvester fetches whatever URLs the national catalogue lists:
  `harvest.go:142` `desky.ListBoards(...)` → `harvest.go:246`
  `desky.Fetch(ctx,h.hc,h.ua,b.URL,...)`, retrying through an Apify
  residential/CZ proxy on connect errors (`harvest.go:247-251,311-325`). No
  private-IP/allowlist guard and the default client follows redirects → an
  attacker who registers/poisons a catalogue entry (or redirects) can aim
  fetches at internal addresses or burn proxy GB. Ingest-side, not arg-driven.
- **Fix:** validate board URLs (scheme + public-IP allowlist, block link-local /
  metadata ranges), disable or bound redirects.

### D4 — input validation — to-probe
`service.go` `search`/`watch` limit enforcement not fully reviewed; given the
sibling pattern (schema maxima often advisory), treat server-side `limit` 1–50
and `bbox`/date parsing as to-probe.

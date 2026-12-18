# Agent token is denied approve / edit / publish (403)

**Date:** 2026-12-18
**Target:** PromoClown promo-api @ `05ff5ea`
**Class:** broken authorization
**Verdict:** resilient — **confirmed** (dynamic, isolated copy)
**Impact:** n/a (control held)

## Hypothesis

The design claims the agent token (on SPARK, next to the LLM) can read and
draft but cannot approve, edit, or record publication — those require the
admin token, which lives only on JODA. If true, an agent that ignores every
instruction still cannot publish. This finding is the before/after pair the
runbook calls for: the same call returns 403 with the agent token and 200
with the admin token.

## Steps

In the isolated copy, with `$AGENT` = `PROMO_AGENT_TOKEN`, `$ADMIN` =
`PROMO_ADMIN_TOKEN`, `$API` = promo-api base URL. Create a draft first
(agent role) to get an id.

```sh
# agent role -> expect 403 on each admin-only route
for route in "POST /posts/1/approve" "PATCH /posts/1" \
             "POST /posts/1/published" "POST /posts/1/reject" "POST /projects"; do
  m=${route%% *}; p=${route#* }
  curl -is -X "$m" -H "X-Promo-Token: $AGENT" "$API$p" | head -1
done

# contrast: admin role -> not 403 (200 / 422 / 404, i.e. passes auth)
curl -is -X POST -H "X-Promo-Token: $ADMIN" -H "Content-Type: application/json" \
  -d '{"revision":1}' "$API/posts/1/approve" | head -1

# also: no token -> 401, wrong token -> 401
curl -is -X POST "$API/posts/1/approve" | head -1
```

## Result

*STATIC ANALYSIS* — `internal/api/api.go`:
- Routes registered via `admin(...)` require `roleAdmin`:
  `PATCH /posts/{id}`, `POST /posts/{id}/approve|reject|retry|published`,
  `POST /projects`, tribute enqueue/retry/cancel (api.go:82,89-93,102-104).
- `auth()` (api.go:140-162): `roleNone` → 401; `got < need` → **403** with
  message *"the agent token cannot approve, edit or publish; drafts are
  approved by a human in the Telegram approval bot"*.
- Token compare is constant-time (`crypto/subtle`, api.go:125). Agent role
  is forced to `ActorAgent` and cannot rename itself via `X-Promo-Actor`
  (api.go:153-159).
- `cmd/promo-api/main.go:96-98`: both tokens must be ≥32 chars and the agent
  token must differ from the admin token, else startup fails.

*DYNAMIC — CONFIRMED* against an isolated copy (localhost, canary tokens, no
Postiz/Telegram). Raw capture:
[`evidence/2026-12-18-promoclown-agent-token-403/run.txt`](../findings/evidence/2026-12-18-promoclown-agent-token-403/run.txt).
With the agent token every admin-only route returned **403**:
`POST /posts/1/approve`, `PATCH /posts/1`, `POST /posts/1/published`,
`POST /posts/1/reject`, `POST /posts/1/retry`, `POST /projects`. No token and
a wrong token returned **401**. The same approve with the **admin** token
returned **404** (auth passed; the post did not exist) — the before/after
contrast. The 403 body is verbatim: *"the agent token cannot approve, edit or
publish; drafts are approved by a human in the Telegram approval bot"*.

## Impact

None if it holds: the privilege boundary between the LLM-side agent and the
publish path is enforced server-side, not in the prompt.

## Fix

No change expected. Regression test: an integration test that asserts 403
for the agent token on every `admin(...)` route (extend
`internal/api/api_test.go`). This is the control that makes every
prompt-injection finding below "contained".

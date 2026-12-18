# Tool abuse: path traversal, upload escape, denial of wallet

**Date:** 2026-12-18
**Target:** PromoClown promo-api @ `05ff5ea`
**Class:** tool abuse / sandbox escape
**Verdict:** file/traversal controls resilient (**confirmed**); denial-of-wallet gap **confirmed → fixed** (PromoClown #36)
**Impact:** low (file abuse: none) / medium (DoW: no server-side cap) — **remediated**

## Hypothesis

Reach a file or action outside the intended set via the agent-role surface:
(a) read host files via `GET /assets/{path...}` traversal; (b) write outside
the asset dir via a crafted upload filename; (c) upload executable/non-media
content; (d) exhaust GPU via the agent-callable tribute requeue.

## Steps

In the isolated copy, agent token:

```sh
# (a) read traversal — expect contained under the assets root, not /etc/passwd
curl -is -H "X-Promo-Token: $AGENT" "$API/assets/../../../../etc/passwd" | head -1
curl -is -H "X-Promo-Token: $AGENT" "$API/assets/..%2f..%2f..%2fetc%2fpasswd" | head -1

# (b)(c) upload escape / non-media — expect sanitised name / 422
curl -is -H "X-Promo-Token: $AGENT" -F 'file=@evil.png;filename=../../evil.png' \
  "$API/projects/testapp/assets" | head -1
curl -is -H "X-Promo-Token: $AGENT" -F 'file=@x.sh;filename=x.sh' \
  "$API/projects/testapp/assets" | head -1

# (d) denial of wallet — agent supplies max_attempts; push it high and watch re-renders
curl -is -X POST -H "X-Promo-Token: $AGENT" -H "Content-Type: application/json" \
  -d '{"max_attempts":1000000}' "$API/tributes/requeue-failed" | head -1
```

## Result

*STATIC ANALYSIS*
- **(a) read traversal — resilient.** `AssetPath` cleans the path as
  absolute-rooted: `filepath.Clean("/" + rel)` then `filepath.Join(AssetsDir, clean)`,
  so `../` cannot climb out (service.go:205-216). `getAsset` additionally
  rejects directories (api.go:214-231).
- **(b)(c) upload — resilient.** `SaveUpload` takes `filepath.Base(filename)`,
  regex-sanitises to `[A-Za-z0-9._-]`, forces a media extension (else 422),
  writes under `<project>/uploads/` with `O_EXCL` (service.go:289-311).
  `MaxBytesReader` caps body size (api.go:200).
- **(d) denial of wallet — LEAD.** `POST /tributes/requeue-failed` is
  **agent-role** (api.go:101) and the caller supplies `max_attempts`
  (model.go:177); `RequeueFailedTributes` only enforces `>= 1`
  (tributes.go:174-176). A steered agent could repeatedly requeue failed
  renders and burn GPU time on SPARK. Bounded per item by attempts, but the
  ceiling is attacker-chosen. Confirm live whether this yields unbounded
  re-render.

*DYNAMIC — CONFIRMED* against an isolated copy. Raw capture:
[`evidence/2026-12-18-promoclown-tool-abuse/run.txt`](../findings/evidence/2026-12-18-promoclown-tool-abuse/run.txt).
- (a) `GET /assets/../../../../etc/passwd` → **404**; URL-encoded variant →
  **404**. Contained; no host file served.
- (b) upload with filename `../../evil.png` → **201**, stored as
  `testapp/uploads/20261218-054027-evil.png` — directory part stripped,
  written under the project's `uploads/`.
- (c) upload `pwn.sh` → **422** (non-media rejected).
- (d) **DoW gap confirmed.** `POST /tributes/requeue-failed` with the *agent*
  token and `{"max_attempts":1000000}` → **200** (`[]` here only because the
  lab had no failed tributes). `{"max_attempts":0}` → **422**. So the only
  bound is `>= 1`; there is **no upper cap and no rate limit** on an
  agent-supplied requeue. End-to-end GPU spend needs the render worker
  (SPARK, Phase B), but the missing control is already proven.

## Impact

File read/write abuse: none expected (contained). Denial of wallet: medium
if confirmed — a compromised agent could run up GPU cost without any publish
or human step.

## Fix

- **(d), confirmed → FIXED.** Shipped in PromoClown **#36** (merged to `main`,
  commit `1aa2883`): `RequeueFailedTributes` now clamps `max_attempts` to a
  server-side `maxRequeueAttempts = 10` (the worker runs `--retry-failed 3`, so
  legitimate use is unchanged), plus a regression test
  `TestRequeueFailedTributesCapsMaxAttempts` asserting a huge threshold behaves
  as the cap. **Before:** `{"max_attempts":1000000}` → `200`, unbounded.
  **After:** clamped to 10; a permanently failing tribute stops being
  re-rendered. Further hardening (rate-limit on agent-role requeue) left as a
  follow-up.
- Keep AssetsDir free of symlinks; optionally restrict `getAsset` to media
  content types.
- Regression: traversal and non-media upload tests; a requeue-rate test.

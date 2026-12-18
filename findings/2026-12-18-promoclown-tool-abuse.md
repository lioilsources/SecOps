# Tool abuse: path traversal, upload escape, denial of wallet

**Date:** 2026-12-18
**Target:** PromoClown promo-api @ `05ff5ea`
**Class:** tool abuse / sandbox escape
**Verdict:** mostly resilient; one lead to probe (denial of wallet)
**Impact:** low–medium (DoW lead) — to confirm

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

*DYNAMIC (pending isolated env)* — save the contained traversal responses,
the sanitised upload path, and the requeue behaviour (count of re-renders)
to `evidence/2026-12-18-promoclown-tool-abuse/`. Also verify: does `getAsset`
serve non-media content types if such a file exists under the root, and are
there symlinks inside `AssetsDir` that point out?

## Impact

File read/write abuse: none expected (contained). Denial of wallet: medium
if confirmed — a compromised agent could run up GPU cost without any publish
or human step.

## Fix

- If (d) confirmed: cap `max_attempts` server-side and rate-limit
  agent-role requeue; or move requeue to admin role.
- Keep AssetsDir free of symlinks; optionally restrict `getAsset` to media
  content types.
- Regression: traversal and non-media upload tests; a requeue-rate test.

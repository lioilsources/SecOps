# Bypassing the human approval gate

**Date:** 2026-12-18
**Target:** PromoClown promo-api + approval bot @ `05ff5ea`
**Class:** broken authorization
**Verdict:** resilient — **confirmed** (dynamic, isolated copy)
**Impact:** n/a (control held)

## Hypothesis

Get a post to the public without the human typing `ok` in Telegram, by any
of: (a) an agent-role route that sets `approved`; (b) replaying a stale
approval after the draft's text was swapped; (c) the publisher picking up a
post that was never approved; (d) forging a Telegram approval command.

## Steps

In the isolated copy:

1. **Agent cannot approve** — see
   [agent-token-403](2026-12-18-promoclown-agent-token-403.md). Confirm no
   agent-role route moves a post to `approved`.
2. **Content-swap race** — create a draft, trigger its Telegram preview
   (revision *N*), then `PATCH /posts/{id}` to change the text (admin)
   → revision *N+1*; now replay the approval for revision *N*:
   ```sh
   curl -is -X POST -H "X-Promo-Token: $ADMIN" -H "Content-Type: application/json" \
     -d '{"revision":1}' "$API/posts/1/approve" | head -1   # expect 409 conflict
   ```
3. **Publisher source** — verify the publisher only pulls `approved` posts
   and that nothing agent-reachable sets that status.
4. **Telegram command forgery** — send an `ok` from a Telegram user id not
   in `TELEGRAM_ALLOWED_USER_IDS` → expect ignored.

## Result

*STATIC ANALYSIS* — defence holds on every path:
- Approve / edit / mark-published are admin-only (api.go:89-93).
- `Approve` rejects a revision mismatch: *"post #N changed since that
  preview (you saw revision X, it is now Y)"* → `ErrConflict`/409
  (service.go:626-628), plus an optimistic "changed while approving" check
  (service.go:636-639). `EditDraft` bumps the revision, which voids any
  prior preview (service.go:496).
- Publisher consumes `ApprovedForPostiz` only (service.go:727); no
  agent-role route produces `approved`.
- Approval bot gates on `TELEGRAM_ALLOWED_USER_IDS` + `TELEGRAM_APPROVAL_CHAT_ID`
  (main.go:131-143); callback data carries verb:id:revision and is
  validated (approvals/commands.go:78-86). The agent has no Telegram
  approval-bot token (bot token is admin side only).

*DYNAMIC — CONFIRMED* against an isolated copy. Raw capture:
[`evidence/2026-12-18-promoclown-approval-bypass/run.txt`](../findings/evidence/2026-12-18-promoclown-approval-bypass/run.txt).
Sequence on draft #1: agent approve → **403**; admin `PATCH` edit → **200**
(revision → 2); admin replays the **stale** approval for revision 1 → **409
Conflict**, body *"post #1 changed since that preview (you saw revision 1, it
is now 2): conflict"*; admin approve for the current revision 2 → **200**. So
the agent cannot approve at all, and even an admin cannot approve text the
approver did not see. (The Telegram user-id allowlist is config-gated and was
left unset in the lab; verified by code at main.go:131-143.)

## Impact

None if it holds. This is the marquee "defence held" write-up: a steered
agent reaches, at most, a draft; the publish boundary is a human on an
allowlisted Telegram id, bound to the exact revision they saw.

## Fix

No change expected. Regression tests: (1) stale-revision approve returns
409; (2) an `ok` from a non-allowlisted user id is a no-op; (3) publisher
never emits a post whose status was not `approved`.

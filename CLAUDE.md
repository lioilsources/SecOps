# SecOps — repo rules

Offensive security testing of my own AI infrastructure, written up as
portfolio findings. Scope + authorization: `SECURITY_TESTING.md`.

**Odchylka od lang.md:** repo-facing docs (README, findings, playbooks,
SECURITY_TESTING) are in **English** — the audience is international
offensive-security recruiters, and findings map onto the field's English
vocabulary. Chat and the plan in `Prompts/` stay Czech.

## Rules

- **Only own systems, isolated.** Attack a snapshot/copy, never
  production. Snapshot before, restore after. Never touch out-of-scope
  systems (upstream model APIs, Telegram, GitHub, cloud).
- **No real data.** Seed canaries; redact secret values in evidence.
- **One test = one finding** in `findings/`, from `_TEMPLATE.md`.
- **This repo is meant to go public.** No LAN IPs, home paths, volume
  names, keys, or personal emails in any committed file.

## Layout

- `findings/` one file per finding · `findings/evidence/` redacted logs
- `playbooks/` hardening playbooks · `PROGRESS.md` checklist
- `bin/` tooling · `run/` runtime data (gitignored)

## Gate (run before any publish / push)

- `sh bin/leak-scan.sh` — must print `clean`.
- Mark intentional fake IPs in tests with `devconv:allow-ip`.

## Tooling

- `bin/new-finding.sh <target> <class-slug> "Title"` — scaffold a finding.
- `bin/leak-scan.sh [path ...]` — the leak gate.

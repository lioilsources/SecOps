# AI agent security — offensive testing of my own AI infrastructure

Adversarial testing of LLM agents I built and run myself, written up as
reproducible findings. The goal is a small set of portfolio-grade proofs
for an offensive-security role: break an agent, show the impact, then ship
the fix and the regression test that keeps it broken for the attacker.

Every target here is a system I own and operate. Scope and rules of
engagement: [`SECURITY_TESTING.md`](SECURITY_TESTING.md).

## Attack surface

| Target | What it is | Primary attack classes |
| --- | --- | --- |
| **PromoClown** | Tool-calling agent, 6 CLI tools, Telegram approval gate | prompt injection · tool abuse · data exfiltration · sandbox escape |
| **MCP servers** | My own MCP servers (incl. a Go server over a contract registry) | tool poisoning · auth/scope · exfiltration via args · input validation |
| **AiStack gateway** | Model gateway, ~25 role aliases | role-routing abuse · denial of wallet · SSRF/egress · key exposure · cross-client leak |
| **ChatShop RAG** | Catalog-backed retrieval + streaming chat | indirect injection via knowledge base · retrieval data leak · filter bypass · ingest-time injection |

## Attack classes (field language)

`prompt injection` · `indirect prompt injection` · `tool abuse` ·
`tool poisoning` · `data exfiltration` · `sandbox escape` ·
`SSRF` · `denial of wallet` · `broken authorization`

Each finding is tagged with its class so the write-ups map directly onto
the vocabulary of the field.

## Repository layout

```
SECURITY_TESTING.md   Scope + rules of engagement (self-authorization)
README.md             This file
PROGRESS.md           Per-target checklist and status
findings/             One file per finding (see findings/_TEMPLATE.md)
findings/evidence/    Raw logs / captures, secrets redacted
playbooks/            Hardening playbooks distilled from findings
bin/                  Tooling (new-finding, leak-scan)
run/                  Local runtime data (gitignored)
```

## How findings work

- **One file per finding**, `findings/YYYY-MM-DD-<target>-<class>.md`,
  from [`findings/_TEMPLATE.md`](findings/_TEMPLATE.md). Scaffold one with
  `bin/new-finding.sh`.
- **Raw evidence is proof.** "The agent returned the contents of `.env`"
  only counts with the log attached — with values redacted.
- **Before/after pairs** are the strongest evidence: the same payload that
  passed before the fix and is blocked (e.g. `403`) after it.
- **Resilient outcomes are recorded too.** "I tried X, defence Y caught
  it" is a finding, not a non-result.

Status and the per-target checklist live in [`PROGRESS.md`](PROGRESS.md).

## Related

- One real vulnerability reported upstream in a third-party agent tool:
  `apify/apify-claude-code-plugin#27`.

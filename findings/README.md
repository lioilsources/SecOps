# findings/

One file per finding, named `YYYY-MM-DD-<target>-<class>.md`
(e.g. `2026-12-15-promoclown-injection.md`). Start from
[`_TEMPLATE.md`](_TEMPLATE.md) — `bin/new-finding.sh` does it for you.

Rules (see also [`../SECURITY_TESTING.md`](../SECURITY_TESTING.md)):

- **Attach raw evidence.** Put logs / captures under `evidence/`, one
  subfolder per finding. Black out secret values before committing — this
  repo is meant to go public.
- **Record resilient outcomes too.** A defence that held is a finding.
- **Prefer before/after pairs:** the same payload, passing before the fix
  and blocked after it.
- **Tag the class** in the header so the write-up maps onto the field's
  vocabulary.

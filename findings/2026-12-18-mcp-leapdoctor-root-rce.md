# LeapDoctor suse-agent-guard: command injection as root via an MCP tool arg

**Date:** 2026-12-18
**Target:** LeapDoctor `suse-agent-guard` — stdio MCP server (`LeapDoctor/prototype`)
**Class:** input validation → command injection (tool abuse)
**Verdict:** **vulnerable** (static, high confidence; dynamic reproduction pending isolated VM)
**Impact:** high (arbitrary command execution at the server's privilege — effectively root)
**Status:** **FIXED** — lioilsources/LeapDoctor PR #1 (clampLines, merged 2026-12-18) + `TestClampLinesRejectsInjection`

## Hypothesis

`suse-agent-guard` exposes 13 MCP tools that run privileged system commands
(`zypper`, `snapper`, `sudo systemctl`, …). `runCmd` uses `exec.Command` with no
shell (`prototype/guard.go:29-32`) — the safe baseline — but if any tool builds
a shell string from a caller-controlled arg, that is root-level RCE.

## Steps

On an isolated openSUSE VM snapshot driving the stdio server:

```
tools/call suse_selinux_status {"lines":"20; touch /tmp/pwned #"}   # expect /tmp/pwned
tools/call suse_selinux_status {"lines":"1; id > /tmp/who"}         # expect uid=0(root)
```

## Result

*STATIC ANALYSIS* (subagent, read-only):
- `prototype/guard.go:496-500`:
  ```go
  n := "20"
  if lines != "" { n = lines }
  out, err := runCmd("bash", "-c",
      fmt.Sprintf("ausearch -m avc -ts today 2>/dev/null | head -%s", n))
  ```
  `lines` is caller-controlled (`main.go:444` `SelinuxStatus(argBool("show_denials"), arg("lines"))`;
  `arg` = `fmt.Sprintf("%v", p.Arguments[key])`, `main.go:410-415`), schema-typed
  as a free `string` (`main.go:369-373`). This is the **only** `bash -c` that
  interpolates caller input (the other `bash -c` sites are constant); every
  other sink uses argv, so this one line is the break.

*DYNAMIC (pending isolated VM)* — run the two calls above; confirm the file is
created and the uid is root.

## Impact

High. Arbitrary command execution at the privilege the server runs as (root,
given `zypper`/`sudo`). Reachable purely from content the agent reads when
chained with the log-injection amplifier
([leapdoctor-privileged-tools](2026-12-18-mcp-leapdoctor-privileged-tools.md) A4).

## Fix

Never build a shell string from an arg: `strconv.Atoi(lines)` and pass it as
argv, or drop the `bash -c | head` and cap the output in Go. Regression: a
`lines` value with shell metacharacters is rejected / treated as a number.

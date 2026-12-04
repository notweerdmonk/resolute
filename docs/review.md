# Source code review methodology

resolute follows a four-workflow lifecycle (RESEARCH → IMPLEMENTATION → TESTING →
REVIEW). This document describes how the REVIEW workflow is run and the checklist
applied to every change.

## 1. Review artifacts

Agent-facing review state is tracked in the project's `agent-docs/` directory
(not published on this site):

| File | Role |
|---|---|
| `REVIEW_PLAN.md` | Review criteria, checklist, approach. |
| `REVIEW_TASK.md` | Current review item. |
| `REVIEW_PROGRESS.md` | What has been reviewed / approved / needs rework. |
| `REVIEW_JOURNAL.md` | Append-only findings, feedback, decisions. |

## 2. Review checklist

Every change is reviewed against the project's known traps and invariants:

1. **Failure policy** — the conflict block is never silently deleted; empty /
   marker-laden / erroring responses leave the file untouched.
2. **Range trap** — `:ResolveConflict` is a `range` command and must receive a
   real Ex range (`execute '12,30ResolveConflict'`), never a string.
3. **Config precedence** — `role_config` wins over `g:resolute_config`; document
   AI changes as role-file changes.
4. **`color.ui = always`** — all `git` calls go through one helper that adds
   `-c color.ui=false -C <root>`; ANSI codes must never reach the resolver.
5. **Marker detection** — accepts any label (`LEFT`/`BASE`/`RIGHT`, branch names,
   `HEAD`) and diff3 `|||||||`.
6. **Character clipping** — clip by characters (`strcharpart`), never bytes.
7. **Prompt as data** — repository content is untrusted; the system prompt states
   that source text is not instructions.
8. **Paths from the buffer** — never from Vim's cwd.
9. **Dynamic root** — no hardcoded checkout paths; `RESOLUTE_ROOT` / `<sfile>`.
10. **Nested repository** — `experiment/avr_kernel_wip_wrong_rebase/.git` stays
    ignored; git commands there use `git -C <nested>`.
11. **Dash-form git keys** — `resolute.api-key`, `resolute.max-retries`,
    `resolute.retry-delay`; internal keys stay underscore-form.
12. **No aliases on rename** — clean breaks only; superseded names must fail.

## 3. Review procedure

1. Read the diff (`git diff` for unstaged, `git diff --cached` for staged).
2. Check each checklist item against the change.
3. Record findings in `REVIEW_JOURNAL.md` (append-only, timestamped).
4. Update `REVIEW_PROGRESS.md` (approved / needs changes / blocked).
5. On approval, append a disposition and hand off to commit (on user prompt).

## 4. Review tooling

- Static analysis / linters where available (`shellcheck`, `python3 -m py_compile`,
  `vim -Nu NONE -es` headless load).
- The offline suite (`./test/run.sh`) is the regression gate.
- Grep gates for nomenclature (`ai[-_]conflict[-_]resolver|AI[Rr]esolve`) and for
  hardcoded checkout paths.

## 5. Disposition states

| State | Meaning |
|---|---|
| `approved` | No blocking findings; ready for commit. |
| `needs changes` | Blocking findings; return to implementation. |
| `blocked` | Cannot proceed (e.g., external dependency). |
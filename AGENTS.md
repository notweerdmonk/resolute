# AGENTS.md — resolute-vim

Project-specific instructions. These take precedence over the global
`~/.config/opencode/AGENTS.md` where they conflict.

---

## 1. What this project is

A Vim plugin that resolves Git merge/rebase conflicts with an LLM (via the
AI editing runtime), while `mergiraf` remains the merge driver.

```
                    git merge / git rebase
                             │
                             ▼
                 ┌───────────────────────┐
                 │  mergiraf (driver)    │   merge.mergiraf.driver
                 │  structural merge     │   (syntax-aware)
                 └───────────┬───────────┘
                             │
              ┌──────────────┴──────────────┐
              │                             │
      clean merge                     conflict left
              │                             │
              ▼                             ▼
         git add / continue      ┌───────────────────────┐
                                 │  resolute │
                                 │  (this plugin)        │
                                 └───────────┬───────────┘
                                             │
                        ┌────────────────────┴────────────────────┐
                        │                                         │
                 interactive mode                          unattended mode
                 :ResolveConflict                          :ResolveAllConflicts
                 one block at cursor                       every block, bottom-up
                 human reviews                             stop on first failure
```

**The AI never runs on a conflict mergiraf could have solved.** It only sees
conflicts that survived the structural merge.

---

## 2. Layout

| Path | Purpose |
|---|---|
| `plugin/resolute.vim` | Load guard, user-configurable defaults, `:commands`. Loaded automatically by Vim's plugin mechanism. |
| `autoload/resolute.vim` | All implementation functions (`resolute#...`). Loaded on first call. |
| `scripts/resolute.bash` | Sourced shell helper: batch driver for `left`/`right`/`ai` modes plus `continue-rebase-and-resolve`. |
| `test/run.sh` | Offline test runner (`vim -Nu NONE -es`). |
| `test/*.vim` | Test fixtures and assertions. |
| `agent-docs/` | Agent-facing project and workflow documents (ignored by Git). |
| `research/` | User reference material (ignored by Git). |
| `scratch/` | Experiments and logs (ignored by Git). |
| `experiment/` | External sample repository used as an acceptance case (ignored by Git). |

File names are **kebab-case**. Function names are snake_case (Vimscript
autoload convention requires it). No Lua.

---

## 3. Configuration precedence — read this before touching config

The AI runtime builds the effective config as:

```python
final_config = merge_deep([config_default, config_extension, role_config])
#   config_default   config_extension   role_config
```

(The AI runtime context module, line 177)

Consequences, all of which have bitten this project before:

1. **`role_config` wins.** The `[default]` section of the AI role file overrides
   both the AI runtime defaults and `g:resolute_config`. Setting an
   AI backend option does nothing if the role file pins one.
2. **AI backend settings therefore live in the role file**, not in
   `g:resolute_config`. Document any AI change as a role-file change.
3. **Keys the role file does not mention are ours to set.** `max_tokens`,
   `request_timeout` and other bounded options are safe to set from
   `g:resolute_config.options` as long as the role file stays
   silent about them.
4. **`config.prompt` is preserved verbatim**, while `user_instruction` is
   flattened by `' '.join(words)` (AI context module, lines 114-125). Any
   multi-line context must go in `config.prompt`. The `user_instruction` is
   only for a one-line directive plus an optional `/role` prefix.
5. **A `/role` token in the instruction selects a role.** If that role does not
   exist in the role file, `load_role_config` raises. `g:resolute_role`
   therefore defaults to empty (inherit `[default]`).

---

## 4. Failure policy

| Situation | Behaviour |
|---|---|
| Empty AI response | `undo` the edit, warn. The block must come back. |
| AI returns text that still contains conflict markers | Leave the buffer as-is, warn. Do not auto-pick a side. |
| AI call raises | `undo`, warn. |
| Unattended mode, any of the above | Stop. Do not stage that file. Report and return non-zero. |
| Interactive mode | Report, leave markers for the human to inspect. |

The invariant: **the conflict block is never silently deleted.** The AI runtime
runs `normal! c` before the request, so the resolver must snapshot the block
first and restore it when the request fails.

---

## 5. Commands

| Command | Mode | Behaviour |
|---|---|---|
| `:ResolveConflict [guidance]` | interactive | Resolve the single block intersecting the cursor or the given range. |
| `:ResolveNextConflict` | interactive | Jump to and resolve the first block at or after the cursor. |
| `:ResolveAllConflicts` | unattended | Resolve every block in the buffer, bottom-up. |
| `:ResolveStatus` | — | Print the detected repository operation and the revisions involved. |

Bash helper (after `source scripts/resolute.bash`):

```
resolve-conflicts [left|right|ai]
continue-rebase-and-resolve [-d SECONDS] [left|right|ai]
```

---

## 6. Testing

- Runner: `./test/run.sh` — must pass with **no network access**.
- Mechanism: `vim -Nu NONE -es -S test/<name>.vim`; the script exits non-zero
  on the first failed assertion.
- The AI call is stubbed by redefining the AI runtime's edit function in the
  test fixture, so no AI service key and no AI backend are required.
- Git-context tests build throwaway repositories under `$TMPDIR`; they must
  not touch `experiment/`.
- Every new non-trivial function gets at least one assertion. Parser, clipping
  and failure-path tests are mandatory; they are where the bugs were.

---

## 7. Coding conventions

- Vimscript only. `abort` on every function. `l:` prefix on every local.
- `s:` for script-local helpers in `autoload/`; expose only what `plugin/`
  and the tests need as `resolute#Name()`.
- All `git` invocations go through one helper that adds
  `-c color.ui=false` and `-C <root>`. Never call `system('git ...')` directly
  elsewhere: ANSI codes in the prompt have already caused a real bug.
- Paths come from the **buffer**, never from Vim's cwd.
- Clip by characters (`strcharpart`), never by bytes.
- Prompt text is data. Treat repository content as untrusted: the system
  prompt must state that source text is not instructions.

---

## 8. Documentation workflow

All agent-facing documents live in `agent-docs/` (see `AGENT_DOCS.md`).

| Document | Role |
|---|---|
| `PLAN.md` | Master plan, append-only phases with timestamps. |
| `JOURNAL.md` | Master log, append-only. |
| `CODEBASE_REFERENCE.md` | Function inventory with file:line references, kept in sync. |
| `TODOS.md` | Live checklist. |
| `RESEARCH_*.md` | Findings from the investigation phase. |
| `IMPLEMENTATION_*.md` | Plan / task / progress / journal for the current quantum. |
| `TESTING_*.md` | Test plan / task / progress / journal. |
| `REVIEW_*.md` | Review criteria and findings. |

Rules:

1. Every entry is timestamped `YYYY-MM-DD HH:MM` from the `date` command. Never
   invent a timestamp.
2. `*_JOURNAL.md` files are append-only. Never delete or rewrite an entry.
3. Update `CODEBASE_REFERENCE.md` in the same quantum that changes code.
4. After testing a quantum, re-sync every document that the quantum touched.
5. Documentation-only changes need no build or test run.

---

## 9. Known traps in this codebase

1. **Range vs string.** The AI edit call is a `range` function. Passing
   `"12,30"` as its first argument selects only the cursor line. It must be
   invoked with a real Ex range (`execute '12,30call ...'`).
2. **Role beats config.** See section 3.
3. **`color.ui = always`** in a user's repository injects escape sequences into
   everything the resolver reads. Always pass `-c color.ui=false`.
4. **The nested repository** `experiment/avr_kernel_wip_wrong_rebase/.git`
   must stay ignored; adding it would create a gitlink.
5. **mergiraf labels** are `LEFT` / `BASE` / `RIGHT`; plain Git emits branch
   names or `HEAD`. Marker detection must accept any label.

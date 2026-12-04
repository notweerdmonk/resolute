# Architecture and design

This document describes the system architecture, component layout, data flow, and
the design decisions behind **resolute**.

## 1. System overview

resolute resolves Git merge / rebase conflicts with an AI editing runtime, while
`mergiraf` remains the structural merge driver. The AI only ever sees conflicts
that survived the structural merge.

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
                                 │  (this project)       │
                                 └───────────┬───────────┘
                                             │
                        ┌────────────────────┴────────────────────┐
                        │                                         │
                 interactive mode                          unattended mode
                 :ResolveConflict                          :ResolveAllConflicts
                 one block at cursor                       every block, bottom-up
                 human reviews                             stop on first failure
```

## 2. Components

| Component | Path | Role |
|---|---|---|
| Full plugin entry | `plugin/resolute.vim` | Load guard, user-configurable defaults, the four `:Resolve*` commands. Loaded automatically by Vim's plugin mechanism. |
| Autoload implementation | `autoload/resolute.vim` | All implementation functions (`resolute#...`). Loaded on first call. |
| Standalone single file | `scripts/resolute.vim` | Self-contained single-file plugin; defines `:ResolveConflict` and its own `s:` helpers. No autoload dependency. |
| Shell helper | `scripts/resolute.bash` | Sourced bash helper: batch driver (`resolve-conflicts`), rebase continuation (`continue-rebase-and-resolve`), marker check (`check-conflicts`), vim launcher (`git-resolve-vim`). |
| Standalone CLI | `scripts/resolute.py` | Headless conflicted-file resolver (single file or batch). |
| Git subcommand | `scripts/git-resolute` | Wrapper that lets `git resolute` delegate to `scripts/resolute.py`. |
| Example vimrc | `scripts/resolute.vimrc` | Ready-made runtime config: sets the AI runtime path, loads the full plugin, selects the backend. |
| Backend shim | `provider/default/ai_backend_shim.py` | Default backend helper: JSON request on stdin, replacement text on stdout. Python stdlib only; `python` or `curl` transport. |
| Vim help | `resolute.txt` | User-facing Vim help. |
| Tests | `test/` | Offline Vim, Python, and bats suites (`test/run.sh`). |

### Module boundaries

The project is organised into four delivery surfaces that share one backend
execution layer:

1. **Vim plugin** — `plugin/` + `autoload/` (interactive + unattended).
2. **Standalone Vim file** — `scripts/resolute.vim` (single-file convenience).
3. **Shell helper** — `scripts/resolute.bash` (batch + rebase continuation).
4. **Headless CLI** — `scripts/resolute.py` + `scripts/git-resolute`.

All four converge on the same backend contract (a JSON request over stdin, a
text response over stdout), implemented by `provider/default/ai_backend_shim.py`
or any user-supplied replacement.

## 3. Data flow (single-block resolution)

```
 1. Detect block      resolute#ParseBlocks(lines)        → block {start,end,has_base}
 2. Gather context    resolute#GitContext / ReadStage /   → operation, revisions,
                      NearbyContext / RelatedSymbols /      stage 1/2/3, guidance,
                      ReadGuidance                          nearby + related symbols
 3. Build prompt      (system instruction + context)      → messages[]
 4. Call backend      resolute#ShimRun(uses_range,        → replacement text
                      config, instruction)                  (or vim_ai#AIEditRun,
                                                            or a custom function)
 5. Splice            before + replacement + after         → buffer updated in place
 6. (batch only)      git add <file>                        → unmerged state cleared
```

The resolver snapshots the block **before** the backend call and restores it
explicitly on any failure, so a failed or empty response never destroys the
conflict block.

## 4. Design decisions

### 4.1 mergiraf stays the merge driver

The AI is never invoked on a conflict mergiraf could have solved structurally.
This keeps the AI surface small and deterministic where possible.

### 4.2 The conflict block is never silently deleted

Failure policy (enforced in every surface):

| Situation | Behaviour |
|---|---|
| Empty AI response | `undo` the edit, warn; the block comes back. |
| Response still contains conflict markers | Leave the buffer as-is, warn; do not auto-pick a side. |
| Backend call raises | `undo`, warn. |
| Unattended/batch, any of the above | Stop; do not stage that file; non-zero exit. |
| Interactive | Report; leave markers for the human. |

### 4.3 Backend abstraction

Every AI edit goes through a backend function selected by
`g:resolute_backend_fn` (default `resolute#ShimRun`). A custom backend is a
`range` function with the signature `(uses_range, config, instruction)` that
edits the buffer in place and throws on failure. Alternatively,
`g:resolute_shim.command` can point at an external executable that speaks the
same JSON-on-stdin / text-on-stdout contract.

### 4.4 Configuration precedence

- **Vim plugin:** AI runtime merges `config_default + config_extension +
  role_config`; the AI role file wins over `g:resolute_config`. Keys the role
  file does not mention are ours to set.
- **Standalone CLI:** built-in defaults < git config `resolute.*` (global then
  local) < `$HOME/.config/.resoluterc` < `<repo>/.resoluterc` < explicit CLI
  flags.
- **Git config keys** use the dash form for multi-word keys (`resolute.api-key`,
  `resolute.max-retries`, `resolute.retry-delay`); internal settings keys stay
  underscore-form.

### 4.5 Dynamic root resolution

No path is hardcoded to the checkout directory. The test runner exports
`RESOLUTE_ROOT`; the shell helper resolves the plugin file via
`RESOLUTE_PLUGIN_FILE` → `RESOLUTE_ROOT` → script dir → cwd → `runtime`; the
example vimrc derives the root from `expand('<sfile>:p:h:h')`. This makes the
whole tree relocatable (verified by running the suite from a renamed copy).

### 4.6 Bounded context

All context injected into the prompt is bounded by character budgets
(`g:resolute_context_radius`, `g:resolute_max_stage_chars`,
`g:resolute_max_guidance_chars`, `g:resolute_max_grep_chars`) and clipped by
characters (`resolute#Clip`, never bytes), so multi-byte content is not split.

## 5. Technology stack

- **Vimscript** — plugin + autoload (Vim 8.2+).
- **Python 3 (stdlib only)** — backend shim and standalone CLI.
- **Bash** — shell helper and git subcommand wrapper.
- **mergiraf** — external structural merge driver.

## 6. Performance and trade-offs

- Retries are split: the shim retries transient backend faults (HTTP 429 / 5xx,
  honouring `Retry-After`); the resolver retries network/timeout faults with
  backoff (`g:resolute_retry_delay`). Client errors (400/401/403/404) stop
  immediately.
- Request timeout defaults to 120 s; `max_tokens` defaults to 16384.
- Batch mode resolves bottom-up so earlier line numbers stay valid as blocks are
  replaced.
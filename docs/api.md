# API reference

This document is the reference for the Vim commands, autoload functions,
settings, backend contract, shell helper, and the standalone CLI.

## 1. Vim commands

Defined in `plugin/resolute.vim` (full plugin) and `scripts/resolute.vim`
(standalone, `:ResolveConflict` only).

| Command | Definition | Behaviour |
|---|---|---|
| `:ResolveConflict [guidance]` | `-range -nargs=*` | Resolve the single conflict block intersecting the cursor or the given range. |
| `:ResolveNextConflict` | `-nargs=0` | Jump to and resolve the first block at or after the cursor. |
| `:ResolveAllConflicts` | `-nargs=0` | Resolve every block in the buffer, bottom-up (unattended batch). |
| `:ResolveStatus` | `-nargs=0` | Print the detected repository operation and revisions. |

Range note: `:ResolveConflict` is a `range` command. A visual selection or an
explicit range (`:12,30ResolveConflict`) selects the block; the command must be
invoked with a real Ex range (the historical "one line instead of the whole
block" defect is guarded by `test/test_command_range.vim`).

## 2. Autoload functions (`autoload/resolute.vim`)

All functions use `abort`. Grouped by concern.

### Utility

| Function | Signature | Returns |
|---|---|---|
| `resolute#Warn` | `(message)` | — (echoes a warning). |
| `resolute#RestoreBuffer` | `(lines)` | — (replaces the buffer). |
| `resolute#Clip` | `(text, max_chars)` | `text` clipped to `max_chars` **characters**. |
| `resolute#HasMarkers` | `(lines)` | `1` if any conflict marker is present, else `0`. |

### Git / repository

| Function | Signature | Returns |
|---|---|---|
| `resolute#Git` | `(root, args)` | `system()` output with `-c color.ui=false -C <root>`. |
| `resolute#RepoRoot` | `()` | Repo root, or `''`. |
| `resolute#RelativePath` | `(root)` | Buffer path relative to `root`, or `''`. |
| `resolute#DetectOperation` | `(root)` | Operation dict (`merge`/`rebase`/…) or `{}`. |
| `resolute#ResolveRev` | `(root, rev)` | Resolved revision. |
| `resolute#RevSubject` | `(root, rev)` | Revision subject. |
| `resolute#GitContext` | `(root, relative_path)` | Operation + current/incoming/base revisions + sections. |
| `resolute#ReadStage` | `(root, relative_path, stage)` | Index stage content (1/2/3). |

### Parsing / context

| Function | Signature | Returns |
|---|---|---|
| `resolute#ParseBlocks` | `(lines)` | `{blocks:[{start,end,has_base}], error}`. |
| `resolute#FindBlock` | `(blocks, first, last)` | Target block intersecting the range. |
| `resolute#FindNextBlock` | `(blocks, first)` | First block at/after `first`. |
| `resolute#ReadGuidance` | `(root, relative_path)` | Project guidance text. |
| `resolute#NearbyContext` | `(lines, block)` | Nearby file context (block omitted). |
| `resolute#RelatedSymbols` | `(root, relative_path, lines, block)` | Related tracked-code search results. |

### Resolution

| Function | Signature | Returns |
|---|---|---|
| `resolute#BuildConfig` | `()` | Resolved AI config (`g:vim_ai_edit` + `g:resolute_config`). |
| `resolute#ResolveSide` | `(lines, block, side)` | Deterministic side content. |
| `resolute#ResolveWithRange` | `(block, user_guidance, ...)` | Resolved replacement (range edit). |
| `resolute#ResolveConflict` | `(first, last, user_guidance, ...)` | Resolve one block. |
| `resolute#ResolveAllConflicts` | `(...)` | Resolve all blocks bottom-up. |
| `resolute#ResolveNextConflict` | `(...)` | Resolve the next block. |

### Backend

| Function | Signature | Returns |
|---|---|---|
| `resolute#ShimSettings` | `()` | `{error, endpoint_url, api_key, model, command, transport, max_retries, retry_delay}`. |
| `resolute#ShimRun` | `(uses_range, config, ...)` `range` | — (edits the buffer in place; throws on failure). |

### Status

| Function | Signature | Returns |
|---|---|---|
| `resolute#Status` | `()` | — (echoes operation + revisions). |

## 3. Settings (`g:resolute_*`)

| Setting | Default | Purpose |
|---|---|---|
| `g:resolute_mode` | `'ai'` | Default resolution mode. |
| `g:resolute_backend_fn` | `'resolute#ShimRun'` | Backend function name. |
| `g:resolute_shim` | `{}` | Shim settings dict (see §4). |
| `g:resolute_config` | `{}` | AI option budget defaults. |
| `g:resolute_unattended` | `0` | Unattended flag. |
| `g:resolute_headless` | `0` | Headless flag. |
| `g:resolute_role` | `''` | AI role name (empty inherits `[default]`). |
| `g:resolute_retry_delay` | `2` | Base retry backoff seconds (doubled on 2nd retry; `0` = no wait). |
| `g:resolute_context_radius` | `24` | Nearby-context radius (lines). |
| `g:resolute_max_stage_chars` | `5000` | Per-stage prompt budget (chars). |
| `g:resolute_max_guidance_chars` | `5000` | Guidance prompt budget (chars). |
| `g:resolute_max_grep_chars` | `3500` | Related-symbol search budget (chars). |

## 4. Backend contract

### `resolute#ShimRun(uses_range, config, instruction)`

- `range` function; `config` carries `options` and `prompt`; `instruction` is
  optional user guidance.
- Builds a JSON request and invokes `g:resolute_shim.command` (default
  `python3 <plugin>/provider/default/ai_backend_shim.py`), forwarding
  `--transport curl` when `transport == 'curl'`.
- Replaces the selected range with the command's stdout; throws on non-zero exit.

### Shim JSON request

```json
{
  "endpoint_url": "https://...",
  "api_key": "...",
  "model": "...",
  "messages": [{"role": "system"|"user", "content": "..."}],
  "options": {"max_tokens": 16384, "request_timeout": 120}
}
```

### Shim CLI

```
python3 provider/default/ai_backend_shim.py [--transport python|curl]
```

Reads the JSON request on stdin, writes replacement text on stdout. Exit 0 on
success; non-zero on failure with stderr shapes:

```
AI backend HTTP <code>: <message>
AI backend network error: <reason>
AI backend request timed out after <seconds> seconds
AI backend request error: endpoint_url, model and messages are required
```

### `g:resolute_shim` keys

| Key | Default | Meaning |
|---|---|---|
| `endpoint_url` | `''` | Backend endpoint (falls back to role file / backend-config global). |
| `model` | `''` | AI setting name. |
| `api_key` | `''` | API key (falls back to `api_key_env` / `token_file_path`). |
| `api_key_env` | `''` | Environment variable holding the key. |
| `token_file_path` | `''` | File containing the key. |
| `command` | `''` | Override command (default: the built-in shim). |
| `transport` | `'python'` | `python` or `curl`. |
| `max_retries` | `2` | Retries for transient faults. |
| `retry_delay` | `2` | Base backoff seconds. |

## 5. Shell helper (`scripts/resolute.bash`)

Source the file, then call:

| Function | Signature | Behaviour |
|---|---|---|
| `resolve-conflicts` | `[left\|right\|base\|upstream\|ai]` | Batch-resolve all conflicted files. |
| `continue-rebase-and-resolve` | `[-d SECONDS] [left\|right\|base\|upstream\|ai]` | Continue a rebase, resolving conflicts as they appear. |
| `check-conflicts` | `<file...>` / `-a` | Marker check (rc 0 clean, 1 markers, 255 usage). |
| `git-resolve-vim` | `[-d\|--debug] [mode] <file...>` | Launch headless Vim per file; rejects unknown dash-options (rc 2). |

## 6. Standalone CLI (`scripts/resolute.py` / `git resolute`)

```
resolute [files...] [-g GUIDANCE] [--mode MODE] [--backend CMD] [--endpoint URL]
         [--api-key KEY] [--model MODEL] [--transport python|curl]
         [--max-retries N] [--retry-delay SECONDS] [--config FILE]
```

With no file argument, resolves every conflicted file reported by
`git diff --name-only --diff-filter=U`.

### Exit codes

| Code | Meaning |
|---|---|
| `0` | Resolved, or nothing to do. |
| `1` | Resolution failed. |
| `2` | Usage error. |

### Configuration keys

`[resolute]` section of `.resoluterc`, or git config `resolute.*`:

| Key | Default |
|---|---|
| `mode` | `ai` |
| `backend` | built-in shim |
| `endpoint` | empty → AI runtime config |
| `api_key` | empty → AI runtime config |
| `model` | empty → AI runtime config |
| `transport` | `python` |
| `max_retries` | `2` |
| `retry_delay` | `2.0` |
| `guidance` | empty |

Git config multi-word keys use the dash form (`resolute.api-key`,
`resolute.max-retries`, `resolute.retry-delay`).
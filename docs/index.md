---
layout: default
title: Home
---

# resolute

AI-assisted Git merge / rebase conflict resolution. resolute is **not just a Vim
plugin** — it is a small tool with four delivery surfaces that all share one
backend execution layer:

- a **Vim plugin** (`plugin/resolute.vim` + `autoload/resolute.vim`),
- a **standalone single-file Vim script** (`scripts/resolute.vim`),
- a **bash shell helper** (`scripts/resolute.bash`),
- a **standalone Python 3 command** (`scripts/resolute.py`, exposed as
  `git resolute` via `scripts/git-resolute`),

backed by a **default backend shim** (`provider/default/ai_backend_shim.py`).

`mergiraf` remains the merge driver. resolute only sees conflicts that `mergiraf`
could not resolve structurally.

```
                       git merge / git rebase
                                 │
                                 ▼
                       ┌───────────────────┐
                       │ mergiraf (driver) │  structural merge
                       └─────────┬─────────┘
                                 │
                     ┌───────────┴───────────┐
                     │                       │
                clean merge            conflict left
                     │                       │
                     ▼                       ▼
            git add / continue        ┌─────────────┐
                                      │  resolute   │
                                      └──────┬──────┘
                                             │
         ┌───────────────────────┬───────────┴───────────┐
         │                       │                       │
     Vim plugin           standalone file           shell helper
  :ResolveConflict     scripts/resolute.vim     scripts/resolute.bash
  :ResolveAllConflicts
         │                       │                       │
         │                       └───────────┬───────────┘
         ▼                                   │
  ┌────────────┐                       standalone CLI
  │   vim-ai   │                  resolute / git resolute
  │ (any other │                   (scripts/resolute.py)
  │  LLM agent │                             │
  │  for Vim)  │                             ▼
  └────────────┘          ┌─────────────────────────────────────┐
                          │           backend shim              │
                          │ provider/default/ai_backend_shim.py │
                          │  (JSON on stdin → text on stdout)   │
                          └─────────────────────────────────────┘
```

## Delivery surfaces

| Surface | Entry point | Requires |
|---|---|---|
| Vim plugin (recommended) | `plugin/resolute.vim` + `autoload/resolute.vim` | Vim 8.2+ |
| Standalone Vim file | `scripts/resolute.vim` | Vim 8.2+ |
| Shell helper | `scripts/resolute.bash` | bash |
| Standalone CLI | `scripts/resolute.py` (`git resolute`) | Python 3 |
| Backend shim (default) | `provider/default/ai_backend_shim.py` | Python 3 or `curl` |

All surfaces resolve conflicts through the same backend contract: a JSON request
over stdin, replacement text over stdout.

## Requirements

- **Vim plugin / standalone Vim file:** Vim 8.2+ (with `+python3` if you use the
  built-in shim transport `python`).
- **Standalone CLI:** Python 3.
- **Shell helper:** bash.
- **Backend shim:** Python 3 (default `python` transport) or the `curl` executable
  (`curl` transport).
- An AI service key (via its config file, an environment variable, or a token
  file).
- [`mergiraf`](https://github.com/mermadi/mergiraf) installed and configured as
  the merge driver for the languages you resolve.

## Installation

### Full plugin (recommended)

With any Vim package manager:

```vim
" vim-plug
Plug 'weerdmonk/resolute-vim'

" Vundle
Plugin 'weerdmonk/resolute-vim'

" packer.nvim
use 'weerdmonk/resolute-vim'

" lazy.nvim
{ 'weerdmonk/resolute-vim' }

" dein.vim
call dein#add('weerdmonk/resolute-vim')

" vim-packager
call packager#add('weerdmonk/resolute-vim', { 'type': 'opt' })
```

With the classic runtime-path command:

```vim
set runtimepath^=/home/weerdmonk/Projects/resolute-vim
```

As a native package (Vim 8+):

```bash
git clone https://github.com/weerdmonk/resolute-vim.git \
    ~/.vim/pack/resolute/start/resolute-vim
```

or load it on demand with `:packadd resolute-vim`.

With Pathogen / a manual bundle:

```bash
git clone https://github.com/weerdmonk/resolute-vim.git \
    ~/.vim/bundle/resolute-vim
```

The plugin entry point is `plugin/resolute.vim`; implementation lives in
`autoload/resolute.vim`.

### Standalone single-file plugin

`scripts/resolute.vim` is a single, self-contained Vim script that defines the
same `:ResolveConflict` command without requiring `autoload/resolute.vim`.
Load it from a vimrc with a path derived from the vimrc's own location (so it
does not depend on the working directory):

```vim
let s:root = expand('<sfile>:p:h')
execute 'source ' . fnameescape(s:root . '/scripts/resolute.vim')
```

A minimal standalone vimrc that also puts the AI editing runtime on the
runtime path:

```vim
set runtimepath^=/path/to/vim-ai
set runtimepath^=/path/to/vim-ai-provider-<backend>
let s:root = expand('<sfile>:p:h')
execute 'source ' . fnameescape(s:root . '/scripts/resolute.vim')
```

The repository also ships a ready-made example, `scripts/resolute.vimrc`, that
sets the runtime path for the AI editing runtime, loads the full plugin, and
selects the backend. Review its paths before use; the external AI runtime paths
are user-specific.

> **Note:** the standalone file only provides `:ResolveConflict`. For the full
> command set (`:ResolveNextConflict`, `:ResolveAllConflicts`, `:ResolveStatus`)
> load the full plugin instead.

### Standalone CLI (`resolute` / `git resolute`)

The CLI is a Python 3 script with no install step:

```bash
python3 scripts/resolute.py <file>
```

To expose it as the git subcommand `git resolute`, put the `scripts/` directory on
your `PATH` (or symlink `scripts/git-resolute` into a directory on your `PATH`):

```bash
export PATH="/home/<you>/Projects/resolute-vim/scripts:$PATH"
git resolute <file>
```

### Shell helper

Source the helper, then call its functions:

```bash
source scripts/resolute.bash
resolve-conflicts [left|right|base|upstream|ai]
continue-rebase-and-resolve [-d SECONDS] [left|right|base|upstream|ai]
```

### Runcommand / vimrc files

A vimrc that loads the full plugin from a checkout, for example `~/.vimrc` or
`~/.config/nvim/init.vim`:

```vim
set runtimepath^=/home/weerdmonk/Projects/resolute-vim
```

Then confirm the plugin loaded:

```vim
:ResolveStatus
```

### Migration from the old names

The public names were renamed in one clean break. There is **no compatibility
shim**, so the old command, function, and setting names no longer work.

The rename is mechanical:

- Each command is the new name with the leading `AI` removed; for example, the old
  single-block command was `:AI` followed by `ResolveConflict`.
- The autoload module was renamed to `resolute`, so the function namespace is
  now `resolute#...` instead of the former snake_case module stem.
- Settings use the `g:resolute_` prefix; the old prefix was `g:ai_` on the
  former module stem.

| Element | Old | New |
|---|---|---|
| Single-block command | `:AI` + `ResolveConflict` | `:ResolveConflict` |
| Next-block command | `:AI` + `ResolveNextConflict` | `:ResolveNextConflict` |
| Batch command | `:AI` + `ResolveAllConflicts` | `:ResolveAllConflicts` |
| Status command | `:AI` + `ResolveStatus` | `:ResolveStatus` |
| Autoload namespace | former snake_case module stem | `resolute#...` |
| Autoload file | former snake_case module stem | `autoload/resolute.vim` |
| Settings prefix | `g:ai_` + former stem | `g:resolute_*` |

The warning/status message prefix is now `[ResolveConflict]`.

## Configuration

AI runtime settings live in the AI role file. The resolver sets its own budget
defaults via `g:resolute_config` and overrides them from the user's
vimrc.

```vim
let g:resolute_config = {
      \ 'options': {
      \   'max_tokens': 16384,
      \   'request_timeout': 120,
      \ },
      \ }
```

> **Important:** the AI runtime merges configuration as
> `config_default + config_extension + role_config`, so the AI role file wins over
> both the resolver defaults and `g:resolute_config`. Runtime
> changes must be made in the AI role file.

### Resolver settings

| Setting | Default | Purpose |
|---|---|---|
| `g:resolute_mode` | `'ai'` | Default resolution mode (`ai`/`left`/`right`/`base`/`upstream`). |
| `g:resolute_backend_fn` | `'resolute#ShimRun'` | Backend function name. |
| `g:resolute_shim` | `{}` | Shim settings dict (endpoint, model, key, transport, retries). |
| `g:resolute_config` | `{}` | AI option budget defaults (`options.max_tokens`, `request_timeout`, …). |
| `g:resolute_unattended` | `0` | Unattended flag. |
| `g:resolute_headless` | `0` | Headless flag. |
| `g:resolute_role` | `''` | AI role name (empty inherits `[default]`). |
| `g:resolute_retry_delay` | `2` | Base retry backoff in seconds (doubled on the second retry; `0` = no wait). |
| `g:resolute_context_radius` | `24` | Nearby-context radius in lines. |
| `g:resolute_max_stage_chars` | `5000` | Per-stage prompt budget (characters). |
| `g:resolute_max_guidance_chars` | `5000` | Guidance prompt budget (characters). |
| `g:resolute_max_grep_chars` | `3500` | Related-symbol search budget (characters). |

### Retry backoff

Retry ownership is split between the backend and the resolver:

- The backend retries transient backend faults on its own: rate limiting
  (`HTTP 429`) and server faults (`HTTP 5xx`), honouring the `Retry-After` header.
  Each retry is logged to stderr by the backend:
  `AI backend retrying after <delay>s: <error>`.
- When a past `Retry-After` value is received, the backend falls back to
  exponential backoff instead of retrying immediately.
- The resolver retries network and timeout faults, up to three attempts, with
  backoff (`g:resolute_retry_delay`; doubled on the second retry;
  0 = no wait).
- Client errors (`400`, `401`, `403`, `404`) stop immediately, because retrying
  them cannot succeed.

```vim
" Seconds to wait before a retry; doubled on the second retry. 0 = no wait.
let g:resolute_retry_delay = 2
```

### Boolean flags

`enabled` and `exclude` in the AI option map accept a real Boolean or a string
form (`1`/`true`/`yes` and `0`/`false`/`no`, case-insensitive). Any other value
is passed to the AI backend unchanged so the mistake surfaces as an error
instead of silently disabling the feature.

### Built-in backend shim

The default backend function is the built-in shim `resolute#ShimRun`,
set via `g:resolute_backend_fn` (default value
`'resolute#ShimRun'`). It runs `provider/default/ai_backend_shim.py`, which reads
the AI role file and the backend-config global for the endpoint, the response and
the token.

The transport is resolved from `g:resolute_shim` via the `transport`
key (default `'python'`) and forwarded to the helper as `--transport curl`; the
accepted values are `python` (the default, needs the `python3` support in your
Vim) and `curl` (`--transport curl`, needs the `curl` executable).

The shim helper path is anchored to the plugin installation root via the
script-local variable `s:PLUGIN_ROOT`, so
`provider/default/ai_backend_shim.py` is resolved absolutely and no longer
depends on the working directory of the conflicted buffer.

Settings can be provided through the `g:resolute_shim` dict; empty
values fall back to the AI role file / backend-config global / token file:

```vim
let g:resolute_shim = {
      \ 'endpoint_url': '',
      \ 'model': '',
      \ 'api_key': '',
      \ 'token_file_path': '',
      \ 'api_key_env': '',
      \ 'command': '',
      \ 'transport': '',
      \ }
```

The shim retries transient backend faults (`HTTP 429` / `HTTP 5xx`) itself, up
to `max_retries` (default 2), honouring the `Retry-After` header with
`retry_delay` (default 2) as the base backoff; the resolver does not retry
those faults itself.

Requirements: `python3` support in Vim or the `curl` executable installed.

Offline tests: the shim unit tests live in `test/py/test_shim.py` and run via
`./test/run.sh`.

### Backend function call

The resolver performs every AI edit through a backend function and, by default,
calls the built-in shim `resolute#ShimRun`.

To use your own function or another shim, set `g:resolute_backend_fn`
to a user-provided function name (the default is `resolute#ShimRun`):

```vim
let g:resolute_backend_fn = 'vim_ai#AIEditRun'
```

The resolver builds a real Ex range for the conflict block and invokes the
configured function with the uses_range flag, the resolved configuration and the
instruction; a custom function or shim must honour the same contract.

### vim-ai backend

To keep using the AI editing runtime's own edit function, point
`g:resolute_backend_fn` at it:

```vim
let g:resolute_backend_fn = 'vim_ai#AIEditRun'
```

This requires the vim-ai plugin on the runtime path and a configured AI role
file (`g:vim_ai_roles_config_file`). The role file wins over
`g:resolute_config` for AI options, because the AI runtime merges configuration
as `config_default + config_extension + role_config`.

### Custom backend

You can provide your own backend in two ways.

**1. A Vim function.** Set `g:resolute_backend_fn` to a user function name:

```vim
let g:resolute_backend_fn = 'MyBackend#Edit'
```

The function must honour the same contract as `resolute#ShimRun`:

- it is a `range` function;
- it is called as `MyBackend#Edit(uses_range, config, instruction)`;
- `config` is the resolved AI configuration (including `options` and
  `prompt`); `instruction` is the optional user guidance;
- it edits the current buffer in place (replacing the selected range) and
  returns;
- on failure it throws; the resolver restores the conflict block.

**2. An external shim executable.** Point `g:resolute_shim.command` at your own
command that speaks the same JSON-on-stdin / text-on-stdout contract described
under "Built-in backend shim":

```vim
let g:resolute_shim = {
      \ 'command': 'python3 /path/to/my_backend.py',
      \ 'transport': 'python',
      \ }
```

The resolver forwards the request as JSON on stdin and replaces the range with
the command's stdout. A non-zero exit status is treated as a backend error.

### Resolve modes

The resolver decides how a conflict block gets resolved. It picks one of:

- **AI** (default): the LLM resolves the block through the AI backend — by default
  the built-in shim `resolute#ShimRun`, overridable via
  `g:resolute_backend_fn`.
- **Deterministic side**: pick the resolved content directly from one side of the
  conflict, without calling the AI backend.

Set the global default via `g:resolute_mode` (default `'ai'`):

```vim
let g:resolute_mode = 'ai'
```

- `'ai'` — LLM resolution (default).
- `'left'` / `'right'` / `'base'` / `'upstream'` — deterministic side selection
  without the AI backend. `'left'` selects the current side before the conflict
  separator; `'right'` (alias of `'upstream'`) selects the incoming side after the
  separator; `'base'` selects the ancestor side.

The programmatic API accepts an optional mode argument that overrides the global
setting:

```vim
call resolute#ResolveConflict(1, 5, '', 'left')
call resolute#ResolveAllConflicts('right')
call resolute#ResolveNextConflict('base')
```

The `:Resolve*` commands take no mode argument; use the global setting or the
programmatic API to pick a mode.

Notes:

- The default stays LLM resolution.
- Side modes skip the AI backend and select the resolved content deterministically.
- Unknown modes fail with a warning.

### Reasoning options

The AI backend accepts only one of `reasoning.effort` and `reasoning.max_tokens`
in the same request; sending both is rejected with an HTTP 400. The resolver
therefore keeps `max_tokens` and drops the redundant `effort`, with
`max_tokens` taking precedence over `effort`.

## Usage

### Vim commands

Interactive (single block at cursor):

```vim
:ResolveConflict
:12,30ResolveConflict   " block intersecting lines 12-30
:ResolveNextConflict     " first block at or after the cursor
```

Unattended (all blocks in the current buffer, bottom-up):

```vim
:ResolveAllConflicts
```

Status:

```vim
:ResolveStatus
```

### Standalone CLI

Resolve a single conflicted file (absolute or repository-relative path):

```bash
resolute src/lib/conflict.c
git resolute src/lib/conflict.c
```

Resolve every conflicted file in the current repository (batch):

```bash
resolute
```

Flags:

```bash
resolute <file> -g <guidance> --mode <mode> --backend <command> \
        --endpoint <url> --api-key <key> --model <model> \
        --transport <python|curl> --max-retries <n> --retry-delay <seconds> \
        --config <file>
```

`resolute` resolves its settings through a single chain; explicit CLI flags
override the resolved value:

1. built-in defaults;
2. git configuration scopes: `resolute.*` (global, then local);
3. user file: `$HOME/.config/.resoluterc`;
4. project file: `<repo>/.resoluterc`;
5. explicit CLI flags.

Multi-word settings keys use the dash form in the git configuration scopes. For
example, set the key with a dash:

```bash
git config --global resolute.api-key <your-key>
git config --local resolute.max-retries 2
git config --local resolute.retry-delay 2
```

Single-word keys, such as `resolute.endpoint`, are used as written.

A project file uses the `[resolute]` section, for example:

```ini
[resolute]
mode = ai
```

Exit codes and failure policy:

- Exit `0` — resolved, or nothing to do (no conflicted file found).
- Exit `1` — resolution failed (backend error, empty response, response still
  carrying conflict markers, no conflict block, or not inside a git repository).
- Exit `2` — usage error.

The failure policy matches the plugin: the conflict block is never silently
deleted. An empty backend response or a response that still carries conflict
markers leaves the file untouched and the run exits non-zero.

### Shell helper

After sourcing `scripts/resolute.bash`:

```bash
resolve-conflicts [left|right|base|upstream|ai]      # batch helper
continue-rebase-and-resolve [-d SECONDS] [left|right|base|upstream|ai]
```

## Behaviour

- **Interactive**: resolves the block intersecting the cursor/range, asks the
  AI to replace it, then the human reviews the buffer before writing/staging.
- **Unattended**: resolves every block bottom-up; stops and reports on the first
  failure; never stages a file that still contains conflict markers.
- **Full-block delivery**: every resolution asks the AI for the complete
  conflict block (from the `<<<<<<<` marker through the `>>>>>>>` marker),
  regardless of invocation style (cursor-on-marker, explicit range, batch).
- **Empty AI response**: the edit is undone and a warning is emitted.
- **AI output containing markers**: the block is restored and a warning is
  emitted (interactive) or the run stops (unattended).
- **AI error**: network and timeout faults are retried by the resolver with
  backoff (up to 3 attempts); transient backend faults (`HTTP 429` / `HTTP 5xx`)
  are retried by the backend shim, which honours `Retry-After`; other errors
  restore the block and abort.
- **Failure safety**: the conflict block is snapshotted before the AI call and
  restored explicitly on failure, so a failed or empty response never destroys the
  conflict block.
- **Repository context**: the prompt includes the operation, both revisions with
  subjects/bodies, base revision, and bounded per-file history.

## Testing

```bash
./test/run.sh
```

The suite runs plain `vim -Nu NONE -es` scripts, Python unit tests, and a bats
suite; it stubs the AI edit call, so no network access is required. GitHub
Actions runs it on every push and pull request (`.github/workflows/test.yml`),
alongside `shellcheck`, `vint` (Vimscript), a headless Vim smoke check, and
`py_compile` (`.github/workflows/lint.yml`).

## Documentation

| Document | Contents |
|---|---|
| [guide.md](guide.md) | User guide: install, quick start, modes, backend config, CLI, troubleshooting. |
| [api.md](api.md) | API reference: commands, autoload functions, settings, backend contract, CLI flags. |
| [architecture.md](architecture.md) | Architecture and design decisions. |
| [tests.md](tests.md) | Testing methodology and coverage. |
| [review.md](review.md) | Source code review methodology. |
| [resolute.txt](resolute.txt) | Vim help (`:help resolute.txt`). |
| [RESOLUTE.md](RESOLUTE.md) | Standalone `resolute` / `git resolute` reference. |

## Help

Vim help text ships in [`resolute.txt`](resolute.txt) in Vim help format (with
modeline `vim:tw=78:ts=8:noet:ft=help:norl:`).

Generate the tag file and read the help:

```bash
vim -Nu NONE -es -c 'helptags /path/to/resolute-vim/doc' -c 'qa!'
:help resolute.txt
```

## AI

- The effective AI response settings are pinned in the AI role file; the
  resolver budget lives in `g:resolute_config`.
- Defaults are kept for now.
- An alternative AI configuration may be validated (content-returning runs
  after the retry fixes).

## License

Released under the MIT License. See the repository `LICENSE` file for the full
text.

Source files carry the MIT license header (MIT License, Copyright (c) 2026
notweerdmonk).

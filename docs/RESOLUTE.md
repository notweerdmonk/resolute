# RESOLUTE — User-facing reference: standalone resolute command and `git resolute`

## Overview

**resolute** is the standalone conflict-resolution command of this repository.

It is the third delivery surface of the project, alongside:

1. the Vim plugin (`:ResolveConflict`, `:ResolveAllConflicts`),
2. the bash shell helper (`scripts/resolute.bash`),
3. the standalone command (`resolute` / `git resolute`).

`resolute` resolves conflicted files through the same backend execution layer
used by the Vim plugin. For each target file it:

- detects the conflict block (markers `<<<<<<<`, `=======`, `>>>>>>>`; diff3
  aware),
- sends the block plus repository context to the backend through the built-in
  backend helper (JSON request over stdin, with retries and a request timeout),
- on success writes the resolved content back into the file and stages it with
  `git add`.

### Flow

```
        git merge / git rebase
                 │
                 ▼
      mergiraf (driver) ── clean ──► git add / continue
                 │
          conflict left
                 │
                 ▼
   resolute (Vim plugin)
                 │
                 ├── interactive: :ResolveConflict
                 └── unattended: :ResolveAllConflicts
                 │
                 ▼
        resolute / git resolute (standalone)
                 │
                 ▼
   backend helper (JSON on stdin) ──► resolved content ──► git add
```

## Vim plugin forms (standalone vs full)

The Vim side of resolute ships in two loadable forms; both expose the same
`:ResolveConflict` command.

| Form | Files | Commands |
|---|---|---|
| Full plugin (recommended) | `plugin/resolute.vim` + `autoload/resolute.vim` | `:ResolveConflict`, `:ResolveNextConflict`, `:ResolveAllConflicts`, `:ResolveStatus` |
| Standalone single file | `scripts/resolute.vim` | `:ResolveConflict` only |

Load the full plugin with any package manager (`Plug`, `Plugin`, `use`,
`packer`, `lazy`, `dein`, `packager`), with `set runtimepath^=<repo>`, as a
native package (`~/.vim/pack/.../start/`), or via Pathogen.

Load the standalone file from a vimrc with a path derived from the vimrc's own
location:

```vim
let s:root = expand('<sfile>:p:h')
execute 'source ' . fnameescape(s:root . '/scripts/resolute.vim')
```

See [`resolute.txt`](resolute.txt) (`:help resolute.txt`) and the [home page](index.md) for the full
installation, package-manager, and runcommand-file instructions.

## Installation and enablement — the `git resolute` subcommand

The standalone surface is two files:

| File | Role |
|---|---|
| `scripts/resolute.py` | Standalone CLI implementation. |
| `scripts/git-resolute` | Git subcommand wrapper (`exec python3 "$SCRIPT_DIR/resolute.py" "$@"`). |

The mapping is mechanical: the git subcommand `git resolute <file>` resolves to
the `git-resolute` executable, which delegates to `scripts/resolute.py`.

To enable the subcommand, put the `scripts/` directory on your `PATH` (or symlink
`scripts/git-resolute` into a directory on your `PATH`):

```bash
export PATH="/home/<you>/Projects/resolute-vim/scripts:$PATH"
git resolute src/lib/conflict.c
```

Note: without the `scripts/` directory on the `PATH`, use the standalone form
`python3 scripts/resolute.py <file>` (or a `resolute` symlink to
`scripts/resolute.py`).

## Usage

### Resolve a single conflicted file

```bash
resolute <file>
git resolute <file>
```

`<file>` may be absolute or repository-relative.

### Batch mode

```bash
resolute
```

With no file argument, `resolute` resolves every conflicted file reported by
`git diff --name-only --diff-filter=U` in the current repository.

### Flags

```bash
resolute <file> -g <guidance> --mode <mode> --backend <command> \
        --endpoint <url> --api-key <key> --transport <transport> \
        --max-retries <n> --retry-delay <seconds> --config <file>
```

| Flag | Meaning |
|---|---|
| `-g`, `--guidance` | Optional one-line guidance appended to the backend instruction. |
| `--mode` | `ai` (default), `left`, `right`, `base`, `upstream`. |
| `--backend` | Backend command override. |
| `--endpoint` | Backend endpoint override. |
| `--api-key` | Backend key override. |
| `--transport` | Backend transport: `python` (default) or `curl`. |
| `--max-retries` | Backend retry count override. |
| `--retry-delay` | Backend retry backoff override (seconds). |
| `--config` | Resolute config file override. |

## Configuration

### Resolution order

`resolute` resolves its settings through a single chain; explicit CLI flags
override the resolved value.

```
               built-in defaults
                        │
                        ▼
        resolute.*                git config
        (global < local)         scopes
                        │
                        ▼
        $HOME/.config/.resoluterc  user file
                        │
                        ▼
        <repo>/.resoluterc        project file
                        │
                        ▼
                explicit CLI flags
                        │  (override everything)
                        ▼
```

### Configuration keys

| Key | Purpose | Default |
|---|---|---|
| `mode` | Resolution mode. | `ai` |
| `backend` | Backend command. | built-in helper: `python3 <plugin>/provider/default/ai_backend_shim.py` |
| `endpoint` | Backend endpoint. | empty → resolved from the AI runtime configuration |
| `api_key` | Backend key. | empty → resolved from the AI runtime configuration |
| `transport` | Backend transport. | `python` |
| `max_retries` | Backend retries. | `2` |
| `retry_delay` | Backend retry backoff (seconds). | `2.0` |
| `guidance` | Extra one-line guidance. | empty |

Notes:

- The `[resolute]` section of a config file holds these keys as `key = value`
  lines; comment lines starting with `#` or `;` are allowed.
- The AI runtime half (endpoint, key, and the AI setting name) is resolved
  through the AI runtime configuration (`g:vim_ai_roles_config_file`).
- Git configuration keys use the dash form for multi-word keys, so the git key
  for the backend key setting is `resolute.api-key`, for the retry count is
  `resolute.max-retries` and for the retry backoff is `resolute.retry-delay`.
  Single-word git keys, such as `resolute.endpoint`, are used as written.

### Configuration files

- User file: `$HOME/.config/.resoluterc`.
- Project file: `<repo>/.resoluterc`.
- Git configuration scopes: `resolute.*` in the global scope
  (`git config --global resolute.<key> <value>`) and the local scope
  (`git config --local resolute.<key> <value>`). The local scope wins over the
  global one. Multi-word keys use the dash form, for example `resolute.api-key`,
  `resolute.max-retries` and `resolute.retry-delay`; single-word keys, such as
  `resolute.endpoint`, are used as written.

For example:

```bash
git config --global resolute.api-key <your-key>
git config --local resolute.max-retries 2
git config --local resolute.retry-delay 2
```

## Modes

| Mode | Behaviour |
|---|---|
| `ai` | LLM resolution through the backend (default). |
| `left` | Deterministic: current side before the separator. |
| `right` | Deterministic: incoming side after the separator; alias of `upstream`. |
| `base` | Deterministic: ancestor side. |
| `upstream` | Alias of `right`. |

## Backend behaviour

### Default backend shim

The default backend is the built-in helper `resolute#ShimRun`, backed by
`provider/default/ai_backend_shim.py`. It reads a JSON request on stdin and
writes the replacement text on stdout:

```json
{
  "endpoint_url": "https://...",
  "api_key": "...",
  "model": "...",
  "messages": [{"role": "system"|"user", "content": "..."}],
  "options": {"max_tokens": 16384, "request_timeout": 120}
}
```

- Exit status: 0 on success, non-zero on failure.
- Error shapes (stderr): `AI backend HTTP <code>: <message>`,
  `AI backend network error: <reason>`,
  `AI backend request timed out after <seconds> seconds`.
- Retries: `max_retries` (default `2`), base backoff `retry_delay` (default
  `2.0` seconds, doubled on the second retry); transient faults (HTTP 429 /
  HTTP 5xx) are retried, honouring `Retry-After`; client errors (HTTP 400,
  401, 403, 404) are not.
- Timeout: request timeout (default `120` seconds).
- Transport: `python` (default) or `curl`.

### vim-ai backend

Point `g:resolute_backend_fn` at the AI editing runtime's own edit function:

```vim
let g:resolute_backend_fn = 'vim_ai#AIEditRun'
```

This requires the vim-ai plugin on the runtime path and a configured AI role
file (`g:vim_ai_roles_config_file`). The role file wins over
`g:resolute_config` for AI options.

### Custom backend

- **Vim function:** set `g:resolute_backend_fn` to a user function name. It must
  be a `range` function called as `Name(uses_range, config, instruction)`, edit
  the buffer in place, and throw on failure (the resolver restores the block).
- **External shim:** set `g:resolute_shim.command` to a command that speaks the
  same JSON-on-stdin / text-on-stdout contract; a non-zero exit status is a
  backend error.

### Standalone command backend

- Default backend: the built-in helper, invoked with a JSON request over stdin.
- Retries: `max_retries` (default `2`), base backoff `retry_delay` (default `2.0`
  seconds, doubled on the second retry).
- Timeout: request timeout (default `120` seconds).
- Transport: `python` (default) or `curl`.

## Failure policy

- The conflict block is never silently deleted.
- Empty backend response → no write, no stage.
- Response still carrying conflict markers → no write, no stage.
- Backend error → no write, no stage.
- Not inside a git repository, or no conflict block found → failure.

## Exit codes

| Code | Meaning |
|---|---|
| `0` | Resolved, or nothing to do (no conflicted file found). |
| `1` | Resolution failed. |
| `2` | Usage error. |

## Examples

```bash
# Resolve one conflicted file through the backend.
git resolute src/app/conflict.c

# Resolve one conflicted file with deterministic side selection.
git resolute src/app/conflict.c --mode left

# Resolve every conflicted file in the repository (batch).
resolute

# Resolve one file with extra user guidance.
resolute src/app/conflict.c -g "keep the public API contract"
```

## See also

- [Home](index.md) — user-facing overview and usage.
- `scripts/resolute.py` — standalone CLI implementation.
- `scripts/git-resolute` — git subcommand wrapper.

## License

The project is released under the MIT License (see the repository `LICENSE` file
for the full text). Source files carry the MIT license header with the copyright
notice.

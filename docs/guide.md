# User guide

A practical guide to installing, configuring, and using resolute. For the full
command/function reference see [`api.md`](api.md); for the Vim help see
[`resolute.txt`](resolute.txt) (`:help resolute.txt`).

## 1. Requirements

- Vim 8.2+ with `+python3` support (or the `curl` executable).
- An AI editing runtime on the runtime path (the built-in shim needs only
  Python; the vim-ai backend needs the vim-ai plugin).
- An AI service key (role file, environment variable, or token file).
- `mergiraf` configured as the merge driver for your languages.

## 2. Installation

resolute loads either as the **full plugin** (recommended) or the **standalone
single-file plugin**.

### 2.1 Full plugin

With a package manager:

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
set runtimepath^=/path/to/resolute-vim
```

As a native package:

```bash
git clone https://github.com/weerdmonk/resolute-vim.git \
    ~/.vim/pack/resolute/start/resolute-vim
```

or load on demand with `:packadd resolute-vim`.

With Pathogen / a manual bundle:

```bash
git clone https://github.com/weerdmonk/resolute-vim.git \
    ~/.vim/bundle/resolute-vim
```

### 2.2 Standalone single-file plugin

`scripts/resolute.vim` defines `:ResolveConflict` without needing
`autoload/resolute.vim`. Load it from a vimrc with a path derived from the
vimrc's own location:

```vim
let s:root = expand('<sfile>:p:h')
execute 'source ' . fnameescape(s:root . '/scripts/resolute.vim')
```

A minimal standalone vimrc that also puts the AI runtime on the path:

```vim
set runtimepath^=/path/to/vim-ai
set runtimepath^=/path/to/vim-ai-provider-<backend>
let s:root = expand('<sfile>:p:h')
execute 'source ' . fnameescape(s:root . '/scripts/resolute.vim')
```

The repository ships a ready-made example, `scripts/resolute.vimrc`, that sets
the AI runtime path, loads the full plugin, and selects the backend. Review its
paths before use.

> **Note:** the standalone file only provides `:ResolveConflict`. For the full
> command set load the full plugin.

### 2.3 Runcommand / vimrc files

`~/.vimrc` or `~/.config/nvim/init.vim`:

```vim
set runtimepath^=/path/to/resolute-vim
```

Confirm the plugin loaded:

```vim
:ResolveStatus
```

## 3. Quick start

1. Start a merge/rebase that leaves a conflict (mergiraf runs first).
2. Open the conflicted file.
3. Put the cursor on the conflict block and run `:ResolveConflict` (or select a
   range and run `:'<,'>ResolveConflict`).
4. Review the edited block; `:undo` reverts.
5. `:ResolveAllConflicts` resolves every block bottom-up (unattended).
6. `:ResolveStatus` prints the operation and revisions.

## 4. Resolve modes

| Mode | Behaviour |
|---|---|
| `ai` | LLM resolution through the backend (default). |
| `left` | Deterministic: current side before the separator. |
| `right` | Deterministic: incoming side after the separator (alias `upstream`). |
| `base` | Deterministic: ancestor side. |
| `upstream` | Alias of `right`. |

Set the default with `g:resolute_mode`; the `:Resolve*` commands take no mode
argument (use the global or the programmatic API).

## 5. Backend configuration

### 5.1 Default shim (no extra setup)

The default backend is `resolute#ShimRun`, backed by
`provider/default/ai_backend_shim.py`. It reads the AI role file and the
backend-config global for the endpoint, model, and token. Override settings via
`g:resolute_shim`:

```vim
let g:resolute_shim = {
      \ 'endpoint_url': 'https://...',
      \ 'model': '...',
      \ 'api_key': '...',
      \ 'transport': 'python',   " or 'curl'
      \ 'max_retries': 2,
      \ 'retry_delay': 2,
      \ }
```

Empty values fall back to the AI role file / backend-config global / token file.

### 5.2 vim-ai backend

```vim
let g:resolute_backend_fn = 'vim_ai#AIEditRun'
```

Requires the vim-ai plugin on the runtime path and a configured AI role file
(`g:vim_ai_roles_config_file`). The role file wins over `g:resolute_config`.

### 5.3 Custom backend

**Vim function** — a `range` function `(uses_range, config, instruction)` that
edits the buffer in place and throws on failure:

```vim
let g:resolute_backend_fn = 'MyBackend#Edit'
```

**External shim** — a command speaking the JSON-on-stdin / text-on-stdout
contract:

```vim
let g:resolute_shim = { 'command': 'python3 /path/to/my_backend.py' }
```

## 6. Configuration files (standalone CLI)

`resolute` / `git resolute` resolves settings through one chain (CLI flags win):

1. built-in defaults
2. git config `resolute.*` (global, then local)
3. `$HOME/.config/.resoluterc`
4. `<repo>/.resoluterc`
5. explicit CLI flags

`.resoluterc` uses a `[resolute]` section:

```ini
[resolute]
mode = ai
```

Git config multi-word keys use the dash form:

```bash
git config --global resolute.api-key <your-key>
git config --local resolute.max-retries 2
git config --local resolute.retry-delay 2
```

## 7. Standalone CLI

```bash
resolute <file>                 # one conflicted file
git resolute <file>             # via the git subcommand
resolute                        # batch: every conflicted file
resolute <file> --mode left     # deterministic side
resolute <file> -g "keep the public API contract"
```

Exit codes: `0` resolved / nothing to do, `1` failed, `2` usage error.

## 8. Troubleshooting / FAQ

| Symptom | Cause / fix |
|---|---|
| `E492: Not an editor command` on rename | Old `:AI*` names were removed in the clean break; use `:Resolve*`. |
| `E117: Unknown function: resolute#...` | The autoload file is not on the runtime path; add the repo root (`set runtimepath^=...`) or load the full plugin. |
| `E484: Can't open file resolute.vim` | `source resolute.vim` is cwd-relative; source by absolute path derived from `<sfile>`. |
| `AI backend request error: endpoint_url, model and messages are required` | The shim settings are incomplete; set `g:resolute_shim.endpoint_url` / `model` / `api_key` (or the role file). |
| ANSI codes in prompts / `color.ui = always` | All git calls pass `-c color.ui=false`; ensure your repo config does not force color. |
| Block restored after an error | Expected: the failure policy restores the block; check the warning message. |
| Unattended run stops on first failure | Expected: batch mode stops and does not stage the failing file. |

## 9. Testing

```bash
./test/run.sh
```

Runs the offline Vim, Python, and bats suites (no network, no key). See
[`tests.md`](tests.md).
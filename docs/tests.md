# Testing methodology

resolute ships an **offline** test suite that requires no network access and no
AI service key. The AI call is stubbed, so the suite is deterministic.

## 1. Running the suite

```bash
./test/run.sh
```

The runner (`test/run.sh`):

1. Discovers every `test/test_*.vim` fixture and runs it with
   `vim -Nu NONE -n -es -S <fixture>`; a fixture passes when it writes `PASS` to
   `/tmp/avr-tests/<name>.txt`.
2. Runs every `test/py/test_*.py` with `python3 <test> -q`.
3. Runs the bats suite (`test/bats/git-resolve-conflicts.bats`) when
   `test/tools/bats/bin/bats` is present.
4. Prints `ALL TESTS PASSED` and exits 0, or `TESTS FAILED` and exits 1.

### Continuous integration

GitHub Actions runs the suite on every push and pull request
(`.github/workflows/test.yml`): it checks out the `bats-core` submodule, installs
`vim-nox` (for `+python3`), installs bats into `test/tools/bats` via
`test/tools/bats-core/install.sh`, and runs `./test/run.sh`. A separate
`.github/workflows/lint.yml` runs `shellcheck` over the shell scripts, `vint`
(`.vint`, style severity) over the Vimscript, a headless `vim -Nu NONE -es
-c 'source plugin/resolute.vim'` smoke check, and `python3 -m py_compile` over
the Python sources.

The runner exports `RESOLUTE_ROOT` (the repository root) so fixtures and the bats
`setup()` can derive paths without hardcoding the checkout directory.

## 2. Test categories

### Vim fixtures (`test/test_*.vim`, 15 files)

Plain `vim -Nu NONE -es` scripts that assert on autoload functions and the
command surface. Each writes `PASS`/`FAIL` and exits non-zero on the first failed
assertion.

| Fixture | Area |
|---|---|
| `test_parser.vim` | `resolute#ParseBlocks` / `FindBlock` / `HasMarkers` / `Clip` (incl. diff3 `|||||||`). |
| `test_git_context.vim` | `resolute#GitContext` / `DetectOperation` on a non-merge repo. |
| `test_resolve_build_config.vim` | `resolute#BuildConfig` merge of `g:vim_ai_edit` + `g:resolute_config`. |
| `test_resolve_success.vim` | Successful AI resolution splices the block. |
| `test_resolve_empty.vim` | Empty AI response → block restored, no write. |
| `test_resolve_markers.vim` | Response still carrying markers → block restored. |
| `test_resolve_restore_on_error.vim` | Backend error → block restored. |
| `test_resolve_full_block.vim` | Full-block bounds (cursor-on-marker, range, batch). |
| `test_resolve_mode.vim` | Mode selection (`ai`/`left`/`right`/`base`). |
| `test_resolve_retry.vim` | Retry/backoff behaviour. |
| `test_resolve_backend_fn.vim` | Custom `g:resolute_backend_fn` dispatch. |
| `test_resolve_all.vim` | Batch bottom-up resolution. |
| `test_shim.vim` | Shim end-to-end with a fake shim command. |
| `test_shim_settings.vim` | `resolute#ShimSettings` resolution + fallbacks. |
| `test_command_range.vim` | The four `:Resolve*` commands exist; `:3,7ResolveConflict` forwards the real Ex range (3–7). |

### Python suites (`test/py/test_*.py`)

| Suite | Tests | Area |
|---|---|---|
| `test_shim.py` | 21 | Backend shim: transports, retries, error shapes, `Retry-After`. |
| `test_resolute.py` | 12 | Standalone CLI: outside-repo, side modes, AI stub, marker/empty reject, splice, multi-block, batch, config chain (repo/user/CLI, dash-form git keys). |
| `test_git_resolute.py` | 3 | `git resolute` wrapper delegation. |

### Bats suite (`test/bats/git-resolve-conflicts.bats`, 7 tests)

Shell helper: `check-conflicts` return codes, `git-resolve-vim` mode dispatch and
unknown-option rejection. The helper is sourced through process substitution, so
`setup()` exports `RESOLUTE_ROOT` first and strips the bottom
`continue-rebase-and-resolve` invocation with
`sed -E '/^continue-rebase-and-resolve( |$)/d'`.

## 3. Stubbing the AI call

Fixtures redefine the backend function (or point `g:resolute_shim.command` at a
fake script) so no real AI service is contacted. This is why the suite runs with
no key and no network.

## 4. Coverage rationale

- **Parser / clipping / failure paths are mandatory** — these are where the real
  bugs were (range collapse, byte-vs-character clipping, silent block deletion).
- **Config precedence** is covered for both the Vim side (`BuildConfig`) and the
  CLI side (repo/user/CLI + dash-form git keys).
- **Portability** is proven by running the suite from a renamed copy whose path
  contains a space, with `RESOLUTE_ROOT` unset.

## 5. Conventions

- Every new non-trivial function gets at least one assertion.
- Git-context fixtures build throwaway repositories under `$TMPDIR` (or
  `scratch/`); they never touch `experiment/`.
- On failure, fix the code (not the test) unless the test itself is wrong.
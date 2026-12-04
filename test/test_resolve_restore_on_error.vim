let s:root = exists('$RESOLUTE_ROOT') ? $RESOLUTE_ROOT : expand('<sfile>:p:h:h')
if empty(s:root)
  echoerr 'RESOLUTE_ROOT is not set and <sfile> could not be expanded'
  qa!
endif
execute 'set runtimepath^=' . fnameescape(s:root . '/test/stub')
execute 'set runtimepath+=' . fnameescape(s:root)
execute 'source ' . fnameescape(s:root . '/plugin/resolute.vim')
let g:resolute_backend_fn = 'vim_ai#AIEditRun'

let g:stub_calls = 0
let g:stub_throw = 1
let g:stub_error = 'KnownError: AI backend network error: [Errno -3] Temporary failure in name resolution'
let g:resolute_retry_delay = 0
let g:pass = 1

execute 'edit ' . fnameescape(s:root . '/scratch/tmp_testrepo/f.txt')
call setline(1, ['<<<<<<< LEFT', 'a', '=======', 'b', '>>>>>>> RIGHT', 'tail'])
let g:original = getline(1, '$')
let g:r = resolute#ResolveConflict(1, 5, '')
if g:r != 1
  let g:pass = 0
endif
" three attempts: two transient retries, then final failure
if g:stub_calls != 3
  let g:pass = 0
endif
let g:buf = getline(1, '$')
if g:buf != g:original
  let g:pass = 0
endif

" second scenario: non-transient failure must stop after ONE attempt, restore,
" and return failure (no retry for non-transient errors).
let g:stub_calls = 0
let g:stub_transient_left = 0
let g:stub_throw = 1
let g:stub_error = 'KnownError: AI edit refused the request'
call setline(1, ['<<<<<<< LEFT', 'a', '=======', 'b', '>>>>>>> RIGHT', 'tail'])
let g:original2 = getline(1, '$')
let g:r2 = resolute#ResolveConflict(1, 5, '')
if g:r2 != 1
  let g:pass = 0
endif
if g:stub_calls != 1
  let g:pass = 0
endif
let g:buf2 = getline(1, '$')
if g:buf2 != g:original2
  let g:pass = 0
endif

" third scenario: an HTTP client error (400/401/403/404) is NOT transient and
" must stop after ONE attempt; retrying a bad request or a bad key is pointless.
let g:stub_calls = 0
let g:stub_transient_left = 0
let g:stub_throw = 1
let g:stub_error = 'KnownError: HTTP 401: No auth credentials found'
call setline(1, ['<<<<<<< LEFT', 'a', '=======', 'b', '>>>>>>> RIGHT', 'tail'])
let g:original3 = getline(1, '$')
let g:r3 = resolute#ResolveConflict(1, 5, '')
if g:r3 != 1
  let g:pass = 0
endif
if g:stub_calls != 1
  let g:pass = 0
endif
let g:buf3 = getline(1, '$')
if g:buf3 != g:original3
  let g:pass = 0
endif

call writefile([g:pass ? 'PASS' : 'FAIL'], '/tmp/avr-tests/test_resolve_restore_on_error.txt')
qa!

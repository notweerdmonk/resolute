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
let g:stub_transient_left = 1
let g:stub_transient_error = 'KnownError: AI backend network error: [Errno -3] Temporary failure in name resolution'
let g:stub_result = 'resolved content'
let g:resolute_retry_delay = 0
let g:pass = 1

execute 'edit ' . fnameescape(s:root . '/scratch/tmp_testrepo/f.txt')
call setline(1, ['<<<<<<< LEFT', 'a', '=======', 'b', '>>>>>>> RIGHT', 'tail'])
let g:r = resolute#ResolveConflict(1, 5, '')
if g:r != 0
  let g:pass = 0
endif
if g:stub_calls != 2
  let g:pass = 0
endif
let g:buf = getline(1, '$')
if g:buf[0] !=# 'resolved content'
  let g:pass = 0
endif
if g:buf[1] !=# 'tail'
  let g:pass = 0
endif

" Rate limits (HTTP 429) are now owned by the backend (shim retries them with
" Retry-After), so the resolver must not retry them itself.
let g:stub_calls = 0
let g:stub_transient_left = 2
let g:stub_transient_error = 'KnownError: AI backend HTTP 429: rate limited'
call setline(1, ['<<<<<<< LEFT', 'a', '=======', 'b', '>>>>>>> RIGHT', 'tail'])
let g:r2 = resolute#ResolveConflict(1, 5, '')
if g:r2 != 1
  let g:pass = 0
endif
if g:stub_calls != 1
  let g:pass = 0
endif
if resolute#HasMarkers(getline(1, '$')) != 1
  let g:pass = 0
endif

call writefile([g:pass ? 'PASS' : 'FAIL'], '/tmp/avr-tests/test_resolve_retry.txt')
qa!

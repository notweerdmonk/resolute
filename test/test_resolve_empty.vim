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
let g:stub_result = ''
let g:pass = 1

execute 'edit ' . fnameescape(s:root . '/scratch/tmp_testrepo/f.txt')
call setline(1, ['<<<<<<< LEFT', 'a', '=======', 'b', '>>>>>>> RIGHT'])
let g:original = getline(1, '$')
let g:r = resolute#ResolveConflict(1, 5, '')
if g:r != 1
  let g:pass = 0
endif
if g:stub_calls != 1
  let g:pass = 0
endif
let g:buf = getline(1, '$')
" The conflict block must come back after an empty response; the failure is
" reported, not silent data loss.
if resolute#HasMarkers(g:buf) != 1
  let g:pass = 0
endif
if g:buf != g:original
  let g:pass = 0
endif

call writefile([g:pass ? 'PASS' : 'FAIL'], '/tmp/avr-tests/test_resolve_empty.txt')
qa!

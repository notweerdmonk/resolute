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
let g:stub_result = 'resolved content'
let g:pass = 1
let g:resolute_unattended = 1

execute 'edit ' . fnameescape(s:root . '/scratch/tmp_testrepo/f.txt')
call setline(1, ['<<<<<<< LEFT', 'a', '=======', 'b', '>>>>>>> RIGHT', '<<<<<<< L2', 'c', '=======', 'd', '>>>>>>> R2'])
let g:r = resolute#ResolveAllConflicts()
if g:r != 0
  let g:pass = 0
endif
if g:stub_calls != 2
  let g:pass = 0
endif
if len(g:stub_history) != 2
  let g:pass = 0
endif
" bottom-up: first call resolves the LAST block, second call the first block
if g:stub_history[0].first != 6 || g:stub_history[0].last != 10
  let g:pass = 0
endif
if g:stub_history[1].first != 1 || g:stub_history[1].last != 5
  let g:pass = 0
endif
let g:buf = getline(1, '$')
if len(g:buf) != 2
  let g:pass = 0
endif

call writefile([g:pass ? 'PASS' : 'FAIL'], '/tmp/avr-tests/test_resolve_all.txt')
qa!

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

" Q22.1: the renamed user commands must exist.
if exists(':ResolveConflict') != 2
  let g:pass = 0
endif
if exists(':ResolveNextConflict') != 2
  let g:pass = 0
endif
if exists(':ResolveAllConflicts') != 2
  let g:pass = 0
endif
if exists(':ResolveStatus') != 2
  let g:pass = 0
endif

" Q22.1 range trap: :3,7ResolveConflict must forward the real Ex range, not
" only the cursor line. The old bug collapsed <line1>/<line2> to one line.
execute 'edit ' . fnameescape(s:root . '/scratch/tmp_testrepo/f.txt')
call setline(1, ['preamble one', 'preamble two', '<<<<<<< LEFT', 'a', '=======', 'b', '>>>>>>> RIGHT', 'tail'])
execute '3,7ResolveConflict'
if g:stub_calls != 1
  let g:pass = 0
endif
if g:stub_first != 3 || g:stub_last != 7
  let g:pass = 0
endif
if g:stub_uses != 1
  let g:pass = 0
endif
let g:buf = getline(1, '$')
if len(g:buf) != 4
  let g:pass = 0
endif
if g:buf[0] !=# 'preamble one' || g:buf[1] !=# 'preamble two'
  let g:pass = 0
endif
if g:buf[2] !=# 'resolved content' || g:buf[3] !=# 'tail'
  let g:pass = 0
endif

call writefile([g:pass ? 'PASS' : 'FAIL'], '/tmp/avr-tests/test_command_range.txt')
qa!

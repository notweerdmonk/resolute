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
let g:stub_result = "<<<<<<< LEFT\nfoo\n=======\nbar\n>>>>>>> RIGHT\n"
let g:pass = 1

execute 'edit ' . fnameescape(s:root . '/scratch/tmp_testrepo/f.txt')
call setline(1, ['<<<<<<< LEFT', 'a', '=======', 'b', '>>>>>>> RIGHT', 'tail'])
let g:r = resolute#ResolveConflict(1, 5, '')
if g:r != 1
  let g:pass = 0
endif
let g:buf = getline(1, '$')
if empty(g:buf) || stridx(join(g:buf, "\n"), '<<<<<<< LEFT') < 0
  let g:pass = 0
endif

call writefile([g:pass ? 'PASS' : 'FAIL'], '/tmp/avr-tests/test_resolve_markers.txt')
qa!

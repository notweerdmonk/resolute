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
let g:stub_result = "resolved content\nsecond line"
let g:pass = 1

execute 'edit ' . fnameescape(s:root . '/scratch/tmp_testrepo/f.txt')
call setline(1, ['<<<<<<< LEFT', 'a', '=======', 'b', '>>>>>>> RIGHT', 'tail'])
let g:r = resolute#ResolveConflict(1, 5, '')
if g:r != 0
  let g:pass = 0
endif
if g:stub_calls != 1
  let g:pass = 0
endif
if g:stub_first != 1 || g:stub_last != 5
  let g:pass = 0
endif
if g:stub_uses != 1
  let g:pass = 0
endif
if g:stub_instruction !~# 'Resolve the selected Git conflict block'
  let g:pass = 0
endif
if get(g:stub_config, 'options', {})->get('max_tokens') != 16384
  let g:pass = 0
endif
if stridx(get(g:stub_config, 'prompt', ''), 'Repository operation') < 0
  let g:pass = 0
endif
let g:buf = getline(1, '$')
if g:buf[0] !=# 'resolved content' || g:buf[1] !=# 'second line' || g:buf[2] !=# 'tail'
  let g:pass = 0
endif

call writefile([g:pass ? 'PASS' : 'FAIL'], '/tmp/avr-tests/test_resolve_success.txt')
qa!

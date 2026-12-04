let s:root = exists('$RESOLUTE_ROOT') ? $RESOLUTE_ROOT : expand('<sfile>:p:h:h')
if empty(s:root)
  echoerr 'RESOLUTE_ROOT is not set and <sfile> could not be expanded'
  qa!
endif
execute 'set runtimepath^=' . fnameescape(s:root . '/test/stub')
execute 'set runtimepath+=' . fnameescape(s:root)
execute 'source ' . fnameescape(s:root . '/plugin/resolute.vim')

let g:stub_calls = 0
let g:stub_result = ''
let g:pass = 1

function! s:ResetBuffer() abort
  execute 'edit! ' . fnameescape(s:root . '/scratch/tmp_testrepo/f.txt')
  call setline(1, ['<<<<<<< LEFT', 'a', '=======', 'b', '>>>>>>> RIGHT', 'tail'])
endfunction

" Q17: per-call mode override 'left' picks the left side without the AI backend.
call s:ResetBuffer()
let g:resolute_mode = 'ai'
let g:resolute_backend_fn = 'vim_ai#AIEditRun'
let g:stub_calls = 0
let g:stub_result = 'must not be used'
let g:r = resolute#ResolveConflict(1, 5, '', 'left')
if g:r != 0
  let g:pass = 0
endif
if g:stub_calls != 0
  let g:pass = 0
endif
if getline(1) !=# 'a' || getline(2) !=# 'tail'
  let g:pass = 0
endif

" Q17: per-call mode override 'right' picks the right side without the AI backend.
call s:ResetBuffer()
let g:stub_calls = 0
let g:stub_result = 'must not be used'
let g:r = resolute#ResolveConflict(1, 5, '', 'right')
if g:r != 0
  let g:pass = 0
endif
if g:stub_calls != 0
  let g:pass = 0
endif
if getline(1) !=# 'b' || getline(2) !=# 'tail'
  let g:pass = 0
endif

" Q17: global mode override drives deterministic resolution without the AI backend.
call s:ResetBuffer()
let g:resolute_mode = 'right'
let g:stub_calls = 0
let g:stub_result = 'must not be used'
let g:r = resolute#ResolveConflict(1, 5, '')
if g:r != 0
  let g:pass = 0
endif
if g:stub_calls != 0
  let g:pass = 0
endif
if getline(1) !=# 'b' || getline(2) !=# 'tail'
  let g:pass = 0
endif

" Q17: per-call mode override 'ai' keeps the LLM path through the stub.
call s:ResetBuffer()
let g:resolute_mode = 'ai'
let g:stub_calls = 0
let g:stub_result = 'llm resolved content'
let g:r = resolute#ResolveConflict(1, 5, '', 'ai')
if g:r != 0
  let g:pass = 0
endif
if g:stub_calls != 1
  let g:pass = 0
endif
if getline(1) !=# 'llm resolved content'
  let g:pass = 0
endif

" Q17: unknown mode fails and leaves the buffer untouched.
call s:ResetBuffer()
let g:resolute_mode = 'ai'
let g:r = resolute#ResolveConflict(1, 5, '', 'bogus')
if g:r == 0
  let g:pass = 0
endif
if getline(1) !=# '<<<<<<< LEFT' || getline(2) !=# 'a'
  let g:pass = 0
endif

call writefile([g:pass ? 'PASS' : 'FAIL'], '/tmp/avr-tests/test_resolve_mode.txt')
qa!

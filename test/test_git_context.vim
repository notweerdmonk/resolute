let s:root = exists('$RESOLUTE_ROOT') ? $RESOLUTE_ROOT : expand('<sfile>:p:h:h')
if empty(s:root)
  echoerr 'RESOLUTE_ROOT is not set and <sfile> could not be expanded'
  qa!
endif
execute 'set runtimepath^=' . fnameescape(s:root . '/test/stub')
execute 'set runtimepath+=' . fnameescape(s:root)
execute 'source ' . fnameescape(s:root . '/plugin/resolute.vim')

let g:pass = 1
let g:vcs = resolute#GitContext(s:root, 'scripts/resolute.vim')
if get(g:vcs, 'operation', '') !=# ''
  let g:pass = 0
endif
if get(g:vcs, 'incoming_rev', '') !=# ''
  let g:pass = 0
endif
if get(g:vcs, 'current_rev', '') ==# ''
  let g:pass = 0
endif
if empty(get(g:vcs, 'sections', []))
  let g:pass = 0
endif
let g:op = resolute#DetectOperation(s:root)
if !empty(g:op)
  let g:pass = 0
endif

call writefile([g:pass ? 'PASS' : 'FAIL'], '/tmp/avr-tests/test_git_context.txt')
qa!

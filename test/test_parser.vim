let s:root = exists('$RESOLUTE_ROOT') ? $RESOLUTE_ROOT : expand('<sfile>:p:h:h')
if empty(s:root)
  echoerr 'RESOLUTE_ROOT is not set and <sfile> could not be expanded'
  qa!
endif
execute 'set runtimepath^=' . fnameescape(s:root . '/test/stub')
execute 'set runtimepath+=' . fnameescape(s:root)
execute 'source ' . fnameescape(s:root . '/plugin/resolute.vim')

let g:pass = 1

let g:parsed = resolute#ParseBlocks(['a', '<<<<<<< LEFT', 'b', '||||||| BASE', 'c', '=======', 'd', '>>>>>>> RIGHT', 'e'])
if get(g:parsed, 'error', 'x') !=# ''
  let g:pass = 0
endif
if len(get(g:parsed, 'blocks', [])) != 1
  let g:pass = 0
endif
let g:blk = get(g:parsed, 'blocks', [])[0]
if get(g:blk, 'start', -1) != 2 || get(g:blk, 'end', -1) != 8 || get(g:blk, 'has_base', 0) != 1
  let g:pass = 0
endif

let g:p2 = resolute#ParseBlocks(['<<<<<<< A', 'x', '=======', 'y', '>>>>>>> B', 'z', '<<<<<<< C', 'p', '=======', 'q', '>>>>>>> D'])
if len(get(g:p2, 'blocks', [])) != 2
  let g:pass = 0
endif

let g:p3 = resolute#ParseBlocks(['<<<<<<< A', 'x'])
if get(g:p3, 'error', '') ==# ''
  let g:pass = 0
endif

let g:p4 = resolute#ParseBlocks(['a', 'b'])
if len(get(g:p4, 'blocks', [])) != 0 || get(g:p4, 'error', '') !=# ''
  let g:pass = 0
endif

let g:f = resolute#FindBlock(get(g:parsed, 'blocks', []), 1, 4)
if !empty(get(g:f, 'error', '')) || get(get(g:f, 'block', {}), 'start', -1) != 2
  let g:pass = 0
endif
let g:f2 = resolute#FindBlock(get(g:parsed, 'blocks', []), 9, 20)
if empty(get(g:f2, 'error', ''))
  let g:pass = 0
endif

if resolute#HasMarkers(['a', '<<<<<<< LEFT']) != 1
  let g:pass = 0
endif
if resolute#HasMarkers(['a', 'b']) != 0
  let g:pass = 0
endif

if resolute#Clip('short', 10) !=# 'short'
  let g:pass = 0
endif
let g:long = repeat('x', 100)
let g:c = resolute#Clip(g:long, 10)
if stridx(g:c, '[context clipped]') < 0
  let g:pass = 0
endif
if resolute#Clip('short', 10) !=# 'short'
  let g:pass = 0
endif

call writefile([g:pass ? 'PASS' : 'FAIL'], '/tmp/avr-tests/test_parser.txt')
qa!

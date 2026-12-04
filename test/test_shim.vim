let s:root = exists('$RESOLUTE_ROOT') ? $RESOLUTE_ROOT : expand('<sfile>:p:h:h')
if empty(s:root)
  echoerr 'RESOLUTE_ROOT is not set and <sfile> could not be expanded'
  qa!
endif
execute 'set runtimepath^=' . fnameescape(s:root . '/test/stub')
execute 'set runtimepath+=' . fnameescape(s:root)
execute 'source ' . fnameescape(s:root . '/plugin/resolute.vim')

let g:pass = 1
let g:resolute_retry_delay = 0

" Fake shim: capture stdin and answer with two lines.
let g:fake = '/tmp/avr-tests/fake_shim.sh'
call writefile([
      \ '#!/bin/sh',
      \ 'cat > /tmp/avr-tests/shim_request.json',
      \ "printf 'resolved from shim\\nsecond line'",
      \ ], g:fake)
call system('chmod +x ' . shellescape(g:fake))

let g:resolute_shim = {
      \ 'endpoint_url': 'https://test.invalid/v1/chat/completions',
      \ 'model': 'test-setting',
      \ 'api_key': 'secret',
      \ 'command': 'sh ' . shellescape(g:fake),
      \ }

execute 'edit! ' . fnameescape(s:root . '/scratch/tmp_testrepo/f.txt')
call setline(1, ['<<<<<<< LEFT', 'a', '=======', 'b', '>>>>>>> RIGHT', 'tail'])
let g:r = resolute#ResolveConflict(1, 5, '')
if g:r != 0
  let g:pass = 0
endif

" Buffer replaced by the shim response.
let g:buf = getline(1, '$')
if len(g:buf) != 3
  let g:pass = 0
endif
if g:buf[0] !=# 'resolved from shim' || g:buf[1] !=# 'second line' || g:buf[2] !=# 'tail'
  let g:pass = 0
endif

" Request JSON carries the resolved settings, messages and options.
let g:req = json_decode(join(readfile('/tmp/avr-tests/shim_request.json'), "\n"))
if get(g:req, 'endpoint_url', '') !=# 'https://test.invalid/v1/chat/completions'
  let g:pass = 0
endif
if get(g:req, 'model', '') !=# 'test-setting'
  let g:pass = 0
endif
if get(g:req, 'api_key', '') !=# 'secret'
  let g:pass = 0
endif
if len(get(g:req, 'messages', [])) != 2
  let g:pass = 0
endif
if get(g:req.messages[0], 'role', '') !=# 'system'
  let g:pass = 0
endif
if get(g:req.messages[1], 'role', '') !=# 'user'
  let g:pass = 0
endif
if stridx(get(g:req.messages[1], 'content', ''), '>>> selection') < 0
  let g:pass = 0
endif
if stridx(get(g:req.messages[1], 'content', ''), '<<<<<<< LEFT') < 0
  let g:pass = 0
endif
if get(get(g:req, 'options', {}), 'max_tokens', 0) != 16384
  let g:pass = 0
endif
if get(get(g:req, 'options', {}), 'max_retries', -1) != 2
  let g:pass = 0
endif
if get(get(g:req, 'options', {}), 'retry_delay', -1) != 2
  let g:pass = 0
endif

" Retry knobs of zero are forwarded verbatim into the shim request.
let g:resolute_shim = {
      \ 'endpoint_url': 'https://test.invalid/v1/chat/completions',
      \ 'model': 'test_setting',
      \ 'api_key': 'secret',
      \ 'command': 'sh ' . shellescape(g:fake),
      \ 'max_retries': 0,
      \ 'retry_delay': 0,
      \ }
call setline(1, ['<<<<<<< LEFT', 'a', '=======', 'b', '>>>>>>> RIGHT', 'tail'])
let g:r3 = resolute#ResolveConflict(1, 5, '')
if g:r3 != 0
  let g:pass = 0
endif
let g:req = json_decode(join(readfile('/tmp/avr-tests/shim_request.json'), "\n"))
if get(get(g:req, 'options', {}), 'max_retries', -1) != 0
  let g:pass = 0
endif
if get(get(g:req, 'options', {}), 'retry_delay', -1) != 0
  let g:pass = 0
endif

" A failing shim throws, so the resolver restores the block and fails.
let g:resolute_shim.command = 'sh -c "echo shim boom >&2; exit 3"'
call setline(1, ['<<<<<<< LEFT', 'a', '=======', 'b', '>>>>>>> RIGHT', 'tail'])
let g:r2 = resolute#ResolveConflict(1, 5, '')
if g:r2 != 1
  let g:pass = 0
endif
if resolute#HasMarkers(getline(1, '$')) != 1
  let g:pass = 0
endif
if getline(1) !=# '<<<<<<< LEFT' || getline(6) !=# 'tail'
  let g:pass = 0
endif

call writefile([g:pass ? 'PASS' : 'FAIL'], '/tmp/avr-tests/test_shim.txt')
qa!

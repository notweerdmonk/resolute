function! vim_ai#AIEditRun(uses_range, config, ...) range abort
  let g:stub_calls = get(g:, 'stub_calls', 0) + 1
  if get(g:, 'stub_transient_left', 0) > 0
    let g:stub_transient_left = g:stub_transient_left - 1
    let g:stub_transient_error = get(g:, 'stub_transient_error', 'KnownError: HTTP 429: rate limited')
    throw g:stub_transient_error
  endif
  if get(g:, 'stub_throw', 0)
    let g:stub_error = get(g:, 'stub_error', 'KnownError: HTTP 429: rate limited')
    throw g:stub_error
  endif
  let g:stub_first = a:firstline
  let g:stub_last = a:lastline
  let g:stub_uses = a:uses_range
  let g:stub_config = a:config
  let g:stub_instruction = a:0 > 0 ? a:1 : ''
  let g:stub_result = get(g:, 'stub_result', '')
  let g:stub_history = get(g:, 'stub_history', [])
  call add(g:stub_history, {'first': a:firstline, 'last': a:lastline, 'uses': a:uses_range})
  let l:lines = getline(1, '$')
  let l:new = []
  if a:firstline > 1
    let l:new = l:lines[0 : a:firstline - 2]
  endif
  if !empty(g:stub_result)
    call extend(l:new, split(g:stub_result, "\n"))
  endif
  if a:lastline < len(l:lines)
    call extend(l:new, l:lines[a:lastline : len(l:lines) - 1])
  endif
  call setline(1, l:new)
  if line('$') > len(l:new)
    silent execute (len(l:new) + 1) . ',$delete _'
  endif
  return 0
endfunction

function! vim_ai#StubRun(uses_range, config, ...) range abort
  let g:stub_backend_fn = 'vim_ai#StubRun'
  let g:stub_calls = get(g:, 'stub_calls', 0) + 1
  let g:stub_first = a:firstline
  let g:stub_last = a:lastline
  let g:stub_uses = a:uses_range
  let g:stub_config = a:config
  let g:stub_instruction = a:0 > 0 ? a:1 : ''
  let g:stub_result = get(g:, 'stub_result', '')
  let l:lines = getline(1, '$')
  let l:new = []
  if a:firstline > 1
    let l:new = l:lines[0 : a:firstline - 2]
  endif
  if !empty(g:stub_result)
    call extend(l:new, split(g:stub_result, "\n"))
  endif
  if a:lastline < len(l:lines)
    call extend(l:new, l:lines[a:lastline : len(l:lines) - 1])
  endif
  call setline(1, l:new)
  if line('$') > len(l:new)
    silent execute (len(l:new) + 1) . ',$delete _'
  endif
  return 0
endfunction

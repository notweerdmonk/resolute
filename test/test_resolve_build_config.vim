let s:root = exists('$RESOLUTE_ROOT') ? $RESOLUTE_ROOT : expand('<sfile>:p:h:h')
if empty(s:root)
  echoerr 'RESOLUTE_ROOT is not set and <sfile> could not be expanded'
  qa!
endif
execute 'set runtimepath^=' . fnameescape(s:root . '/test/stub')
execute 'set runtimepath+=' . fnameescape(s:root)
execute 'source ' . fnameescape(s:root . '/plugin/resolute.vim')

let g:pass = 1
let g:resolute_config = {
      \ 'options': {
      \   'max_tokens': 16384,
      \   'reasoning': {
      \     'effort': 'medium',
      \     'enabled': '1',
      \     'exclude': '1',
      \     'max_tokens': '4096',
      \   },
      \ },
      \ }
let g:config = resolute#BuildConfig()
let g:opts = get(g:config, 'options', {})
let g:reasoning = get(g:opts, 'reasoning', {})
if type(g:reasoning.enabled) != v:t_bool || g:reasoning.enabled != v:true
  let g:pass = 0
endif
if type(g:reasoning.exclude) != v:t_bool || g:reasoning.exclude != v:true
  let g:pass = 0
endif
if type(g:reasoning.max_tokens) != v:t_number || g:reasoning.max_tokens != 4096
  let g:pass = 0
endif
if get(g:opts, 'max_tokens', -1) != 16384
  let g:pass = 0
endif

" accept set is aligned with the AI backend: words and case-insensitive forms.
let g:resolute_config = {
      \ 'options': {
      \   'reasoning': {'enabled': 'yes', 'exclude': 'FALSE'},
      \ },
      \ }
let g:r2 = get(get(resolute#BuildConfig(), 'options', {}), 'reasoning', {})
if type(g:r2.enabled) != v:t_bool || g:r2.enabled != v:true
  let g:pass = 0
endif
if type(g:r2.exclude) != v:t_bool || g:r2.exclude != v:false
  let g:pass = 0
endif

" an unrecognised value is left alone so the AI backend rejects it, instead of
" being silently read as false here.
let g:resolute_config = {
      \ 'options': {
      \   'reasoning': {'enabled': 'maybe'},
      \ },
      \ }
let g:r3 = get(get(resolute#BuildConfig(), 'options', {}), 'reasoning', {})
if type(g:r3.enabled) != v:t_string || g:r3.enabled !=# 'maybe'
  let g:pass = 0
endif

" a real Boolean passes through untouched.
let g:resolute_config = {
      \ 'options': {
      \   'reasoning': {'enabled': v:true, 'exclude': v:false},
      \ },
      \ }
let g:r4 = get(get(resolute#BuildConfig(), 'options', {}), 'reasoning', {})
if type(g:r4.enabled) != v:t_bool || g:r4.enabled != v:true
  let g:pass = 0
endif
if type(g:r4.exclude) != v:t_bool || g:r4.exclude != v:false
  let g:pass = 0
endif

" The AI backend accepts only one of reasoning.effort / reasoning.max_tokens; the
" decided precedence keeps max_tokens and drops the redundant effort.
let g:resolute_config = {
      \ 'options': {
      \   'reasoning': {'effort': 'medium', 'max_tokens': 4096},
      \ },
      \ }
let g:r5 = get(get(resolute#BuildConfig(), 'options', {}), 'reasoning', {})
if has_key(g:r5, 'effort')
  let g:pass = 0
endif
if get(g:r5, 'max_tokens', -1) != 4096
  let g:pass = 0
endif

" with only an effort set, it must be kept.
let g:resolute_config = {
      \ 'options': {
      \   'reasoning': {'effort': 'medium'},
      \ },
      \ }
let g:r6 = get(get(resolute#BuildConfig(), 'options', {}), 'reasoning', {})
if get(g:r6, 'effort', '') !=# 'medium'
  let g:pass = 0
endif

call writefile([g:pass ? 'PASS' : 'FAIL'], '/tmp/avr-tests/test_resolve_build_config.txt')
qa!

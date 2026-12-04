let s:root = exists('$RESOLUTE_ROOT') ? $RESOLUTE_ROOT : expand('<sfile>:p:h:h')
if empty(s:root)
  echoerr 'RESOLUTE_ROOT is not set and <sfile> could not be expanded'
  qa!
endif
execute 'set runtimepath^=' . fnameescape(s:root . '/test/stub')
execute 'set runtimepath+=' . fnameescape(s:root)
execute 'source ' . fnameescape(s:root . '/plugin/resolute.vim')

let g:pass = 1

" 1. Explicit shim settings win.
let g:resolute_shim = {
      \ 'endpoint_url': 'https://explicit.invalid/v1',
      \ 'model': 'explicit-setting',
      \ 'api_key': 'explicit-key',
      \ }
let g:s = resolute#ShimSettings()
if get(g:s, 'error', 'x') !=# ''
  let g:pass = 0
endif
if get(g:s, 'endpoint_url', '') !=# 'https://explicit.invalid/v1'
  let g:pass = 0
endif
if get(g:s, 'model', '') !=# 'explicit-setting'
  let g:pass = 0
endif
if get(g:s, 'api_key', '') !=# 'explicit-key'
  let g:pass = 0
endif
if get(g:s, 'transport', '') !=# 'python'
  let g:pass = 0
endif
if stridx(get(g:s, 'command', ''), 'python3 ') !=# 0
  let g:pass = 0
endif
if stridx(get(g:s, 'command', ''), '/provider/default/ai_backend_shim.py') < 0
  let g:pass = 0
endif

" 1b. The transport can be overridden explicitly.
let g:resolute_shim = {
      \ 'endpoint_url': 'https://explicit.invalid/v1',
      \ 'model': 'explicit-setting',
      \ 'api_key': 'explicit-key',
      \ 'transport': 'curl',
      \ }
let g:s = resolute#ShimSettings()
if get(g:s, 'transport', '') !=# 'curl'
  let g:pass = 0
endif
if get(g:s, 'max_retries', 0) != 2
  let g:pass = 0
endif
if get(g:s, 'retry_delay', 0) != 2
  let g:pass = 0
endif

" 1c. Retry knobs set through the setting are surfaced for forwarding.
let g:resolute_shim = {
      \ 'endpoint_url': 'https://explicit.invalid/v1',
      \ 'model': 'explicit-setting',
      \ 'api_key': 'explicit-key',
      \ 'max_retries': 5,
      \ 'retry_delay': 7,
      \ }
let g:s = resolute#ShimSettings()
if get(g:s, 'max_retries', 0) != 5
  let g:pass = 0
endif
if get(g:s, 'retry_delay', 0) != 7
  let g:pass = 0
endif

" 1d. Retry knobs of zero are surfaced verbatim (explicit zero is honoured).
let g:resolute_shim = {
      \ 'endpoint_url': 'https://explicit.invalid/v1',
      \ 'model': 'explicit-setting',
      \ 'api_key': 'explicit-key',
      \ 'max_retries': 0,
      \ 'retry_delay': 0,
      \ }
let g:s = resolute#ShimSettings()
if get(g:s, 'max_retries', -1) != 0
  let g:pass = 0
endif
if get(g:s, 'retry_delay', -1) != 0
  let g:pass = 0
endif

" 2. Role-file fallback: AI setting, token file and the backend-config global
"    named from the role supply the missing values.
let g:rolefile = '/tmp/avr-tests/roles-test.ini'
let g:tokenfile = '/tmp/avr-tests/token-test'
call writefile([
      \ '[default]',
      \ 'provider = testbackend',
      \ 'options.model = role-setting',
      \ 'options.token_file_path = ' . g:tokenfile,
      \ ], g:rolefile)
call writefile(['role-key'], g:tokenfile)
let g:vim_ai_roles_config_file = g:rolefile
let g:vim_ai_testbackend_config = {'endpoint_url': 'https://role.invalid/v1'}
let g:resolute_shim = {}
let g:s = resolute#ShimSettings()
if get(g:s, 'error', 'x') !=# ''
  let g:pass = 0
endif
if get(g:s, 'endpoint_url', '') !=# 'https://role.invalid/v1'
  let g:pass = 0
endif
if get(g:s, 'model', '') !=# 'role-setting'
  let g:pass = 0
endif
if get(g:s, 'api_key', '') !=# 'role-key'
  let g:pass = 0
endif

" 3. A missing key is reported, not silently accepted.
let g:resolute_shim = {
      \ 'endpoint_url': 'https://x.invalid/v1',
      \ 'model': 'x-setting',
      \ 'token_file_path': '/nonexistent/avr-token',
      \ }
let g:s = resolute#ShimSettings()
if get(g:s, 'error', '') ==# ''
  let g:pass = 0
endif

" 4. A missing role file and no explicit settings report an error.
let g:resolute_shim = {}
let g:vim_ai_roles_config_file = '/nonexistent/avr-roles.ini'
let g:s = resolute#ShimSettings()
if get(g:s, 'error', '') ==# ''
  let g:pass = 0
endif

call writefile([g:pass ? 'PASS' : 'FAIL'], '/tmp/avr-tests/test_shim_settings.txt')
qa!

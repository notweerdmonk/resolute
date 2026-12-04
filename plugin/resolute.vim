"
" MIT License
"
" Copyright (c) 2026 notweerdmonk
"
" Permission is hereby granted, free of charge, to any person obtaining a copy
" of this software and associated documentation files (the "Software"), to deal
" in the Software without restriction, including without limitation the rights
" to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
" copies of the Software, and to permit persons to whom the Software is
" furnished to do so, subject to the following conditions:
"
" The above copyright notice and this permission notice shall be included in all
" copies or substantial portions of the Software.
"
" THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
" IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
" FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
" AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
" LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
" OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
" SOFTWARE.
"

scriptencoding utf-8

" resolute.vim — defaults and user commands.
"
" Loaded automatically by Vim once this directory is on 'runtimepath'
" (vim-plug / packadd / :packadd resolute).
"
" The load guard lives in autoload/resolute.vim so that the
" autoload entry point is only sourced once, on first use.

execute 'set runtimepath+=' . fnameescape(expand('<sfile>:p:h:h'))

let g:resolute_context_radius = get(g:, 'resolute_context_radius', 24)
let g:resolute_max_stage_chars = get(g:, 'resolute_max_stage_chars', 5000)
let g:resolute_max_guidance_chars = get(g:, 'resolute_max_guidance_chars', 5000)
let g:resolute_max_grep_chars = get(g:, 'resolute_max_grep_chars', 3500)
" Backoff before a retry, in seconds; doubled on the second retry. Set to 0 to
" retry immediately.
let g:resolute_retry_delay = get(g:, 'resolute_retry_delay', 2)

if !exists('g:resolute_config')
  let g:resolute_config = {
        \ 'options': {
        \   'max_tokens': 16384,
        \   'request_timeout': 120,
        \   'reasoning': {
        \     'effort': 'medium',
        \     'exclude': v:true,
        \     'enabled': v:true,
        \     'max_tokens': 4096,
        \   },
        \ },
        \ }
endif

if !exists('g:resolute_unattended')
  let g:resolute_unattended = 0
endif

if !exists('g:resolute_backend_fn')
  let g:resolute_backend_fn = 'resolute#ShimRun'
endif

" Settings for the built-in shim. Empty keys fall back to the AI role file and
" the backend-config global named from that file. max_retries retries transient
" backend faults (HTTP 429 / 5xx) after the initial attempt; retry_delay is the
" base backoff in seconds.
if !exists('g:resolute_shim')
  let g:resolute_shim = {
        \ 'max_retries': 2,
        \ 'retry_delay': 2,
        \ }
endif

if !exists('g:resolute_mode')
  let g:resolute_mode = 'ai'
endif

if !exists('g:resolute_headless')
  let g:resolute_headless = 0
endif

if !exists('g:resolute_role')
  let g:resolute_role = ''
endif

command! -range -nargs=* ResolveConflict call resolute#ResolveConflict(<line1>, <line2>, <q-args>)
command! -nargs=0 ResolveNextConflict call resolute#ResolveNextConflict()
command! -nargs=0 ResolveAllConflicts call resolute#ResolveAllConflicts()
command! -nargs=0 ResolveStatus call resolute#Status()

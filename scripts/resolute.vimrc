set nocompatible

set encoding=UTF-8

filetype on
filetype plugin indent on

syntax on

set hlsearch
set incsearch

set number
set relativenumber
set ruler

"set showmatch

set autoread

set mouse=a

set pastetoggle=<F2>

set tabstop=2
set shiftwidth=2
set softtabstop=2
set expandtab

set autoindent
set smartindent

set wrap
set textwidth=80
set formatoptions+=tqn1
autocmd FileType * set formatoptions+=tqn1

set wildmenu

let s:root = expand('<sfile>:p:h:h')        " repo root

execute 'set runtimepath^=' . fnameescape(s:root . '/../vim-ai-llm/vim-ai-provider-openrouter')
execute 'set runtimepath^=' . fnameescape(s:root . '/../vim-ai-llm/vim-ai')

let &runtimepath = s:root . ',' . &runtimepath

" load the full plugin explicitly (loadplugins is off under -Nu NONE)
execute 'source ' . fnameescape(s:root . '/plugin/resolute.vim')

" load the standalone plugin explicitly (loadplugins is off under -Nu NONE)
"execute 'source ' . fnameescape(s:root . '/scripts/resolute.vim')

" vim-ai
let g:vim_ai_roles_config_file = '~/.config/roles-openrouter.ini'

" vim-ai backend: editing-runtime override selected for the live run; the
" built-in shim (resolute#ShimRun) is the plugin default otherwise
let g:resolute_backend_fn = 'vim_ai#AIEditRun'
let g:resolute_mode = 'ai'

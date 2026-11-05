" Minimal vimrc for Kite's scripted vim recording (Tests/TerminalKitTests/Recording/SessionScriptCatalog.swift).
syntax on
set mouse=a
set laststatus=2
set number
" Curly underline, sent as SGR 4:3 / 4:0, on every occurrence of the word "wavy".
let &t_Cs = "\e[4:3m"
let &t_Ce = "\e[4:0m"
highlight KiteWavy cterm=undercurl ctermul=1
match KiteWavy /wavy/

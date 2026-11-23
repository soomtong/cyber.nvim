" Fallback for when the tree-sitter parser is not built.
if exists('b:current_syntax')
  finish
endif

syntax keyword cyberKeyword if else switch case while for break continue pass begin
syntax keyword cyberKeyword or and not as with var move const global scope sink
syntax keyword cyberKeyword fn fnsym return self yield fiber spawn suspend
syntax keyword cyberKeyword type struct cstruct cunion enum trait try use
syntax keyword cyberConstant true false none undef
syntax keyword cyberType void error bool int float str byte symbol any dyn
syntax keyword cyberType i8 i16 i32 i64 r8 r16 r32 r64 f32 f64

syntax match cyberNumber "\<\d[0-9_]*\%(\.\d[0-9_]*\)\=\%([eE][+-]\=\d\+\)\=\>"
syntax match cyberNumber "\<0[xob][0-9a-fA-F_]\+\>"
syntax match cyberAttribute "#\[[^\]]*\]"
syntax region cyberString start=+'+ skip=+\\.+ end=+'+
syntax region cyberString start=+"+ skip=+\\.+ end=+"+
syntax match cyberComment "--.*$"
syntax match cyberComment "\%^#!.*$"

highlight default link cyberKeyword Keyword
highlight default link cyberConstant Constant
highlight default link cyberType Type
highlight default link cyberNumber Number
highlight default link cyberAttribute PreProc
highlight default link cyberString String
highlight default link cyberComment Comment

let b:current_syntax = 'cyber'

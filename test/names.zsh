#!/usr/bin/env zsh
#
# names.zsh - zsd refuses the file names that break AsciiDoc links, and only those
#
# usage: zsh -f test/names.zsh

emulate -R zsh

typeset -g here=${0:A:h} tmp name
typeset -gi bad=0
typeset -a good refused
good=( zinit.zsh _git .zshrc 'a b.zsh' a-b_c.zsh 10_foo.zsh foo@bar.zsh c+x.zsh )
refused=( zsdoc a--b.zsh a...b.zsh __init__.sh -x.zsh @x.zsh →x.zsh g++.zsh "it's.zsh" 'a"b.zsh' 'a]b.zsh'
    'x(C).zsh' '$(print x).zsh' 'a`b.zsh' 'a#b.zsh' )
tmp=$(mktemp -d ${TMPDIR:-/tmp}/names.XXXXXX) || exit 2
trap '[[ -d $tmp && $tmp == */names.* ]] && rm -rf -- $tmp' EXIT
mkdir $tmp/in && cd $tmp || exit 2
for name in $good $refused; do
    print 'f() { : }' > in/$name
done
$here/../zsd -q in/$^good in/$^refused >/dev/null 2>&1
for name in $good; do
    [[ -f zsdoc/$name.adoc ]] || { print -r -- "FAIL  refused: $name"; (( bad++ )) }
done
for name in $refused; do
    [[ -d zsdoc/data/functions/$name ]] && { print -r -- "FAIL  accepted: $name"; (( bad++ )) }
done
(( bad )) && exit 1
print -r -- "names: ok - $(( $#good + $#refused )) names"

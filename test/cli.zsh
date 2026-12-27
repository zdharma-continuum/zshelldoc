#!/usr/bin/env zsh
#
# cli.zsh - options, messages and exit status of zsd
#
# usage: zsh -f test/cli.zsh

emulate -R zsh
setopt extended_glob

typeset -g here=${0:A:h} tmp out err
typeset -gi bad=0 n=0 ret
tmp=$(mktemp -d ${TMPDIR:-/tmp}/cli.XXXXXX) || exit 2
trap '[[ -d $tmp && $tmp == */cli.* ]] && rm -rf -- $tmp' EXIT
mkdir $tmp/dir && cd $tmp || exit 2
print '# synopsis {{{SYN}}}\n\nautoload helper\n\n# first thing.\n# second thing.\nf() { helper }' > a.zsh
print '# Helps.\nhelper() { : }' > dir/helper

# run ARGS...: sets ret, out and err
run() {
    rm -rf zsdoc
    $here/../zsd "$@" >out 2>err
    ret=$? out=$(<out) err=$(<err)
}
# ok WHAT: the status of the last command is the result
ok() {
    (( $? )) && { print -r -- "FAIL  $1: exit $ret, stdout: $out, stderr: $err"; (( bad++ )) }
    (( n++ ))
}

run --htlm a.zsh
[[ $ret -eq 1 && $err == 'Error: bad option: --htlm.'* && ! -e zsdoc ]]; ok 'an unknown option stops zsd'
run a.zsh --title
[[ $ret -eq 1 && $err == *'missing argument for option: --title'* && ! -e zsdoc ]]; ok 'an option without its value stops zsd'
run --title=T a.zsh
[[ $ret -eq 0 && $(<zsdoc/zsdoc.adoc) == *'= pass:c[T]'* ]]; ok '--title=T'
run a.zsh
[[ $ret -eq 0 && $(<zsdoc/a.zsh.adoc) == *SYN*'# second'* && $(<zsdoc/a.zsh.adoc) != *Helps* ]]; ok 'no options'
run --scomm a.zsh
[[ $ret -eq 0 && $(<zsdoc/a.zsh.adoc) == *second* && $(<zsdoc/a.zsh.adoc) != *'# second'* ]]; ok --scomm
for opt in -f --fpath; do
    run $opt dir a.zsh
    [[ $ret -eq 0 && $(<zsdoc/a.zsh.adoc) == *Helps* ]]; ok $opt
done
run --synopsis 'one\ntwo' a.zsh
[[ $ret -eq 0 && $(<zsdoc/a.zsh.adoc) == *$'one\ntwo'* && $(<zsdoc/a.zsh.adoc) != *SYN* ]]; ok --synopsis
print '# synopsis [[SYN]]\n\nf() { : }' > b.zsh
run --blocka '[[' --blockb ']]' b.zsh
[[ $ret -eq 0 && $(<zsdoc/b.zsh.adoc) == *$'\nSYN\n'* ]]; ok '--blocka and --blockb'
for opt in -h --help; do
    run $opt
    [[ $ret -eq 0 && $out == Usage:* && -z $err ]]; ok $opt
done
for opt in -v --verbose; do
    run $opt a.zsh
    [[ $ret -eq 0 && $out == *'1st pass'*'2nd pass'*'analysis pass'*'3rd pass'* ]]; ok $opt
done
run --cignore='\#*first*' --scomm a.zsh
[[ $ret -eq 0 && $(<zsdoc/a.zsh.adoc) != *first* && $(<zsdoc/a.zsh.adoc) == *second* ]]; ok '--cignore=PATTERN'
run -q -- a.zsh
[[ $ret -eq 0 && -z $err ]]; ok '-- ends the options'
run a.zsh
[[ $ret -eq 0 && -z $err && $out == $'==> created zsdoc/a.zsh.adoc\n==> created zsdoc/zsdoc.adoc' ]]; ok 'one line for each document, no color in a file'
for opt in -q --quiet; do
    run $opt a.zsh
    [[ $ret -eq 0 && -z $out$err && -s zsdoc/a.zsh.adoc ]]; ok $opt
done
for opt file in --html html/a.zsh.html --man man/a.zsh.1 --pdf zsdoc.pdf; do
    ZSD_ASCIIDOCTOR=/none ZSD_ASCIIDOCTOR_PDF=/none run $opt a.zsh
    [[ $ret -eq 1 && $err == *'Cannot find the program /none'* && ! -e zsdoc ]]; ok "$opt without its program"
    (( ${+commands[asciidoctor-pdf]} )) || continue
    run -q $opt a.zsh
    [[ $ret -eq 0 && -s zsdoc/$file ]]; ok $opt
done
run --help
for opt in ${(M)${=out}:#--[a-z]##}; do
    # an old option without effect
    [[ $opt == --bash || $(<$here/../share/_zsd) == *${opt}[=\[,\}]* ]]; ok "the completion has $opt"
done
run -q $here/fallback.bash
[[ $ret -eq 0 && -z $out && $err == *'fallback.bash does not parse as zsh'* ]]; ok 'a file that does not parse gives a warning'
run
[[ $ret -eq 1 && -z $out && -n $err ]]; ok 'no file is an error on stderr'
run dir
[[ $ret -eq 1 && $err == *'dir is a directory'* ]]; ok 'a directory is named as such'

(( bad )) && exit 1
print -r -- "cli: ok - $n cases"

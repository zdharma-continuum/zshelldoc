#!/usr/bin/env zsh
#
# cli.zsh - options, messages and exit status of zsd
#
# usage: zsh -f test/cli.zsh

emulate -R zsh

typeset -g here=${0:A:h} tmp out err
typeset -gi bad=0 n=0 ret
tmp=$(mktemp -d ${TMPDIR:-/tmp}/cli.XXXXXX) || exit 2
trap '[[ -d $tmp && $tmp == */cli.* ]] && rm -rf -- $tmp' EXIT
mkdir $tmp/dir && cd $tmp || exit 2
print '# first\n# second\nf() { : }' > a.zsh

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
run --cignore='\#*first' --scomm a.zsh
[[ $ret -eq 0 && $(<zsdoc/a.zsh.adoc) != *first* && $(<zsdoc/a.zsh.adoc) == *second* ]]; ok '--cignore=PATTERN'
run -q -- a.zsh
[[ $ret -eq 0 && -z $err ]]; ok '-- ends the options'
run a.zsh
[[ $ret -eq 0 && -z $err && $out == $'==> created zsdoc/a.zsh.adoc\n==> created zsdoc/zsdoc.adoc' ]]; ok 'one line for each document, no color in a file'
run -q a.zsh
[[ $ret -eq 0 && -z $out$err ]]; ok '-q prints nothing'
run -q $here/fallback.bash
[[ $ret -eq 0 && -z $out && $err == *'fallback.bash does not parse as zsh'* ]]; ok 'a file that does not parse gives a warning'
run
[[ $ret -eq 1 && -z $out && -n $err ]]; ok 'no file is an error on stderr'
run dir
[[ $ret -eq 1 && $err == *'dir is a directory'* ]]; ok 'a directory is named as such'

(( bad )) && exit 1
print -r -- "cli: ok - $n cases"

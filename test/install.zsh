#!/usr/bin/env zsh
#
# install.zsh - zsd finds its programs, files and version in any bindir and datadir, also through a symlink
#
# usage: zsh -f test/install.zsh

emulate -R zsh

typeset -g here=${0:A:h} tmp prog config out
typeset -gi bad=0
tmp=$(mktemp -d ${TMPDIR:-/tmp}/install.XXXXXX) || exit 2
trap '[[ -d $tmp && $tmp == */install.* ]] && rm -rf -- $tmp' EXIT
tmp=${tmp:A}
# the config of the user comes first
unset ZSD_CONFIG
export XDG_CONFIG_HOME=$tmp
make -C $here/.. install bindir=$tmp/programs datadir=$tmp/files >/dev/null || exit 2
mkdir $tmp/links && cd $tmp || exit 2
ln -s $tmp/programs/zsd links/installed
ln -s ${here:h}/zsd links/repo
print 'f() { : }' > in.zsh
for prog config in \
    programs/zsd files/zshelldoc/zsd.config \
    links/installed files/zshelldoc/zsd.config \
    links/repo ${here:h}/zsd.config
do
    rm -rf zsdoc
    out=$($prog -v in.zsh 2>&1)
    [[ -f zsdoc/in.zsh.adoc ]] || { print -r -- "FAIL  no document: $prog: $out"; (( bad++ )) }
    [[ ${${(M)${(f)out}:#Reading configuration from: *}#*: } -ef $config ]] || { print -r -- "FAIL  config not read: $prog"; (( bad++ )) }
    out=$($prog --version 2>&1)
    [[ $out == "zsd $(<$here/../VERSION)" ]] || { print -r -- "FAIL  --version: $prog: $out"; (( bad++ )) }
done
(( bad )) && exit 1
print -r -- "install: ok - 3 ways to start zsd"

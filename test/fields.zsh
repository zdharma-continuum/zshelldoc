# Input of the field rows test (Arguments, Return, Options). Never executed: parsed only.
# The golden output is in fields/.
typeset -gA GLOB
setopt extendedglob
print "$1" "$@"

# Reads, names and defaults.
#
# $1 - the url
# $2 - mode, one of
#      a, b or c
# $4 - never read
# $REPLY - the result
# Returns 0 on success
a_names() {
    local url="$1" mode=${2:-fast} n=$3
    print ${5:-} ${6-x} ${6:-y} : ${(P)7::=val}
}
# $1, ... - list of things
a_list() { local -a all=( "$@" ); print $# $*; }
a_shift() { [[ $1 = -* ]] && { local opt=$1; shift; }; print $1 "$@"; }
a_opts() { zparseopts -D -E -a opts f -command {a,-all}=all ${(s::):-RT}; local file=$1; }
a_set() { set -- "${@:#--}"; print $1; set --; eval "$code"; }
a_eval() { eval "$1"; }
a_gen() { eval "${(q)func}() { print \$1 }"; }
a_scope() { () { print $1 $2 } "$3"; print $4; a_inner() { print $2 }; }
a_quote() { print '$1' "\$2" "a 'b $3' c" "$(print '$4' "$5")"; cat <<EOT
here $6
EOT
}
a_loop() { for x; do print $x; done; }

r_lit() { [[ -n $1 ]] && return 0 || return 1 }
r_bare() { foo && return; bar || return; baz; return }
r_var() { local ret=0; foo || ret=1; return $ret }
r_hold() { foo; local rc="$?"; return $rc }
r_expr() { return $(( 1 - x )) }
r_out() { print -r -- hi }
r_err() { print -u2 x; echo y >&2; printf z > /dev/null; local V; print -v V x }
r_dynopt() { print -r $opt -- msg }
r_via() { r_out }
r_unk() { command mkdir x; $cmd; git status; cd /; eval "$x"; source f; print -u $fd x }
r_unkvia() { r_unk }
r_reply() { REPLY=x; reply=( a b ) }
r_leftset() { r_reply }
r_leftsub() { ( r_reply ); r_reply | cat > /dev/null }
r_names() {
    G1=1; G2=( a b ); GLOB[x]=y; G4+=z
    (( n = 1 )); : ${D:=d}
    for i in a b; do :; done
    typeset -g TG=1; integer I=5
    FOO=bar cmd
}
r_loc() { local a; a=1; if x; then local b; fi; b=2 }
r_ind() { local v=$2 w="${3:-DEF}"; : ${(P)1::=x} ${(P)v::=y} ${(PA)w::=a b} }
# Does things.
#
# $REPLY - the result
#      continued here
r_doc() { REPLY=1 }
r_always() { { return 1 } always { print x } }
if [[ -n $x ]]; then
    r_multi() { local m1=1; return 1 }
else
    r_multi() { m1=2; print x }
fi

o_emulate() {
    builtin emulate -LR zsh ${=${options[xtrace]:#off}:+-o xtrace}
    setopt extendedglob warncreateglobal typesetsilent
}
o_set() { set -o extendedglob +o glob; setopt -x; unsetopt nullglob }
o_unknown() { setopt "$k" nosuchoption; setopt -m "hist*" }
o_cond() { (( x )) && setopt localoptions extendedglob; if x; then unsetopt glob; fi }
o_noscope() { emulate -R sh }
o_ksh() { emulate ksh }
o_blocks() { () { emulate -L zsh; setopt nullglob }; ( setopt rcquotes ); local x=$(unsetopt glob) }
o_temp() { emulate zsh -o nullglob -c "setopt x" }
o_none() { [[ -o extendedglob ]]; print $options[xtrace]; set -- a b }
o_eval() { eval 'setopt extendedglob'; eval "function $name { setopt nullglob }" }

# $1 - the file
# $1, $2 - both
a_branches() { if x; then local file=$1; else local dir=$1; fi; local n=${#2}; }
a_later() { zparseopts -D v=o; print $1 }
r_quoted() { \local q=1; q=2; "return" 3 }
r_values() { local ret=0; ( ret=5 ); return $ret }
r_append() { print a &>> $1 }
r_restored() { local REPLY; r_doc }
r_branch() { [[ -n $1 ]] && if x; then return 1; else return 2; fi; : }
o_cluster() { set -euo pipefail }
o_quoted() { \setopt nullglob; 'builtin' 'emulate' -L zsh -o nolocaloptions }
o_fork() { { setopt nullglob } & setopt rcquotes | cat }
o_guess() { setopt ${opt:#no*:+nullglob} }
o_order() { case $1 in (init|select) ;; esac; emulate -L zsh }

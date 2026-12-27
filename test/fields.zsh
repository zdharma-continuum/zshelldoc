# Input of the field rows test (Arguments, Return, Options). Never run: parsed only.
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

r_exit() { local rc=1; [[ -n $1 ]] || return; ( exit 3 ); foo || rc=4; exit $rc }
r_mayexit() { () { exit 2 }; [[ -n $1 ]] && return 0; [[ -n $2 ]] && return 5 }
r_exported() { typeset -x E1=1; integer -x E2; local -x E3=1; typeset +g -x E4=1; local E5; typeset -gx E5=1 }
r_argv() { argv=( a b ); argv[1]=x; umask 077; compadd x }
a_literal() { eval 'print $2 "$3"' "'\$4'"; eval 'x=1; h() { print $5 }' }
a_genargs() { eval "$1() { print \"\$2\"; return $1 }" }
# $1, the file to copy - must exist
a_prose() { print $1 }
o_twice() { setopt $opts[1]; print; setopt $opts[1] }

# A guard stands below this comment. Splits at \n, \c stays.
(( ${+functions[c_guard]} )) ||
c_guard() { :; }
() {
    # Inside an anonymous function.
    c_anon() { :; }
}
# The name is quoted.
"c_quoted"() { local -a x=(); export C1=1; c_nested() { :; } }
c_subshell() ( export C2=1 )
c_reads() { print $C1 ${C2:-0}; }
add-zsh-hook -Uz precmd c_reads
add-zsh-hook chpwd c_reads

a_arms() { case $1 in (add) shift; print "$@" ;; (del) print $2 $3 ;; esac; print $4 }
a_subshell() { ( shift; print $1 ); print $2 }
if [[ -n $x ]]; then
    a_multi() { shift; print $1 }
else
    a_multi() { local file=$1 }
fi
r_check() { [[ -f $1 ]] || ret=1 }
r_callee() { local ret=0; r_check; return $ret }
r_caller() { foo || rc=1; return $rc }
r_for() { for (( ;; k++ )); do sleep 1; done }
r_list() { typeset -f showf; typeset -p V; V=5; typeset -gT TP tp : }
o_anon() { emulate -L zsh; () { setopt nullglob } }
o_assoc() { options[nullglob]=on }
# ------------------ #
# Title in a box.    #
# ------------------ #
c_box() { :; }
# ------
c_rule() { :; }
s_heredoc() {
    cat <<'END' > setup
autoload -Uz compinit
export NOT_EXPORTED="it's text"
add-zsh-hook precmd s_heredoc
END
    export S_REAL=1
}
'builtin' 'local' '-a' 'quoted_opts'
quoted_opts=( a )

# What stands behind "||", "|" or in another arm does not see the shift.
a_orelse() { [[ -n $2 ]] && shift || print "only $1" }
a_fork() { { shift } 2>/dev/null | cat; print $1 }
a_fall() { case $1 in (-q) shift ;| (-v) : ;; (*) print $3 ;; esac }
a_always() { { [[ -n $2 ]] || return 1; shift } always { print $1 } }
a_parens() { case $1 in ((-q|--quiet)) { shift } ;; esac; print $1 }
a_setflag() { set -e -- "${@:2}"; print $1 }
a_loopset() { while [[ -n $1 ]]; do argv[1]=(); done }
a_caret() { print $^argv.txt ${5:-"}"} }
a_count() { print ${#@:#-*} }

r_alwaysret() { { true } always { return 3 } }
r_fd() { { print -u3 x } 3>&1 }
r_store() { set -A R1 a b; read -rAd: R2; (( R3 = 1.5 )) }
r_named() { typeset -g $1=$2 }
r_maybelocal() { if x; then local rv=1; fi; return $rv }
o_whole() { options=( nullglob on ) }
o_early() { setopt nullglob; [[ -n $1 ]] || return 0; setopt localoptions }

# The comment is about the first function of a line.
c_first() { :; }; c_second() { :; }
C9=1 # a comment behind code

c_behind() { :; }
# ___name starts with three underscores.
c_underscores() { :; }

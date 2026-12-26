# Input of the call detection test. Never run: parsed only.
# The golden output is in calls/.
# the command keeps this comment from becoming the header of h1
:

h1() { : }
h2() { : }
h3() { : }
h4() { : }
h5() { : }
+h-plus() { : }
@h-at() { : }
:h-colon() { : }
.h::dot() { : }
-h_dash() { : }
∞h-inf() { : }
→h-arrow() { : }

t-order() {
    h3; h1
    h3
    h2
}
t-chains() {
    h1 && h2 || h3 | h4 |& h5
}
t-groups() {
    { h1 }
    ( h2 )
    { h3 } always { h4 }
}
t-control() {
    if h1; then h2; elif h3; then h4; else h5; fi
    while ! h1; do h2; done
    for x in a; do h3; done
    repeat 2 h4
    case x in
        (a) h5 ;;
        b) +h-plus ;;
    esac
}
t-altsyntax() {
    if [[ -n $1 ]] { h1 } else { h2 }
    for x ( a b ) h3
    for x ( a b ) { h4 }
    while (( 0 )) { h5 }
}
t-subst() {
    local a=$(h1) b="x $(h2 "$(h3)") y" c=`h4`
    print <(h5) >(+h-plus) =(@h-at)
    : $(( 1 + $(:h-colon) )) ${x:-$(.h::dot)}
}
t-precommand() {
    noglob h1 *
    nocorrect h2
    - h3
    exec h4
}
t-bypass() {
    command h1
    builtin h2
    command -v h3
}
t-eval() {
    eval "h1 a; h2"
    eval h3 b
    builtin eval 'h4 c'
    eval "$x"
    eval "print $(h5)"
}
t-quoted() {
    "h1" a
    \h2 b
    'h3' c
}
t-prefix() {
    X=1 h1
    X=1 Y=2 noglob h2
    >/dev/null h3
}
t-not-calls() {
    local -a arr
    arr=( h1 h2 )
    arr=(
        h1
        h2
    )
    [[ h1 = h2 ||
       h3 = h4 ]]
    print h1 "h2" 'h3'
    : ${h4} $h5
    typeset h1
    for h2 in h3; do :; done
    case h4 in
        h5)
            : ;;
        (h1|h2)
            : ;;
    esac
    trap 'h1' INT
    zle -N w h2
    print "
h3 in a string"
    cat <<EOF
h4 in a here-document
EOF
    # h5 in a comment
    functions[h1]="h2"
    (( h3 ))
}
t-heredoc-subst() {
    cat <<EOF
text $(h1) and `h2`
EOF
    cat <<'EOF'
raw $(h3)
EOF
}
t-nested() {
    inner1() { h1 }
    inner1
    h2
    () { h3 }
    function inner2 { h4 }
    inner2
}
t-self() {
    (( $1 )) && t-self 0
    h1
}
t-special-names() {
    +h-plus; @h-at; :h-colon; .h::dot; -h_dash; ∞h-inf; →h-arrow
}
t-empty-array() {
    h1
    local -A A=() B=()
    h2
    { : }
    h3
}
t-eval-def() {
    eval "function gen_$1 { h1; }"
    eval "gen2() { h2 }"
}
t-case-glob() {
    case $1 in
        ((#i)*.zip) h1 ;;
        (#i)*.rar) h2 ;;
    esac
}
t-multiline-subst() {
    local x="$( h1 a | \
         h2 b )"
    print ${$(h3
        ):-x}
}
t-comment-in-subst() {
    local x=$(h1 # it's a comment ) with a paren
        h2)
    h3
}
t-proc-redirect() {
    print x 2> >(h1 >&2) < <(h2)
}
t-arith-ternary() {
    local n=$(( ($1 + 1) ? (
        2 ) : 3 ))
    h1
}
t-math-with-subst() {
    : $(( $(h1) + 1 )) $[ $(h2) ]
}
t-time-coproc() {
    time h1
    coproc h2
    ! h3
}
t-always-anon() {
    { h1 } always { h2 }
    () { h3 } a b
    function { h4 }
}
t-continuation() {
    h1 a \
        h2 b
    [[ -n $1 ]] && \
        h3
}
t-dynamic() {
    local f=h1
    $f
    "$f" x
    ${f}
}

t-nested-quotes() {
    print "${x:-"it's $(h1)"}"
    cat <<END
an odd " quote and it's $(h2), <(h3)
END
}
t-case-subshell() {
    case $1 in
        a) ( h1; h2 ) ;;
        "b)"*) if ( h3 ); then h4; fi ;;
    esac
}
t-eval-anon() {
    eval "() { h1 }"
}

h1 top
() { h2 }

t-case-negated-subshell() {
    case $1 in
        a) ! ( h1; h2 ) ;;
        (#i)b*) h3 "x
y" ;;
    esac
}
t-precommand-redirect() {
    exec 3>"$x"
    noglob >$x h1
}
t-subst-subshell() {
    local x=$((h1 "$(h2 a b)") 2>&1)
    h3
}
t-comments-in-subst() {
    local x=$(
        # 1) it's the first step
        for i in a; do h1; done # all of "them
        h2 | # ( a )* ; b
            h3
    )
    h4
}
t-heredoc-fd() {
    cat 3<<EOF <&3
h1 and it's text
EOF
    h2
}
t-arith-in-subst() {
    print "$(h1 $(( $(date +%s) - 1 )))" $(( h2 - (3 < 4) ))
}
t-function-in-string() {
    case $1 in
        "function "*) h1 ;;
    esac
}
t-assign-process-subst() {
    local x==(h1)
}
t-eval-dashes() {
    eval -- "h1; h2"
}
t-eval-assign() {
    eval "$1=\$2"; eval "${x}[2]+=y"; eval "$1 a"
}
function {t-brace-a,t-brace-b}() {
    h1
}
always() { h1 }
# a computed name with many matches is a reference to the functions without a caller
m-many-01() { : }
m-many-02() { : }
m-many-03() { : }
m-many-04() { : }
m-many-05() { : }
m-many-06() { : }
m-many-07() { : }
m-many-08() { : }
m-many-09() { : }
m-many-10() { : }
m-many-11() { : }
m-many-12() { : }
m-many-13() { : }
t-many() {
    "m-many-${1}"
    m-many-01
}
# the text of this eval does not parse: the pattern holds a lone quote
t-eval-unread() {
    IFS=x eval "h1 ${1//[\"]/y}"
}

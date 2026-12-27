# ------------------------------------------------------------------
# Word scanner test
# ------------------------------------------------------------------
# Input for Uses, Exports, Environment and Hook. Never run: parsed only.
# The golden output is in scan/.
#
# synopsis {{{scan.zsh}}}

export S_BODY=1
s_files=(
    {README,CHANGES}.md
    eval
    source
)
s_case() {
    case $1 in
        -e) export S_ARM=1 ;;
        ({|function) eval "$2" ;;
        ((#i)-r) read -r REPLY ;;
    esac
    [[ $1 == function ]] && return
    print "a string \
in two lines"
    export S_LAST=1
}
s_outer() {
    s_inner() { export S_INNER=1; eval "$1" }
    function { setopt nullglob }
    print $S_BODY
}
s_reads() {
    cat <<EOF
$S_ARM
EOF
    print '$S_LAST' $S_INNER
}
s_empty() {}
s_words() {
    local text=$(
        for text in a b; do print $text; done # it's in both lines
    ) list=(# it's no glob flag
        a b
    )
    case $1 {
        (start) export S_WORD=$text ;;
        (stop) (cd /; eval "$2") ;;
    }
}
s_text() {
    cat <<EOF
it's '$S_WORD'
EOF
}
s_shell/env() { export S_SLASH=1 }
s_slash() { local s_shell=1; print $s_shell $S_SLASH }
add-zsh-hook precmd s_reads
add-zsh-hook chpwd s_elsewhere

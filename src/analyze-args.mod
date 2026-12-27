# This file is double-licensed under GPLv3 and MIT (see LICENSE file)
#
# Arguments field of zsd-analyze: the positional parameters that an entity reads in its
# own scope, in token order, merged with the "$N - text" lines of its header comment.
# The scan hook collects the parameters that script bodies declare. The emit hook walks
# the entity, writes the rows and the signature and takes the comment lines it used.
#
# ZSD_AN_ARGS_F, the facts of the entity in work. P = a number, "@", "*" or "#" (count):
#   [bef/P]       1: P is read where the argument list can be unchanged
#   [aft/P]       the first change that a read of P can follow, as the row shows it
#   [name/P]      parameters that take P in an assignment, each followed by NUL
#   [nameaft/P]   1: the first of them is assigned after the change
#   [nameword/P]  the word assigned to the first of them when it is not the whole list
#   [def/P]       default words, each followed by NUL        [sdef/P]     1: one stands before any change
#   [pasg/P]      1: P names a parameter that the entity assigns
#   [doc/P]       text of the header comment for P
#   [loop]        1: a loop body shifts the arguments
#   [opts]        option names of zparseopts, each followed by NUL
#   [eval]        1: eval runs run-time text that sees the arguments
#   [unk]         names of "shift NAME" with no declaration in reach, each followed by NUL
#
# ZSD_AN_ARGS_S, the changes on the way to the line in work: [chg] a shift, set, argv= or
# zparseopts -D, [nchg] the first N= before it, [pch/N] that N=. The value is "=" and the
# change when it always runs before the line, "?" and the change when it runs on some ways
#
# b* arrays, one element per open block: kind (if case arm loop subsh group cgroup, the last
# one runs on a condition), depth, state at its start, joined states at the ends of its
# branches ("-" none, else "+" and the state), 1 when one of the branches always runs,
# joined states at the ";|" of its arms, joined states at the returns inside, "+" and the state
# after the block before "always", the state when the block does not run

typeset -gA ZSD_AN_ARGS_SEP ZSD_AN_ARGS_DECL ZSD_AN_ARGS_BODY ZSD_AN_ARGS_F ZSD_AN_ARGS_S
typeset -ga ZSD_AN_ARGS_RP ZSD_AN_ARGS_RT ZSD_AN_ARGS_RF ZSD_AN_ARGS_RD
typeset -g ZSD_AN_ARGS_HINT ZSD_AN_ARGS_REF ZSD_AN_ARGS_REDIR ZSD_AN_ARGS_FORK

# a word after one of these is in command position
ZSD_AN_ARGS_SEP=( ';' 1 '&&' 1 '||' 1 '|' 1 '|&' 1 '&' 1 '&|' 1 '&!' 1 '(' 1 ')' 1 '{' 1 '}' 1
    ';;' 1 ';&' 1 ';|' 1 then 1 do 1 else 1 elif 1 if 1 while 1 until 1 '!' 1 time 1
    coproc 1 always 1 )
# commands whose words can be assignments
ZSD_AN_ARGS_DECL=( local 1 typeset 1 declare 1 readonly 1 private 1 export 1 integer 1 float 1 )
# for $~NAME, where a backslash before "$" or "{" stays a backslash: brackets instead.
# HINT matches all lines with a read, a change or an eval, REF all words with a read
ZSD_AN_ARGS_HINT='*([$]|shift|set|zparseopts|getopts|eval|for|select|argv|ARGC|return|exit|[0-9](+|)=)*'
ZSD_AN_ARGS_REF='*[$]([0-9@*#=~^+]|argv|ARGC|[{]([(][^)]#[)]|)[#+^=~]#([0-9@*}]|argv|ARGC))*'
ZSD_AN_ARGS_REDIR='(|[0-9]##|[{][[:IDENT:]]##[}])([<>]|[&]>)[<>&|!-]#'
# what follows a command that runs in another shell
ZSD_AN_ARGS_FORK='([|]|[|][&]|[&]|[&]!|[&][|])'

# REPLY = $1 with the text that the shell does not expand replaced byte for byte:
# single-quoted and $'...' text by \x01, a backslash and its character and "$$" by \x02,
# a comment in $( ) by \x01. Quote rules of zsh's lexer: inside "..." and inside a ${...}
# opened there, "'" is a plain character; $( ) and `...` start a new quote state.
# shortcut: the code inside $( ) is flat text, so the "$1" of a function defined there and
# of a quoted here-document there count as reads, walk that code with its own scopes when
# a file needs it
zsd-an-args-mask() {
    REPLY=$1
    [[ $1 == *([\'\\]|'$$'|'$('*'#'|\"*[{}])* ]] || return 0
    setopt local_options no_multibyte
    local t=$1 c n s out= run
    integer i=1 len=${#1}
    # states: U plain, D "...", S '...', A $'...', P $( ), B `...`, XU and XD ${...} opened
    # in plain text and in "..."; pc counts the open parens or braces of a state
    local -a st pc
    st=( U ) pc=( 0 )
    while (( i <= len )); do
        c=$t[i] s=$st[-1]
        case $s in
            (S)
                if [[ $c == \' ]]; then
                    st[-1]=() pc[-1]=() out+=$c
                else
                    out+=$'\x01'
                fi
                (( i++ ))
                continue
                ;;
            (A)
                if [[ $c == \\ ]]; then
                    out+=$'\x01\x01'
                    (( i += 2 ))
                    continue
                elif [[ $c == \' ]]; then
                    st[-1]=() pc[-1]=() out+=$c
                else
                    out+=$'\x01'
                fi
                (( i++ ))
                continue
                ;;
        esac
        n=$t[i+1]
        if [[ $c$n == '\$' ]] && (( ${st[(I)B]} )); then
            # inside `...` zsh takes this backslash away before it reads the command
            out+=$'\x02'
            (( i++ ))
            continue
        elif [[ $c == \\ || $c$n == '$$' ]]; then
            out+=$'\x02\x02'
            (( i += 2 ))
            continue
        fi
        if [[ $c$n == '${' && $t[i+2] == '(' ]]; then
            # the flags stay as they are: a quote or a brace in them is a delimiter
            run=${${t[i+2,-1]}%%\)*}
            if (( ${#run} < len - i - 1 )); then
                [[ $s == (D|XD) ]] && st+=( XD ) || st+=( XU )
                pc+=( 0 )
                out+=$t[i,i+${#run}+2]
                (( i += ${#run} + 3 ))
                continue
            fi
        fi
        case $s in
            (D|XD)
                if [[ $c == \" ]]; then
                    if [[ $s == D ]]; then
                        st[-1]=() pc[-1]=()
                    else
                        st+=( D ) pc+=( 0 )
                    fi
                elif [[ $c$n == '$(' || $c$n == '${' ]]; then
                    [[ $n == '(' ]] && st+=( P ) || st+=( XD )
                    pc+=( 0 )
                    out+=$c$n
                    (( i += 2 ))
                    continue
                elif [[ $c == '`' ]]; then
                    st+=( B ) pc+=( 0 )
                elif [[ $s == D && $c == [{}] ]]; then
                    # no brace of the expansion around it: ${5:-"}"}
                    out+=$'\x02'
                    (( i++ ))
                    continue
                elif [[ $s == XD && $c == '{' ]]; then
                    (( pc[-1]++ ))
                elif [[ $s == XD && $c == '}' ]]; then
                    if (( pc[-1] )); then
                        (( pc[-1]-- ))
                    else
                        st[-1]=() pc[-1]=()
                    fi
                fi
                ;;
            (*)
                if [[ $c == \' ]]; then
                    st+=( S ) pc+=( 0 )
                elif [[ $c == \" ]]; then
                    st+=( D ) pc+=( 0 )
                elif [[ $c$n == "\$'" || $c$n == '$(' || $c$n == '${' ]]; then
                    case $n in
                        (\') st+=( A ) ;;
                        ('(') st+=( P ) ;;
                        (*) st+=( XU ) ;;
                    esac
                    pc+=( 0 )
                    out+=$c$n
                    (( i += 2 ))
                    continue
                elif [[ $c == '`' ]]; then
                    if [[ $s == B ]]; then
                        st[-1]=() pc[-1]=()
                    else
                        st+=( B ) pc+=( 0 )
                    fi
                elif [[ $s$c == (P\(|XU\{) ]]; then
                    (( pc[-1]++ ))
                elif [[ $s$c == (P\)|XU\}) ]]; then
                    if (( pc[-1] )); then
                        (( pc[-1]-- ))
                    else
                        st[-1]=() pc[-1]=()
                    fi
                elif [[ $s$c == 'P#' && $pc[-1] -eq 0 && $t[i-1] == [[:space:]\;] ]]; then
                    run=${${t[i,-1]}%%$'\n'*}
                    out+=${run//?/$'\x01'}
                    (( i += ${#run} ))
                    continue
                fi
                ;;
        esac
        out+=$c
        (( i++ ))
    done
    REPLY=$out
}

# The positional parameters that the word $1 expands, one element per expansion:
#   ZSD_AN_ARGS_RP  a number, "@", "*" or "#" (the count)
#   ZSD_AN_ARGS_RT  the expansion as written
#   ZSD_AN_ARGS_RF  plain ($1, ${1}, $@, ${@}), default (${1:-word}, ${1-word}, ${1:=word},
#                   ${1=word}), passign (${(P)1::=word}, ${(P)1=word}), part (the result is
#                   not the argument: ${#1}, ${+1}, ${1:+word}, ${(P)1}, ${1[2]}) or other
#   ZSD_AN_ARGS_RD  the default word
# zsh reads $10 as the tenth parameter and $#1 as the length of $1; $#name is no read
zsd-an-args-refs() {
    setopt local_options no_multibyte
    local orig=$1 rest c h flags pre name tail form word
    integer off=0 p e d k rl ol
    local -a match mbegin mend
    local REPLY
    ZSD_AN_ARGS_RP=() ZSD_AN_ARGS_RT=() ZSD_AN_ARGS_RF=() ZSD_AN_ARGS_RD=()
    zsd-an-args-mask "$1"
    rest=$REPLY
    while [[ $rest == (#b)([^\$]#)\$(*) ]]; do
        (( off += ${#match[1]} + 1 ))
        rest=$match[2] p=$off name= form=other word= e=0
        case $rest in
            ((#b)([=~^+]#)([0-9]##|[@*])(\[[^\]]#\]|)*)
                # $=1, $~1, $^@ and $+1 expand the parameter as well
                [[ $match[2] == <-> ]] && match[3]=
                name=$match[2] e=$(( ${#match[1]} + ${#match[2]} + ${#match[3]} ))
                [[ -z $match[1]$match[3] ]] && form=plain
                [[ $match[1] == *+* ]] && form=part
                ;;
            ((#b)\#([0-9]##)*)
                name=$match[1] e=$(( 1 + ${#match[1]} )) form=part
                ;;
            (\#[@*]*|\#argv([^[:IDENT:]]*|))
                name='#'
                ;;
            (\#[[:alpha:]_\{]*)
                ;;
            (\#*)
                name='#'
                ;;
            ((#b)([=~^+]#)(argv|ARGC)(\[[^\]]#\]|)([^[:IDENT:]]*|))
                name=$match[2] e=$(( ${#match[1]} + ${#match[2]} + ${#match[3]} ))
                [[ $name == argv && -z $match[1]$match[3] ]] && form=plain
                [[ $match[1] == *+* ]] && form=part
                ;;
            (\{*)
                # the matching brace: the lexer counts plain braces as well
                d=0 rl=${#rest}
                for (( k = 1; k <= rl; k++ )); do
                    c=$rest[k]
                    if [[ $c == '{' ]]; then
                        (( d++ ))
                    elif [[ $c == '}' ]] && (( --d == 0 )); then
                        e=$k
                        break
                    fi
                done
                (( e )) || continue
                h=$rest[2,e-1] flags= pre= tail=
                [[ $h == \(*\)* ]] && flags=${h%%\)*} h=${h#*\)}
                [[ $h == (#b)([\#+^=~]##)(*) ]] && pre=$match[1] h=$match[2]
                if [[ $h == (#b)([0-9]##|[@*])(*) ]]; then
                    name=$match[1] tail=$match[2]
                elif [[ $h == (#b)(argv|ARGC)(*) && $match[2] != [[:IDENT:]]* ]]; then
                    name=$match[1] tail=$match[2]
                elif [[ $pre == *\# && -z $h ]]; then
                    name='#'
                fi
                # "${#@:#-*}" and "${#argv[1]}" look at the arguments
                if [[ $pre == *\# && $name == ([@*]|argv) && -z $tail$flags ]]; then
                    name='#'
                elif [[ $tail == (#b)(:-|-|:=|=|::=)* ]]; then
                    ol=${#match[1]}
                    if [[ $flags == *P* ]]; then
                        [[ $match[1] == *= ]] && form=passign || form=part
                    elif [[ $match[1] != ::= ]]; then
                        form=default word=$orig[p+e-${#tail}+ol,p+e-1]
                    fi
                elif [[ -z $tail$flags$pre ]]; then
                    form=plain
                elif [[ $name == <-> && ( $pre == *[\#+]* || $flags == *P* || $tail == ((:|)+|\[|:[0-9\$\( -])* ||
                    ( $flags == *M* && $tail == [\#%]* ) ) ]]; then
                    # length, set test, other value, indirect value, matched part, element, substring
                    form=part
                fi
                ;;
        esac
        [[ $name == argv ]] && name=@
        [[ $name == ARGC ]] && name='#'
        [[ -n $name ]] || continue
        ZSD_AN_ARGS_RP+=( $name ) ZSD_AN_ARGS_RT+=( "$orig[p,p+e]" )
        ZSD_AN_ARGS_RF+=( $form ) ZSD_AN_ARGS_RD+=( "$word" )
    done
}

# Record a read of the parameter $1 ($2 = form, $3 = default word). REPLY = its key.
# Status 0: the list can be unchanged, 1: after a change, 2: $0, never an argument.
# N=value replaces only $N, so it marks $N and the list, not the other numbers
zsd-an-args-read() {
    local p=$1 mark
    if [[ $p == <-> ]]; then
        p=$(( 10#$p ))
        (( p )) || return 2
        mark=${ZSD_AN_ARGS_S[pch/$p]}
    elif [[ $p != '#' ]]; then
        mark=${ZSD_AN_ARGS_S[nchg]}
    fi
    # a sure N= counts, a possible one only without another change
    [[ $mark == \=* ]] || mark=${ZSD_AN_ARGS_S[chg]:-$mark}
    REPLY=$p
    if [[ $2 == passign ]]; then
        ZSD_AN_ARGS_F[pasg/$p]=1
    elif [[ $2 == default && $p == <-> ]]; then
        [[ $'\0'${ZSD_AN_ARGS_F[def/$p]} == *$'\0'"$3"$'\0'* ]] || ZSD_AN_ARGS_F[def/$p]+=$3$'\0'
        [[ $mark == \=* ]] || ZSD_AN_ARGS_F[sdef/$p]=1
    fi
    [[ -n $mark ]] && : ${ZSD_AN_ARGS_F[aft/$p]:=${mark[2,-1]}}
    [[ $mark == \=* ]] && return 1
    ZSD_AN_ARGS_F[bef/$p]=1
}

zsd-an-args-save() {
    REPLY=${(pj:\0:)${(@kv)ZSD_AN_ARGS_S}}
}

zsd-an-args-load() {
    ZSD_AN_ARGS_S=( ${(ps:\0:)1} )
}

# Two ways meet: the running one and the one with the saved state $1
zsd-an-args-join() {
    local k
    local -A o
    o=( ${(ps:\0:)1} )
    for k in ${(ku)ZSD_AN_ARGS_S} ${(k)o}; do
        [[ ${ZSD_AN_ARGS_S[$k]} == \=* && ${o[$k]} == \=* ]] ||
            ZSD_AN_ARGS_S[$k]="?${${ZSD_AN_ARGS_S[$k]:-${o[$k]}}[2,-1]}"
    done
}

# REPLY = the join of $1 and $2, each "-" (no way) or "+" and a state. Changes the state
zsd-an-args-or() {
    if [[ $1 == - || $2 == - || $1 == "$2" ]]; then
        REPLY=${${1:#-}:-$2}
        return
    fi
    zsd-an-args-load "${1[2,-1]}"
    zsd-an-args-join "${2[2,-1]}"
    zsd-an-args-save
    REPLY=+$REPLY
}

# A command of the line ends before the separator $1, "" at the line end. ran = the state before
# it. on, off, miss = the states when the list up to it is true, false, or its shift fails
zsd-an-args-end() {
    local now
    integer j
    if [[ $1 == $~ZSD_AN_ARGS_FORK ]]; then
        # another shell ran it
        zsd-an-args-load "$ran"
        return
    fi
    zsd-an-args-save
    now=+$REPLY
    if [[ $cmd == (return|exit) ]]; then
        now=-
        for (( j = ${#br}; j >= 1; j-- )); do
            [[ $bk[j] == subsh ]] && break
            zsd-an-args-or "$br[j]" "+$ran"
            br[j]=$REPLY
        done
    fi
    # "shift && a || b": b also runs when the shift fails
    [[ $op == '&&' ]] || miss=-
    if [[ $now != - && $now != "+$ran" ]]; then
        zsd-an-args-or "$miss" "+$ran"
        miss=$REPLY
        [[ $op == '&&' ]] || off=-
    elif [[ $op == '&&' ]]; then
        zsd-an-args-or "$off" "$now"
        off=$REPLY
    else
        off=$now
    fi
    if [[ $op == '||' ]]; then
        zsd-an-args-or "$on" "$now"
        on=$REPLY
    else
        on=$now
    fi
    op=$1
    case $op in
        ('&&') REPLY=$on ;;
        ('||') zsd-an-args-or "$off" "$miss" ;;
        (*) zsd-an-args-or "$on" "$off" ;;
    esac
    [[ $REPLY == - ]] && REPLY=+$ran
    zsd-an-args-load "${REPLY[2,-1]}"
    ran=${REPLY[2,-1]}
}

# Open a block of the kind $1
zsd-an-args-open() {
    zsd-an-args-save
    bk+=( $1 ) bd+=( $depth ) bs+=( "$REPLY" ) bm+=( - ) bx+=( 0 ) bt+=( - ) br+=( - ) bn+=( "$normal" )
    by+=( "${other:-+$REPLY}" )
    normal= other=
}

# A branch of the innermost block ends. The next one starts like the block
zsd-an-args-branch() {
    if (( ! dead )); then
        [[ ${bm[-1]} == - ]] || zsd-an-args-join "${bm[-1][2,-1]}"
        zsd-an-args-save
        bm[-1]=+$REPLY
    fi
    zsd-an-args-load "${bs[-1]}"
}

# The first word of the line starts a branch or ends a block. dead = 1: no way leads on
zsd-an-args-block() {
    local first=${toks[1]} fork
    integer j=2
    while [[ ${toks[j]} == $~ZSD_AN_ARGS_REDIR ]]; do (( j += 2 )); done
    fork=${(M)toks[j]:#$~ZSD_AN_ARGS_FORK}
    case $first in
        ('(')
            [[ ${bk[-1]} == (case|arm) && $n -gt 1 && $depth -eq $(( bd[-1] + 1 )) ]] || return
            if [[ ${bk[-1]} == arm ]]; then
                zsd-an-args-save
                first=$REPLY
                zsd-an-args-branch
                # ";&" goes on in this arm, ";|" in any later one
                [[ ${words[c-1]} == *$'\0;&' ]] && zsd-an-args-join "$first"
                if [[ ${words[c-1]} == *$'\0;|' ]]; then
                    zsd-an-args-or "$bt[-1]" "+$first"
                    bt[-1]=$REPLY
                    zsd-an-args-load "${bs[-1]}"
                fi
                [[ ${bt[-1]} == - ]] || zsd-an-args-join "${bt[-1][2,-1]}"
            fi
            bk[-1]=arm dead=0
            [[ ${toks[2]} == '*' ]] && bx[-1]=1
            return
            ;;
        (then)
            # after "elif" the block is open
            [[ ${bk[-1]} == if && $depth -eq ${bd[-1]} ]] || zsd-an-args-open if
            return
            ;;
        (elif|else)
            zsd-an-args-branch
            dead=0
            [[ $first == else ]] && bx[-1]=1
            return
            ;;
        (fi|esac)
            zsd-an-args-branch
            dead=0
            if [[ -n $fork ]]; then
                :
            elif [[ ${bm[-1]} == - ]]; then
                dead=${bx[-1]}
            elif (( bx[-1] )); then
                zsd-an-args-load "${bm[-1][2,-1]}"
            else
                zsd-an-args-join "${bm[-1][2,-1]}"
            fi
            ;;
        (done|'}'|')')
            # what runs in another shell or ends in a return does not reach the next line
            zsd-an-args-save
            if [[ $first == ')' || -n $fork ]]; then
                zsd-an-args-or "${by[-1]}" "+${bs[-1]}"
                dead=0
            elif [[ ${bk[-1]} == group ]]; then
                REPLY=+$REPLY
            elif (( dead )); then
                REPLY=${${by[-1]:#-}:-+${bs[-1]}}
                dead=0
            else
                zsd-an-args-or "${by[-1]}" "+$REPLY"
            fi
            zsd-an-args-load "${REPLY[2,-1]}"
            zsd-an-args-save
            if [[ ${toks[2]} == always ]]; then
                # a return inside the block goes on here as well
                normal=+$REPLY
                zsd-an-args-or "$normal" "$br[-1]"
                zsd-an-args-load "${REPLY[2,-1]}"
            elif [[ -n ${bn[-1]} && $REPLY == "${bs[-1]}" ]]; then
                # and does not reach the code after the always block
                zsd-an-args-load "${bn[-1][2,-1]}"
            fi
            ;;
        (*)
            return
            ;;
    esac
    bk[-1]=() bd[-1]=() bs[-1]=() bm[-1]=() bx[-1]=() bt[-1]=() br[-1]=() bn[-1]=() by[-1]=()
}

# reply = name and kind (a: array, s: other) of every parameter that the given logical
# lines declare. Each argument holds the words of one line, joined by NUL
zsd-an-args-decl() {
    local line w kind
    local -a toks match mbegin mend
    local -A d
    integer k skip
    for line; do
        [[ $line == *(local|typeset|declare|readonly|private|export|integer|float|'=(')* ]] || continue
        toks=( ${(ps:\0:)line} )
        kind= skip=0
        for (( k = 1; k <= ${#toks}; k++ )); do
            w=${toks[k]}
            if (( skip )); then
                [[ $w == ')' ]] && skip=0
            elif [[ $w == (#b)([[:IDENT:]]##)(+|)=\(* ]]; then
                d[$match[1]]=a
                # the words of "name=( ... )" follow
                [[ $w == *'=(' ]] && skip=1
            elif [[ -z $kind ]]; then
                (( ${+ZSD_AN_ARGS_DECL[$w]} )) && kind=s
            elif (( ${+ZSD_AN_ARGS_SEP[$w]} )); then
                kind=
            elif [[ $w == -[[:alpha:]]#[aA]* ]]; then
                kind=a
            elif [[ $w == (#b)([[:IDENT:]]##)(|=*) ]]; then
                # the lexer splits "name=()" into "name=" and "()"
                if [[ $kind == a || $match[2]${toks[k+1]} == '=()' ]]; then
                    d[$match[1]]=a
                else
                    : ${d[$match[1]]:=s}
                fi
            fi
        done
    done
    reply=( "${(@kv)d}" )
}

# Walk the own code of entity $1 in token order and fill ZSD_AN_ARGS_F. The body of an
# anonymous function is another scope; the words after its closing brace are read here
zsd-an-args-walk() {
    local key=$1 tok cmd name val asg aval aname skip pk a
    local -a words hsub toks args opts open match mbegin mend reply chunks bk bd bs bm bx bt br bn by
    local -A decl
    local REPLY ran on off miss op normal other
    integer c k j i n nc anon=0 cmdpos pat redir pend ph hidden=0 aarr aft depth hdepth loop=0
    integer dead=0

    ZSD_AN_ARGS_F=() ZSD_AN_ARGS_S=()
    zsd-an-chunks "${ZSD_AN_TEXT[$key]}"
    chunks=( "${reply[@]}" )
    words=( "${ZSD_AN_WORDS[@]}" ) hsub=( "${ZSD_AN_HSUB[@]}" )
    nc=${#words}
    for (( c = 1; c <= nc; c++ )); do
        toks=( ${(ps:\0:)words[c]} )
        n=${#toks} k=1 cmdpos=1
        # zsh prints "do" last on a line and "done" first on one
        [[ ${toks[-1]} == do ]] && (( loop++ ))
        [[ ${toks[1]} == done ]] && (( loop-- ))
        # one tab per nesting level: a bare "set --" hides the arguments until its block
        # ends, or until the next case arm
        depth=${#${(M)chunks[c]##$'\t'#}}
        if (( hidden )) && { (( depth < hdepth )) || [[ $depth -eq $hdepth && $n -gt 1 && ${toks[1]} == '(' ]] }; then
            hidden=0
        fi
        # the next definition of the name starts with the call arguments again
        [[ ${toks[2]} == __zsdB__ ]] && ZSD_AN_ARGS_S=() hidden=0 dead=0
        # a line that starts with "}" closes a block
        if [[ ${toks[1]} == '}' ]] && (( ${#open} )); then
            i=${open[-1]}
            (( anon -= i ))
            open[-1]=()
            k=2 cmdpos=0
            (( anon + i )) || zsd-an-args-block
        elif (( ! anon )); then
            zsd-an-args-block
        fi
        if (( ! anon )) && [[ ${words[c]} == $~ZSD_AN_ARGS_HINT || -n ${hsub[c]} ]]; then
            pat=0 redir=0 pend=0 cmd= skip= aname= on=- off=- miss=- op=
            zsd-an-args-save
            ran=$REPLY
            # a line that starts with "(" and goes on is the pattern of a case arm
            if [[ $k -eq 1 && $n -gt 1 && ${toks[1]} == '(' ]]; then
                pat=1 k=2
            fi
            for (( ; k <= n; k++ )); do
                tok=${toks[k]} asg=
                # \shift and 'shift' run the builtin as well
                (( cmdpos && ! pat && ! redir )) && [[ -z $skip && $tok == *[\\\'\"]* && $tok != *[\$\`=]* ]] && tok=${(Q)tok}
                # a change counts after the words of its command: they are expanded first
                if (( pend && k >= pend )); then
                    [[ $loop -gt 0 && $pk != <->= ]] && ZSD_AN_ARGS_F[loop]=1
                    zsd-an-args-change "$pk"
                    (( ph >= 0 )) && hidden=$ph hdepth=$depth
                    pend=0
                fi
                if (( pat )); then
                    if [[ $tok == '(' ]]; then
                        (( pat++ ))
                    elif [[ $tok == ')' ]]; then
                        (( --pat )) || cmdpos=1
                    fi
                elif [[ -n $skip ]]; then
                    # inside [[ ]] or an array assignment no command starts
                    if [[ $tok == $skip ]]; then
                        skip=
                    elif [[ -n $aname ]]; then
                        asg=$aname aval=$tok aarr=1 aname=
                    fi
                elif (( ${+ZSD_AN_ARGS_SEP[$tok]} )); then
                    if [[ $tok == ('&&'|'||'|$~ZSD_AN_ARGS_FORK) ]]; then
                        zsd-an-args-end "$tok"
                    elif [[ $tok == \;* ]]; then
                        zsd-an-args-end ''
                    fi
                    cmdpos=1 cmd=
                elif (( redir )); then
                    redir=0
                elif [[ $tok == $~ZSD_AN_ARGS_REDIR ]]; then
                    redir=1
                elif (( cmdpos )) && [[ $tok == (builtin|command|noglob|nocorrect|exec|-) ]]; then
                    :
                elif { (( cmdpos )) || (( ${+ZSD_AN_ARGS_DECL[$cmd]} )) } &&
                    [[ $tok == (#b)([[:IDENT:]]##)(\[*\]|)(+|)=(*) ]]; then
                    name=$match[1] val=$match[4]
                    if (( cmdpos )) && [[ $name == argv ]]; then
                        # argv is the argument list. The words of "argv=( ... )" are expanded first
                        pend=$(( k + 1 )) ph=-1 pk='argv='
                        [[ $val == '(' ]] && pend=$(( ${toks[(ib:k:)\)]} + 1 ))
                    fi
                    if [[ $name == <-> ]]; then
                        # $0 is no argument
                        if (( cmdpos && 10#$name )) && [[ -z $match[2] ]]; then
                            pend=$(( k + 1 )) ph=-1 pk="$(( 10#$name ))="
                        fi
                    elif [[ $val == '(' ]]; then
                        skip=')'
                        # one word between the parens can name the list
                        [[ -z $match[2]$match[3] && ${toks[k+2]} == ')' ]] && aname=$name
                    elif [[ -z $match[2]$match[3] ]]; then
                        asg=$name aval=$val aarr=0
                        # typeset prints a whole array assignment as one word
                        if [[ $val == \(*\) ]]; then
                            aval=${${val[2,-2]##[[:space:]]#}%%[[:space:]]#} aarr=1
                        fi
                    fi
                elif (( cmdpos )); then
                    cmd=$tok cmdpos=0
                    case $tok in
                        ('[[')
                            skip=']]'
                            ;;
                        (for|select)
                            # without "in" the loop runs over the arguments
                            (( k < n )) && [[ -z ${(M)toks[k+1,-1]:#(in|*[^[:IDENT:]]*)} ]] &&
                                zsd-an-args-read @
                            ;;
                        (shift|set|zparseopts|getopts|eval|emulate)
                            args=()
                            for (( j = k + 1; j <= n; j++ )); do
                                a=${toks[j]}
                                (( ${+ZSD_AN_ARGS_SEP[$a]} )) || [[ $a == $~ZSD_AN_ARGS_REDIR ]] && break
                                args+=( "$a" )
                            done
                            a=${args[1]}
                            case $tok in
                                (shift)
                                    args=( ${args:#-p} )
                                    a=${args[1]} pk=shift
                                    if (( ${#args} > 1 )); then
                                        # shift COUNT NAME...: only the arrays move
                                        pk=
                                    elif [[ $a == [[:IDENT:]]## && $a != <-> ]]; then
                                        # zsh shifts the array of that name, else the arguments by its value
                                        if (( ! ${#decl} )); then
                                            zsd-an-args-decl "${words[@]}"
                                            decl=( . . "${reply[@]}" )
                                        fi
                                        case ${decl[$a]:-${ZSD_AN_ARGS_BODY[$a]}} in
                                            (a) pk= ;;
                                            (s) ;;
                                            (*)
                                                pk="shift $a"
                                                [[ $'\0'${ZSD_AN_ARGS_F[unk]} == *$'\0'$a$'\0'* ]] ||
                                                    ZSD_AN_ARGS_F[unk]+=$a$'\0'
                                                ;;
                                        esac
                                    fi
                                    [[ -n $pk ]] && pend=$j ph=-1
                                    ;;
                                (set)
                                    # the flags come first, and one that ends in "o" takes a name
                                    for (( i = 1; i <= ${#args}; i++ )); do
                                        [[ ${args[i]} == [-+]?* && ${args[i]} != (--|[-+]*A*) ]] || break
                                        [[ ${args[i]} == *o ]] && (( i++ ))
                                    done
                                    a=${args[i]}
                                    # a bare "set --" hides the arguments from a later eval.
                                    # zsh reads "set -" like "set --"
                                    if [[ $a == (-|--|+) ]]; then
                                        pend=$j pk="set $a" ph=$(( ${#args} == i ))
                                    elif [[ -n $a && $a != [-+]* ]]; then
                                        pend=$j pk=set ph=0
                                    fi
                                    ;;
                                (zparseopts)
                                    # its own options come first, the option specs follow
                                    for (( i = 1; i <= ${#args}; i++ )); do
                                        case ${args[i]} in
                                            (-D) pend=$j pk='zparseopts -D' ph=-1 ;;
                                            (-[EFKM]|-[aA]?*) ;;
                                            (-[aA]) (( i++ )) ;;
                                            (-|--)
                                                (( i++ ))
                                                break
                                                ;;
                                            (*) break ;;
                                        esac
                                    done
                                    for a in "${(@)args[i,-1]}"; do
                                        if [[ $a == '${(s::):-'(#b)([[:alnum:]]##)'}' ]]; then
                                            opts=( -${(s::)^match[1]} )
                                        elif [[ $a == *[\$\`]* ]]; then
                                            opts=( "$a" )
                                        else
                                            a=${(Q)a}
                                            opts=( "$a" )
                                            [[ $a == (#b)([^\{]#)\{([^\}]#)\}(*) ]] &&
                                                opts=( $match[1]${(s:,:)^match[2]}$match[3] )
                                            # name[+][:[:]][=array]; a name that starts with "-" is a long option
                                            opts=( -${^opts%%[+:=]*} )
                                        fi
                                        for val in "${opts[@]}"; do
                                            [[ $'\0'${ZSD_AN_ARGS_F[opts]} == *$'\0'"$val"$'\0'* ]] ||
                                                ZSD_AN_ARGS_F[opts]+=$val$'\0'
                                        done
                                    done
                                    ;;
                                (getopts)
                                    # without words of its own it parses the arguments
                                    (( ${#args} == 2 )) && zsd-an-args-read @
                                    ;;
                                (eval|emulate)
                                    # emulate SHELL -c TEXT runs the text in place as well
                                    i=${args[(ie)-c]}
                                    [[ $tok == emulate ]] && args=( "${(@)args[i+1,-1]}" ) a=${args[1]} || i=0
                                    # text that defines a function runs later, with other arguments
                                    if (( ! hidden )) &&
                                        [[ ${${a##[\"\']#}##[[:space:]]#} != (function[[:blank:]]*|[^[:space:]=]##\(\)*) ]]; then
                                        for (( i++, j = 1; j <= ${#args}; i++, j++ )); do
                                            zsd-an-args-mask "${args[j]}"
                                            if [[ $REPLY == *[\$\`]* ]]; then
                                                ZSD_AN_ARGS_F[eval]=1
                                            elif [[ ${args[j]} != *(\(\)|function[[:blank:]])* ]]; then
                                                # literal text runs in place. shortcut: not read when it
                                                # defines a function, walk its scopes when a file needs it
                                                toks[k+i]=${(Q)args[j]}
                                            fi
                                        done
                                    fi
                                    ;;
                            esac
                            ;;
                    esac
                fi
                # arithmetic reads a parameter by its bare name, also in let and "[[ ARGC -gt 1 ]]"
                if [[ $tok == *(ARGC|argv)* ]] && [[ $tok == *'(('* || $cmd == let ||
                    ( $skip == ']]' && "${toks[k-1]} ${toks[k+1]}" == *-(eq|ne|[lg][te])* ) ]]; then
                    [[ $tok == (|*[^[:IDENT:]\$])ARGC(|[^[:IDENT:]]*) ]] && zsd-an-args-read '#'
                    [[ $tok == (|*[^[:IDENT:]\$])argv(|[^[:IDENT:]]*) ]] && zsd-an-args-read @
                fi
                [[ $tok == $~ZSD_AN_ARGS_REF ]] || continue
                zsd-an-args-refs "$tok"
                [[ $aval == \"*\" ]] && aval=${aval[2,-2]}
                for (( i = 1; i <= ${#ZSD_AN_ARGS_RP}; i++ )); do
                    zsd-an-args-read ${ZSD_AN_ARGS_RP[i]} ${ZSD_AN_ARGS_RF[i]} "${ZSD_AN_ARGS_RD[i]}"
                    aft=$?
                    # an assignment whose whole value is this expansion names the parameter: a
                    # scalar names a number, an array of one word names the list
                    [[ -n $asg && $asg != (REPLY|reply|argv) && ${ZSD_AN_ARGS_RT[i]} == "$aval" &&
                        ${ZSD_AN_ARGS_RF[i]} != part && $aft$aarr$REPLY == ([01]1[@*]|[01]0<->) ]] || continue
                    if (( ! ${+ZSD_AN_ARGS_F[name/$REPLY]} )); then
                        (( aft )) && ZSD_AN_ARGS_F[nameaft/$REPLY]=1
                        [[ $aarr -eq 1 && ${ZSD_AN_ARGS_RF[i]} != plain ]] && ZSD_AN_ARGS_F[nameword/$REPLY]=$aval
                    elif [[ $aft -eq 1 || -n ${ZSD_AN_ARGS_F[nameaft/$REPLY]} ||
                        $'\0'${ZSD_AN_ARGS_F[name/$REPLY]} == *$'\0'$asg$'\0'* ||
                        ( $aarr -eq 1 && ( -n ${ZSD_AN_ARGS_F[nameword/$REPLY]} || ${ZSD_AN_ARGS_RF[i]} != plain ) ) ]]; then
                        # branches can give other names, all are listed. Not after a change,
                        # where the number counts in another list, and not for a part of the list
                        continue
                    fi
                    ZSD_AN_ARGS_F[name/$REPLY]+=$asg$'\0'
                done
            done
            if (( pend )); then
                [[ $loop -gt 0 && $pk != <->= ]] && ZSD_AN_ARGS_F[loop]=1
                zsd-an-args-change "$pk"
                (( ph >= 0 )) && hidden=$ph hdepth=$depth
            fi
            if [[ -n $op && ${toks[-1]} == ('{'|'(') && ${toks[-2]} == $op ]]; then
                # the list goes on after the block
                [[ $op == '&&' ]] && other=$off || other=$on
            else
                zsd-an-args-end ''
            fi
            # a here-document with a plain delimiter expands like text in double quotes
            if [[ ${hsub[c]} == $~ZSD_AN_ARGS_REF ]]; then
                zsd-an-args-refs "\"${hsub[c]//\"/}\""
                for (( i = 1; i <= ${#ZSD_AN_ARGS_RP}; i++ )); do
                    zsd-an-args-read ${ZSD_AN_ARGS_RP[i]} ${ZSD_AN_ARGS_RF[i]} "${ZSD_AN_ARGS_RD[i]}"
                done
            fi
        fi
        # a line that ends with "{" in command position opens a block, "() {" an anonymous function
        if [[ ${toks[-1]} == '{' ]] && { (( n == 1 )) || [[ ${toks[-2]} == '()' ]] ||
            (( ${+ZSD_AN_ARGS_SEP[${toks[-2]}]} )) }; then
            if [[ ${toks[-2]} == '()' ]]; then
                open+=( 1 )
                (( anon++ ))
            else
                open+=( 0 )
                (( anon )) || zsd-an-args-open ${${(M)toks:#(\&\&|\|\|)}:+c}group
            fi
        elif (( ! anon )); then
            case ${toks[-1]} in
                (do) zsd-an-args-open loop ;;
                (in) [[ ${toks[-3]} == case ]] && zsd-an-args-open case ;;
                ('(') { (( n == 1 )) || (( ${+ZSD_AN_ARGS_SEP[${toks[-2]}]} )) } && zsd-an-args-open subsh ;;
            esac
            # the command after the pattern of a case arm is the fourth word
            i=1
            [[ ${toks[1]} == '(' ]] && i=4
            [[ ${toks[i]} == (return|exit) ]] && dead=1
        fi
    done
}

# The change $1 of the argument list takes effect: only the first sure one marks the reads
zsd-an-args-change() {
    [[ ${ZSD_AN_ARGS_S[chg]} == \=* ]] && return
    if [[ $1 == <->= ]]; then
        [[ ${ZSD_AN_ARGS_S[pch/${1%=}]} == \=* ]] || ZSD_AN_ARGS_S[pch/${1%=}]="=$1"
        [[ ${ZSD_AN_ARGS_S[nchg]} == \=* ]] || ZSD_AN_ARGS_S[nchg]="=$1"
    else
        ZSD_AN_ARGS_S[chg]="=$1"
    fi
}

# Header comment of entity $1: ZSD_AN_ARGS_F[doc/P] = the text for parameter P, reply = the
# indexes of its lines. A line "$P - text" starts a parameter, "$1, $2 - text" starts both,
# "$1, ... - text" starts a list. A line indented by 3 or more blanks goes on with the
# line above. After an empty comment line it must start in the text column of the
# parameter line: an example block is no part of it. Lines "$NAME - text" and
# "Returns ..." belong to the Return field
zsd-an-args-comment() {
    local txt cls par text list p prev= prevpar= open=
    local -a lines taken match mbegin mend
    integer i col ind
    lines=( "${(@f)ZSD_AN_DESC[$1]}" )
    for (( i = 1; i <= ${#lines}; i++ )); do
        txt=${lines[i]##[[:blank:]]#\#}
        cls=prose par= text= ind=${#${(M)txt##[[:blank:]]##}}
        if [[ $txt != *[^[:blank:]]* ]]; then
            cls=blank
        elif [[ $txt == (#b)[[:blank:]]#\$(<1->|@|\*|\#)[[:blank:]]#(-|–|—|:)[[:blank:]]##(*) ]]; then
            cls=arg par=$match[1] text=$match[3] col=$(( ${#txt} - ${#text} ))
        elif [[ $txt == (#b)[[:blank:]]#\$(<1->|@|\*|\#),([[:blank:],]|and|...|…|\$(<1->|@|\*|\#))#[[:blank:]](-|–|—|:)[[:blank:]]* ]]; then
            cls=arg par=$match[1] text=${txt#*[[:blank:]](-|–|—|:)[[:blank:]]##}
            col=$(( ${#txt} - ${#text} ))
            list=${${txt##[[:blank:]]##}%%[[:blank:]]#(-|–|—|:)[[:blank:]]*}
            if [[ $list == *(...|…) ]]; then
                # "$1, ... - text": the text is for the list when the body reads the list
                # and not the number
                if [[ $par == <-> && -z ${ZSD_AN_ARGS_F[bef/$(( 10#$par ))]}${ZSD_AN_ARGS_F[aft/$(( 10#$par ))]} ]]; then
                    [[ -n ${(M)${(k)ZSD_AN_ARGS_F}:#(bef|aft)/\*} ]] && par=\*
                    [[ -n ${(M)${(k)ZSD_AN_ARGS_F}:#(bef|aft)/@} ]] && par=@
                fi
                text="(variadic: $list) $text"
            else
                # "$1, $2 - text": the text is for each of them
                par=
                while [[ $list == (#b)[^\$]#\$(<1->|@|\*|\#)(*) ]]; do
                    par+="$match[1] " list=$match[2]
                done
            fi
        elif [[ -n $open && $ind -ge 3 &&
            ( ( $prev != blank && $ind -ge $col ) || ( $prev == blank && $ind -eq $col ) ) ]]; then
            # before the classes below: the text of a parameter can go on with "returns" or "-q"
            cls=cont text=${txt##[[:blank:]]##} par=$open
        elif [[ $txt == [[:blank:]]#\$[[:alpha:]_][[:IDENT:]]#[[:blank:]]#(-|–|—|:)[[:blank:]]##* ]]; then
            cls=named
        elif [[ $txt == (#i)[[:blank:]]#(return(s|)(|[[:blank:]:]*)|(arguments|args|parameters|params|usage|options|input|output|example(s|))[[:blank:]]#:*) ]]; then
            cls=prose
        elif [[ $txt == [[:blank:]]#(-[A-Za-z]|--[a-z])* ]]; then
            cls=option
        elif [[ $ind -ge 3 && $prev == (arg|named|cont|option) ]]; then
            cls=cont text=${txt##[[:blank:]]##} par=$prevpar
        fi
        if [[ $cls == (arg|cont) && -n $par ]]; then
            for p in ${=par}; do
                [[ $p == <-> ]] && p=$(( 10#$p ))
                ZSD_AN_ARGS_F[doc/$p]+=${ZSD_AN_ARGS_F[doc/$p]:+ }$text
            done
            taken+=( $i )
        fi
        case $cls in
            (arg|named|cont) open=$par ;;
            (blank) ;;
            (*) open= ;;
        esac
        prev=$cls prevpar=$par
    done
    reply=( $taken )
}

# The parameters that script bodies declare decide what "shift NAME" shifts in any file
zsd-an-args-scan() {
    [[ ${ZSD_AN_KIND[$1]} == body ]] || return 0
    local name kind
    local -a reply
    zsd-an-chunks "${ZSD_AN_TEXT[$1]}"
    zsd-an-args-decl "${ZSD_AN_WORDS[@]}"
    for name kind in "${reply[@]}"; do
        if [[ $kind == a ]]; then
            ZSD_AN_ARGS_BODY[$name]=a
        else
            : ${ZSD_AN_ARGS_BODY[$name]:=s}
        fi
    done
}

# Rows of entity $1, in this order:
#   `$P` [→ `NAME` [or `NAME`]... [= `WORD`]] [(default: `W` [or `W`]...)] [(after `CHANGE`)] [- comment text]
#     "(also read after `CHANGE`)" when a read can also see the unchanged arguments
#   `$P` - comment text (the comment names it, the body has no read of `$P`)
#   options: `-a`, `--all`, ...      the option names of zparseopts
#   Unknown (cause)                  eval of run-time text, or a shift that is not decidable
#   none                             no row above
# A change (shift, set, argv=, zparseopts -D, N=) gets no row: it shows as the mark on later reads
zsd-an-args-emit() {
    local key=$1 p a aft sig
    local -a nums row reply
    local REPLY
    integer i n=0 rows=0

    zsd-an-args-walk $key
    zsd-an-args-comment $key
    (( ${#reply} )) && zsd-an-desc-take $key $reply

    nums=( ${(onu)${(M)${(k)ZSD_AN_ARGS_F}:#(bef|aft|doc)/<->}##*/} )
    for p in $nums @ '*' '#'; do
        aft=${ZSD_AN_ARGS_F[aft/$p]}
        row=( "c:\$$p" )
        if (( ${+ZSD_AN_ARGS_F[bef/$p]} )) || [[ -n $aft ]]; then
            if (( ${+ZSD_AN_ARGS_F[name/$p]} )); then
                row+=( 't: → ' )
                for a in ${(ps:\0:)ZSD_AN_ARGS_F[name/$p]}; do
                    row+=( "c:$a" 't: or ' )
                done
                row[-1]=()
            fi
            (( ${+ZSD_AN_ARGS_F[nameword/$p]} )) && row+=( 't: = ' "c:${ZSD_AN_ARGS_F[nameword/$p]}" )
            if (( ${+ZSD_AN_ARGS_F[def/$p]} )); then
                row+=( 't: (default: ' )
                for a in "${(@ps:\0:)${ZSD_AN_ARGS_F[def/$p]%$'\0'}}"; do
                    [[ -n $a ]] && row+=( "c:$a" 't: or ' ) || row+=( t:empty 't: or ' )
                done
                row[-1]='t:)'
            fi
            # after a change the number counts in the changed list
            if [[ -n $aft ]] && (( ! ${+ZSD_AN_ARGS_F[bef/$p]} )); then
                row+=( 't: (after ' "c:$aft" 't:)' )
            elif [[ -n $aft ]] && (( ${+ZSD_AN_ARGS_F[nameaft/$p]} )); then
                row+=( 't: (after ' "c:$aft" 't:; also read before it)' )
            elif [[ -n $aft ]]; then
                row+=( 't: (also read after ' "c:$aft" 't:)' )
            fi
            (( ${+ZSD_AN_ARGS_F[pasg/$p]} )) && row+=( 't: (name of a parameter that the function assigns)' )
            if (( ${+ZSD_AN_ARGS_F[doc/$p]} )); then
                row+=( "t: - ${ZSD_AN_ARGS_F[doc/$p]}" )
            elif [[ $p == '#' ]]; then
                row+=( 't: - the argument count is read' )
            fi
        elif (( ${+ZSD_AN_ARGS_F[doc/$p]} )); then
            row+=( "t: - ${ZSD_AN_ARGS_F[doc/$p]} (the comment names it, the body has no read of " "c:\$$p" 't:)' )
        else
            continue
        fi
        zsd-an-row $key Arguments "${row[@]}"
        (( rows++ ))
    done
    if (( ${+ZSD_AN_ARGS_F[opts]} )); then
        row=( 't:options: ' )
        for a in "${(@ps:\0:)${ZSD_AN_ARGS_F[opts]%$'\0'}}"; do
            row+=( "c:$a" 't:, ' )
        done
        row[-1]=()
        zsd-an-row $key Arguments "${row[@]}"
        (( rows++ ))
    fi
    if (( ${+ZSD_AN_ARGS_F[eval]} )); then
        zsd-an-row $key Arguments 't:Unknown (eval runs a string built at run time)'
        (( rows++ ))
    fi
    for a in ${(ps:\0:)ZSD_AN_ARGS_F[unk]}; do
        zsd-an-row $key Arguments "t:Unknown (shift $a shifts the arguments or an array. This function and the script bodies do not declare $a)"
        (( rows++ ))
    done
    (( rows )) || zsd-an-row $key Arguments t:none

    # $1 to $N for the highest number read before any change. [$N] with a default, when no
    # number without one follows: an argument cannot be left out before one that is needed
    sig=${ZSD_AN_NAME[$key]}
    nums=( ${(on)${(M)${(k)ZSD_AN_ARGS_F}:#bef/<->}#*/} )
    n=${nums[-1]:-0}
    # text like "$100" reads one parameter: no word for each number below it
    (( n && n <= ${#nums} + 9 )) && nums=( {1..$n} )
    i=${#nums}
    while (( i >= 1 )) && (( ${+ZSD_AN_ARGS_F[sdef/${nums[i]}]} )); do
        nums[i]="[\$${nums[i]}]"
        (( i-- ))
    done
    for p in $nums; do
        [[ $p == \[* ]] && sig+=" $p" || sig+=" \$$p"
    done
    if [[ -n ${(M)${(k)ZSD_AN_ARGS_F}:#(bef|aft)/[@*]} ]]; then
        sig+=' "$@"'
    else
        # a number that is read after shift, set or zparseopts -D counts in another list,
        # and a loop that shifts takes any number of arguments: the call takes more
        a=${ZSD_AN_ARGS_F[loop]}
        for p in ${(M)${(k)ZSD_AN_ARGS_F}:#aft/<->}; do
            [[ ${ZSD_AN_ARGS_F[$p]} == <->= ]] || a=1
        done
        [[ -n $a ]] && sig+=' ...'
    fi
    # a script body that reads no argument has no call form to show
    [[ ${ZSD_AN_KIND[$key]} == body && $sig == ${ZSD_AN_NAME[$key]} ]] || zsd-an-sig $key "$sig"
}

# vim: set expandtab filetype=zsh shiftwidth=4 softtabstop=4 tabstop=4:

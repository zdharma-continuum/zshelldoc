# This file is double-licensed under GPLv3 and MIT (see LICENSE file)
#
# Options field of zsd-analyze: the option commands of an entity and their scope.
# The parser marks setopt, unsetopt, set, emulate and eval where they are command words.
# A walk over the marked text gives each command its block: the entity itself ("."),
# an anonymous function or a subshell (a path like "./subsh#1/anon#2").
#
# ZSD_AN_OPTIONS_FACT, written by the scan hook, read by the emit hook. F = "KEY BLOCK":
#   [KEY]          blocks that have facts, in order of first appearance
#   [KEY fail]     why the entity has no facts
#   [F/outer]      1: the block runs conditionally
#   [F/emu]        row segments of the emulate calls, each followed by NUL
#   [F/emu CALL]   the call is listed (CALL starts with 1 when it is conditional)
#   [F/set]  [F/unset]   option names in order of first appearance
#   [F/set/NAME]  [F/unset/NAME]   tag: empty, "kept if on" or "conditional"
#   [F/real]       1: a command changes options beyond its own run
#   [F/scope]      how the last unconditional command leaves localoptions: L emulate -L,
#                  k emulate ksh, s set, n emulate without -L, u unset, ? not known
#   [F/scond]      1: a conditional command changes localoptions after that
#   [F/left]       the scope at each return after a change, "." when nothing fixes it
#   [F/causes]     causes of Unknown in order of first appearance
#   [F/unk/CAUSE]  the commands with a word that is not understood, each followed by NUL

typeset -ga ZSD_AN_OPTIONS_NAMES ZSD_AN_OPTIONS_MARK ZSD_AN_OPTIONS_SEP ZSD_AN_OPTIONS_END
typeset -gA ZSD_AN_OPTIONS_ALIAS ZSD_AN_OPTIONS_LETTER ZSD_AN_OPTIONS_CAUSE ZSD_AN_OPTIONS_WHY
typeset -gA ZSD_AN_OPTIONS_FACT

# the option table of the running zsh: real names and aliases
ZSD_AN_OPTIONS_NAMES=( "${(@k)options}" )
# a leading "-" marks an alias that inverts its target
ZSD_AN_OPTIONS_ALIAS=(
    braceexpand -ignorebraces  dotglob globdots       hashall hashcmds
    histappend  appendhistory  histexpand banghist    log -histnofunctions
    mailwarn    mailwarning    onecmd singlecommand   physical chaselinks
    promptvars  promptsubst    stdin shinstdin        trackall hashcmds
)
# letters that mean the same with and without sh_option_letters: the word that "-x" turns on
ZSD_AN_OPTIONS_LETTER=(
    C noclobber  a allexport  e errexit  i interactive  l login  m monitor  n noexec
    p privileged r restricted s shinstdin t singlecommand u nounset v verbose x xtrace
)
ZSD_AN_OPTIONS_CAUSE=(
    run 'computed at run time'  name 'no option name of this zsh'
    expand 'brace or file name expansion'
    pattern 'names matched by a pattern'  flag 'flag not analysed'
    letter 'the letter depends on shoptionletters'
    posix 'runs the builtin only when posixbuiltins is on'
)
ZSD_AN_OPTIONS_WHY=( L 'emulate -L' k 'emulate ksh' s 'setopt localoptions' )
# a trailing blank lets the parser mark the next word as well
ZSD_AN_OPTIONS_MARK=(
    setopt='__zsd_o__ setopt' unsetopt='__zsd_o__ unsetopt' set='__zsd_o__ set'
    emulate='__zsd_o__ emulate' eval='__zsd_o__ eval' builtin='builtin ' command='command '
    noglob='noglob ' nocorrect='nocorrect ' exec='exec ' -='- '
)
# a word after one of these is in command position
ZSD_AN_OPTIONS_SEP=( ';' '&&' '||' '|' '|&' '&' '&!' '&|' '{' then do else elif '!' ')'
    always if while until time coproc )
# what follows a command that runs in another shell
typeset -g ZSD_AN_OPTIONS_FORK='(\||\|[&]|[&]|[&]\!|[&]\|)'
ZSD_AN_OPTIONS_END=( ';' '&&' '||' '|' '|&' '&' '&!' '&|' ';;' ';&' ';|' )

# $1 = option word, $2 = 1 when the command turns the word on. REPLY = canonical name,
# reply = (set) or (unset); status 1: no option. zsh lower-cases the word and deletes
# "_"; "no" before a table entry inverts it; a word like "nonobeep" is no option
zsd-an-options-canon() {
    local n=${${(L)1}//_/}
    integer on=$2
    if [[ $n == no?* && -n ${ZSD_AN_OPTIONS_NAMES[(re)${n#no}]} ]]; then
        n=${n#no}
        (( on = ! on ))
    elif [[ -z $n || -z ${ZSD_AN_OPTIONS_NAMES[(re)$n]} ]]; then
        return 1
    fi
    if [[ -n ${ZSD_AN_OPTIONS_ALIAS[$n]} ]]; then
        n=${ZSD_AN_OPTIONS_ALIAS[$n]}
        [[ $n == -* ]] && (( on = ! on ))
        n=${n#-}
    fi
    REPLY=$n
    (( on )) && reply=( set ) || reply=( unset )
}

# A word $1 of the shape ${[=]INNER:+TEXT} with literal TEXT gives nothing or TEXT.
# reply = the words of TEXT, REPLY = cond, or keep for ${=${options[X]:#off}:+-o X}
# (X stays on when it was on). Status 1 for every other word
zsd-an-options-condlit() {
    local w=$1 body text ch
    integer x depth=0 split=0
    [[ $w == '${'*'}' ]] || return 1
    body=${w[3,-2]}
    if [[ $body == '='* ]]; then
        split=1 body=${body[2,-1]}
    fi
    # a flag, a length or any operator before ":+" changes the result
    [[ $body == '('* ]] && return 1
    for (( x = 1; x < ${#body}; x++ )); do
        ch=${body[x]}
        if [[ $ch == ('{'|'['|'(') ]]; then
            (( depth++ ))
        elif [[ $ch == ('}'|']'|')') ]]; then
            (( depth-- ))
        elif [[ $ch == ':' && $depth -eq 0 && ${body[x+1]} == '+' ]]; then
            text=${body[x+2,-1]}
            break
        elif [[ $depth -eq 0 && $ch != ([[:IDENT:]]|\$) ]]; then
            return 1
        fi
    done
    [[ -n $text && $text != *[^A-Za-z0-9_\ +-]* ]] || return 1
    (( split )) && reply=( ${=text} ) || reply=( "$text" )
    REPLY=cond
    [[ $w == '${=${options['(#b)([A-Za-z_]##)']:#off}:+-o '([A-Za-z_]##)'}' && $match[1] == $match[2] ]] &&
        REPLY=keep
    return 0
}

# The events of one command go to EV as triples: "set|unset NAME cond|keep|", "unk CAUSE
# WORD", "emu CALL X" + note (X: see the fact "scope"; c = temporary).
# One option word $1 of kind $2 (lit, cond, keep, unk), turned on ($3 = 1) or off
zsd-an-options-opt() {
    if [[ $2 == unk ]]; then
        EV+=( unk run "$1" )
    elif [[ $1 == *[\{\}\*\?\[\~\^\#\(\|\<]* ]]; then
        EV+=( unk expand "$1" )
    elif [[ $1 == *[^A-Za-z_]* ]] || ! zsd-an-options-canon "$1" $3; then
        EV+=( unk name "$1" )
    else
        EV+=( $reply[1] $REPLY "${2:#lit}" )
    fi
}

# The flag word W[x]: "-ab" has the sense $1 of the command, "+ab" inverts it. The rest of
# the word after an "o", or else the next word, is a name. $2 = 1: "m" makes the names
# patterns. Status 1: there is no name after the "o"
zsd-an-options-flags() {
    local w=$W[x] kind=$WK[x] ch
    integer on=$1 i
    [[ $w == +* ]] && (( on = ! on ))
    for (( i = 2; i <= ${#w}; i++ )); do
        ch=$w[i]
        if [[ $ch == o ]]; then
            if (( i < ${#w} )); then
                zsd-an-options-opt "$w[i+1,-1]" $kind $on
                return 0
            fi
            (( ++x <= ${#W} )) || return 1
            zsd-an-options-opt "$W[x]" "$WK[x]" $on
        elif [[ $ch == m && -n $2 ]]; then
            pat=1
        elif [[ -n ${ZSD_AN_OPTIONS_LETTER[$ch]} ]]; then
            zsd-an-options-opt ${ZSD_AN_OPTIONS_LETTER[$ch]} $kind $on
        else
            EV+=( unk letter "$w[1]$ch" )
        fi
    done
    return 0
}

# setopt ($1 = 1) or unsetopt ($1 = 0) with the words W of the kinds WK
zsd-an-options-setopt() {
    integer on=$1 x pat=0 names=0
    for (( x = 1; x <= ${#W}; x++ )); do
        if [[ $WK[x] == unk ]]; then
            EV+=( unk run "$W[x]" )
        elif [[ $W[x] == [0-9]#('>'|'<'|'&>')* ]]; then
            # a redirection ends the names
            break
        elif (( pat )); then
            EV+=( unk pattern "-m $W[x]" )
        elif [[ $W[x] == -- ]] && (( ! names )); then
            names=1
        elif [[ $W[x] == [-+]?* ]] && (( ! names )); then
            zsd-an-options-flags $on m || break
        else
            # after the first name a word like "-x" is a name, too, and no option has it
            names=1
            zsd-an-options-opt "$W[x]" $WK[x] $on
        fi
    done
}

# set: only the flags before the positional parameters change options
zsd-an-options-set() {
    integer x
    for (( x = 1; x <= ${#W}; x++ )); do
        if [[ $WK[x] == unk ]]; then
            # it gives flags or parameters
            EV+=( unk run "$W[x]" )
            break
        elif [[ $W[x] == [-+][A-Za-z0-9]##* && ${W[x]%%o*} != *[As]* ]]; then
            # "set -o" alone only prints
            zsd-an-options-flags 1 || break
        elif [[ $W[x] == [-+]?* && $W[x] != (--|[-+]A) ]]; then
            EV+=( unk flag "$W[x]" )
            break
        else
            break
        fi
    done
}

# emulate: switches, shell name, then flags. Without a shell name it only prints
zsd-an-options-emulate() {
    local sw lit mode effect note
    integer x=1 xc=0
    local -a save
    while (( x <= ${#W} )) && [[ $WK[x] != unk && $W[x] == -[lLR]## ]]; do
        # a switch from ${...:+-R} is there or not
        [[ $WK[x] == lit ]] && sw+=${W[x]#-} || sw+="[${W[x]#-}]"
        (( x++ ))
    done
    (( x > ${#W} )) || [[ $sw == *l* ]] && return
    mode=$W[x] lit=${sw//\[[^\]]##\]/}
    note=' (resets only the options that affect portability)'
    [[ $lit == *R* ]] && note=" (resets all options to that shell's defaults)"
    [[ $sw == *\[*R*\]* ]] && note=
    [[ $WK[x] == lit ]] || note=' (Unknown shell: the name is computed at run time)'
    if [[ $lit == *L* ]]; then
        effect=L
    elif [[ $sw == *L* || $WK[x] != lit ]]; then
        effect='?'
    elif [[ $mode == (r|)k* ]]; then
        # ksh emulation sets localoptions
        effect=k
    else
        effect=n
    fi
    save=( "${(@)EV}" ) EV=()
    for (( x++; x <= ${#W}; x++ )); do
        if [[ $WK[x] == unk ]]; then
            EV+=( unk run "$W[x]" )
        elif [[ $W[x] == [0-9]#('>'|'<'|'&>')* ]]; then
            break
        elif [[ $W[x] == -c ]]; then
            xc=$x
            break
        elif [[ $W[x] == [-+][A-Za-z0-9]##* ]]; then
            zsd-an-options-flags 1 || break
        else
            EV+=( unk flag "$W[x]" )
        fi
    done
    if (( xc )); then
        # the options come back when the code of -c ends: the flags are shown as written
        EV=( "${(@)save}" emu "emulate ${W[1,xc]}" 'c (temporary: only for the code given to -c)' )
        return
    fi
    # -L is applied after the flags: it wins over "-o nolocaloptions"
    if [[ $effect == L ]]; then
        EV=( "${(@)save}" "${(@)EV}" emu "emulate${sw:+ -$sw} $mode" "$effect$note" )
    else
        EV=( "${(@)save}" emu "emulate${sw:+ -$sw} $mode" "$effect$note" "${(@)EV}" )
    fi
}

# A command leaves localoptions in the state $1 (see the fact "scope") in the block $f.
# $2 not empty: the command is conditional
zsd-an-options-scope() {
    if [[ -n $2 ]]; then
        # on already: it changes nothing
        [[ $1 == [Lks] && ${ZSD_AN_OPTIONS_FACT[$f/scope]} == [Lks] ]] || ZSD_AN_OPTIONS_FACT[$f/scond]=1
    else
        # the first reason stays when the block is local already
        [[ $1 == s && ${ZSD_AN_OPTIONS_FACT[$f/scope]} == [Lks] ]] || ZSD_AN_OPTIONS_FACT[$f/scope]=$1
        ZSD_AN_OPTIONS_FACT[$f/scond]=
    fi
}

# Note the facts of the command $1 with the words args in the block $2 of the entity key.
# $3 = 1: the command is conditional, $4 = 1: the block is, $5 = 1: it follows "command"
zsd-an-options-command() {
    local cmd=$1 f="$key $2" nul=$'\0' kind a b t k
    integer cond=$3
    local -a W WK EV
    for t in "${args[@]}"; do
        if [[ $t != *[\$\`]* ]]; then
            W+=( "${(Q)t}" ) WK+=( lit )
        elif zsd-an-options-condlit "$t"; then
            W+=( "${reply[@]}" ) WK+=( "${(@)reply/*/$REPLY}" )
        else
            W+=( "$t" ) WK+=( unk )
        fi
    done
    case $cmd in
        (setopt) zsd-an-options-setopt 1 ;;
        (unsetopt) zsd-an-options-setopt 0 ;;
        (set) zsd-an-options-set ;;
        (emulate) zsd-an-options-emulate ;;
        (options*) EV=( unk run '' ) ;;
    esac
    (( ${#EV} )) || return
    if (( $5 )); then
        # "command" finds no builtin unless posixbuiltins is set
        EV=( unk posix "${args[*]}" ) cmd="command $cmd"
    fi
    if (( ! ${+ZSD_AN_OPTIONS_FACT[$f/outer]} )); then
        ZSD_AN_OPTIONS_FACT[$key]+="$2 "
        ZSD_AN_OPTIONS_FACT[$f/outer]=$4
    fi
    for kind a b in "${(@)EV}"; do
        case $kind in
            (emu)
                t=${b[2,-1]} k="$f/emu $cond$a"
                # an equal call is listed once
                if (( ! ${+ZSD_AN_OPTIONS_FACT[$k]} )); then
                    ZSD_AN_OPTIONS_FACT[$k]=1
                    ZSD_AN_OPTIONS_FACT[$f/emu]+=${ZSD_AN_OPTIONS_FACT[$f/emu]:+t:, $nul}c:$a$nul${t:+t:$t$nul}
                    (( cond )) && ZSD_AN_OPTIONS_FACT[$f/emu]+="t: (conditional)$nul"
                fi
                [[ $b[1] == c ]] && continue
                zsd-an-options-scope $b[1] ${cond:#0}
                ;;
            (set|unset)
                t=${${b/keep/kept if on}/cond/conditional}
                [[ -z $t ]] && (( cond )) && t=conditional
                k=$f/$kind/$a
                if (( ! ${+ZSD_AN_OPTIONS_FACT[$k]} )); then
                    ZSD_AN_OPTIONS_FACT[$f/$kind]+="$a "
                    ZSD_AN_OPTIONS_FACT[$k]=$t
                fi
                # the tag stays only when every occurrence has one
                [[ -z $t ]] && ZSD_AN_OPTIONS_FACT[$k]=
                [[ $a == localoptions ]] && zsd-an-options-scope $kind[1] "$b${cond:#0}"
                ;;
            (unk)
                k=$f/unk/$a t="$cmd${b:+ $b}"
                (( ${+ZSD_AN_OPTIONS_FACT[$k]} )) || ZSD_AN_OPTIONS_FACT[$f/causes]+="$a "
                [[ $nul${ZSD_AN_OPTIONS_FACT[$k]} == *$nul$t$nul* ]] || ZSD_AN_OPTIONS_FACT[$k]+=$t$nul
                ;;
        esac
        ZSD_AN_OPTIONS_FACT[$f/real]=1
    done
}

# Status 0 when the word at $1 follows "&&" or "||" in its list
zsd-an-options-chained() {
    integer x
    for (( x = $1 - 1; x >= 1; x-- )); do
        [[ $toks[x] == ('&&'|'||') ]] && return 0
        [[ $toks[x] == (';'|'{'|then|do|else|elif) ]] && return 1
    done
    return 1
}

# ctx = the block of the word at $1; outer, inner = 1 when the block, the word in it, runs
# conditionally. Status 1: the word is in a named function, which is its own entity
zsd-an-options-ctx() {
    integer j
    ctx=$base inner=$binner outer=$bouter
    for (( j = 1; j <= ${#stack}; j++ )); do
        if [[ $stack[j] == fn ]]; then
            return 1
        elif [[ $stack[j] == *'#'* ]]; then
            ctx+=/$stack[j]
            (( outer = outer | inner | scond[j], inner = 0 ))
        else
            (( inner = inner | scond[j] ))
        fi
    done
    zsd-an-options-chained $1 && inner=1
    return 0
}

# Walk the marked text $1, which stands in the block $2. $3 = 1: that block is conditional,
# $4 = 1: the text in it is. Status 1 when the blocks do not match.
# shortcut: "if", a loop or "a && b" with a "|" or "&" after it counts as the block it
# stands in, give it a subshell block when a file needs it
zsd-an-options-walk() {
    local base=$2 t p cmd text ctx f
    integer bouter=$3 binner=$4 i j n inner outer skip=0 pat=0 cond
    local -a toks stack scond args match mbegin mend
    zsd-an-chunks "$1"
    for t in "${ZSD_AN_WORDS[@]}"; do
        toks+=( ${(ps:\0:)t} ';' )
    done
    n=${#toks}
    for (( i = 1; i <= n; i++ )); do
        t=$toks[i] p=$toks[i-1]
        # the words of a condition, an array and a case pattern are no command words
        if (( skip == 1 )); then
            [[ $t == ']]' ]] && skip=0
        elif (( skip == 2 )); then
            [[ $t == ')' ]] && skip=0
        elif (( pat )); then
            [[ $t == '(' ]] && (( pat++ ))
            [[ $t == ')' ]] && (( pat-- ))
        elif [[ $t == '[[' ]]; then
            skip=1
        elif [[ $t == options(|+)=\( && $own -eq 0 && ( -z $p || -n ${ZSD_AN_OPTIONS_SEP[(re)$p]} ) ]]; then
            # options=( name on ... )
            skip=2 args=()
            zsd-an-options-ctx $i || continue
            for (( j = i + 1; j < n; j++ )); do
                [[ $toks[j] == ')' ]] && break
                args+=( "$toks[j]" )
            done
            if [[ " ${args[*]} " != ' '([[:IDENT:]]##' '(on|off)' ')## ]]; then
                cmd="$t ${args[*]} )" args=()
                zsd-an-options-command "$cmd" $ctx $inner $outer 0
                continue
            fi
            for t p in "${args[@]}"; do
                args=( $t ) cmd=setopt
                [[ $p == off ]] && cmd=unsetopt
                zsd-an-options-command $cmd $ctx $inner $outer 0
            done
            continue
        elif [[ $t == *'=(' ]]; then
            skip=2
        elif [[ $t == '(' && ( -z $p || $p == ';' ) && $toks[i+1] != ';' ]]; then
            pat=1
        fi
        if (( skip || pat )) && [[ $t != *('$('|'`'|'<('|'>(')* ]]; then
            continue
        elif [[ $t == '{' ]]; then
            if [[ $p == '()' ]]; then
                if [[ -z $toks[i-2] || -n ${ZSD_AN_OPTIONS_SEP[(re)$toks[i-2]]} ]]; then
                    zsd-an-options-chained $(( i - 1 ))
                    scond+=( $(( ! $? )) ) stack+=( "anon#$(( ++blk ))" )
                else
                    stack+=( fn ) scond+=( 0 )
                fi
            elif [[ -z $p || $p == ('&&'|'||') || -n ${ZSD_AN_OPTIONS_SEP[(re)$p]} ]]; then
                # the end of the group tells whether it runs in another shell
                j=$i cond=0
                while (( ++j <= n )); do
                    [[ $toks[j] == '{' ]] && (( cond++ ))
                    [[ $toks[j] == '}' ]] && (( cond-- == 0 )) && break
                done
                while (( ++j <= n )) && [[ -z ${ZSD_AN_OPTIONS_END[(re)$toks[j]]} ]]; do :; done
                [[ $p == ('&&'|'||') ]]
                scond+=( $(( ! $? )) )
                if [[ $p == coproc || $toks[j] == $~ZSD_AN_OPTIONS_FORK ]]; then
                    stack+=( "subsh#$(( ++blk ))" )
                else
                    stack+=( brace )
                fi
            fi
        elif [[ $t == '}' ]]; then
            [[ ${stack[-1]} == ((anon|subsh)'#'*|fn|brace) ]] || return 1
            stack[-1]=() scond[-1]=()
        elif [[ $t == '(' && $toks[i+1] == ';' && ( -z $p || -n ${ZSD_AN_OPTIONS_SEP[(re)$p]} ) ]]; then
            # a "(" before a line end opens a subshell
            zsd-an-options-chained $i
            scond+=( $(( ! $? )) ) stack+=( "subsh#$(( ++blk ))" )
        elif [[ $t == ')' && $p == ';' && ${stack[-1]} == subsh'#'* ]]; then
            stack[-1]=() scond[-1]=()
        elif [[ $t == (if|while|until|for|repeat|select|case) && ( -z $p || -n ${ZSD_AN_OPTIONS_SEP[(re)$p]} ) ]]; then
            # the first condition of if, while and until always runs
            [[ $t == (if|while|until) ]]
            stack+=( kw ) scond+=( $? )
        elif [[ $t == (then|do) && ${stack[-1]} == kw ]]; then
            scond[-1]=1
        elif [[ $t == (fi|done|esac) && $p == ';' ]]; then
            [[ ${stack[-1]} == kw ]] || return 1
            stack[-1]=() scond[-1]=()
        elif [[ $t == __zsd_o__ ]]; then
            cmd=$toks[i+1] args=()
            for (( j = i + 2; j <= n; j++ )); do
                [[ -n ${ZSD_AN_OPTIONS_END[(re)$toks[j]]} ]] && break
                args+=( "$toks[j]" )
            done
            zsd-an-options-ctx $i || continue
            [[ $p == coproc || $toks[j] == $~ZSD_AN_OPTIONS_FORK ]] && ctx+="/subsh#$(( ++blk ))"
            if [[ $cmd == eval ]]; then
                # eval runs a literal text in place. A text that does not parse is a
                # run-time value: nothing is said about it
                [[ ${args[1]} == -- ]] && args[1]=()
                text=${(j: :)${(@Q)args}}
                [[ $text == *(set|emulate)* ]] && zsd-an-deparse "$text" $ZSD_AN_OPTIONS_MARK &&
                    zsd-an-options-walk "$REPLY" $ctx $outer $inner
                (( i = j - 1 ))
            else
                [[ $p == command ]]
                zsd-an-options-command $cmd $ctx $inner $outer $(( ! $? ))
            fi
        elif [[ $t == (#b)options\[([^\]]##)\]=(*) && $own -eq 0 && ( -z $p || -n ${ZSD_AN_OPTIONS_SEP[(re)$p]} ) ]]; then
            args=( "$match[1]" ) cmd=setopt
            case ${(Q)match[2]} in
                (on) ;;
                (off) cmd=unsetopt ;;
                (*) args=() cmd=$t ;;
            esac
            zsd-an-options-ctx $i && zsd-an-options-command "$cmd" $ctx $inner $outer 0
        elif [[ $t == return && ( -z $p || -n ${ZSD_AN_OPTIONS_SEP[(re)$p]} ) ]]; then
            zsd-an-options-ctx $i || continue
            f="$key $ctx"
            [[ -n ${ZSD_AN_OPTIONS_FACT[$f/real]} ]] && ZSD_AN_OPTIONS_FACT[$f/left]+=${ZSD_AN_OPTIONS_FACT[$f/scope]:-.}
        elif [[ $t == '('*')' && $t == *__zsd_o__* ]]; then
            # the lexer reads a subshell after a case pattern as one word
            zsd-an-options-ctx $i &&
                zsd-an-options-walk "${t[2,-2]}" "$ctx/subsh#$(( ++blk ))" $(( outer | inner )) 0
        elif [[ $t == *(setopt|emulate|set[[:space:]]##[-+])* && $t == (*('$('|'`'|'<('|'>(')*|'=('*) ]]; then
            # shortcut: substitutions in here-document text are not read, read
            # ZSD_AN_HSUB when a file changes options there
            zsd-an-options-ctx $i && zsd-an-embedded "$t" || continue
            for text in "${reply[@]}"; do
                zsd-an-deparse "$text" $ZSD_AN_OPTIONS_MARK &&
                    zsd-an-options-walk "$REPLY" "$ctx/subsh#$(( ++blk ))" $(( outer | inner )) 0
            done
        fi
    done
    (( ! ${#stack} ))
}

# shortcut: the bodies of several definitions of one name are read as one body, split
# them at the line ": __zsdB__" when a file needs it
zsd-an-options-scan() {
    local key=$1 text=${ZSD_AN_TEXT[$1]} fail="$1 fail" w m MATCH REPLY
    local -a match mbegin mend reply mark
    integer blk=0 own=0
    mark=( $ZSD_AN_OPTIONS_MARK )
    [[ $text == *(set|emulate|eval|options(\[|(|+)=\())* ]] || return 0
    # a local parameter "options" is no option table
    [[ $text == (|*[[:space:]])(local|typeset|declare|private)[[:blank:]]([^$'\n']#[[:blank:]]|)options(|[=[:space:]]*) ]] && own=1
    # the parser marks a word as written: \setopt and 'setopt' need marks of their own
    if [[ $text == *[\\\'\"](builtin|command|noglob|exec|setopt|unsetopt|set|emulate|eval)[\'\"[:space:]]* ]]; then
        zsd-an-chunks "$text"
        for w in ${(u)${(ps:\0:)${(pj:\0:)ZSD_AN_WORDS}}}; do
            [[ $w == *[\\\'\"]* && $w != *=* ]] || continue
            m=${(M)ZSD_AN_OPTIONS_MARK:#${(b)${(Q)w}}=*}
            [[ -n $m ]] && mark+=( "$w=${m#*=}" )
        done
    fi
    if ! zsd-an-deparse "$text" $mark; then
        ZSD_AN_OPTIONS_FACT[$fail]='the text does not parse with the option markers'
    elif [[ $REPLY == *(__zsd_o__|setopt|emulate|set[[:space:]]##[-+]|options(\[|(|+)=\())* ]] && ! zsd-an-options-walk "$REPLY" . 0 0; then
        ZSD_AN_OPTIONS_FACT[$fail]='the blocks of the text are not understood'
    fi
    return 0
}

# segs = the facts of the block $1 as row segments, an empty element after each fact:
# emulate calls, options set, options unset, Unknown words, scope.
# $2 = function, body, anon or subsh
zsd-an-options-facts() {
    local f=$1 s=${ZSD_AN_OPTIONS_FACT[$1/scope]} lab=': ' fact o sep tag
    segs=()
    if [[ -n ${ZSD_AN_OPTIONS_FACT[$f/emu]} ]]; then
        segs=( 't:emulate: ' ${(ps:\0:)ZSD_AN_OPTIONS_FACT[$f/emu]} '' )
    fi
    if [[ $2 == (anon|subsh) ]]; then
        # one short row for the whole block: no label, no note on the reset
        lab=' ' segs=( "${(@)segs:#t:(emulate: | \(resets*)}" )
    fi
    for fact in set unset; do
        [[ -n ${ZSD_AN_OPTIONS_FACT[$f/$fact]} ]] || continue
        segs+=( "t:$fact$lab" )
        sep=
        for o in ${=ZSD_AN_OPTIONS_FACT[$f/$fact]}; do
            tag=${ZSD_AN_OPTIONS_FACT[$f/$fact/$o]}
            # zsh restores some options at every return, and two never
            if [[ $2 == (function|anon) ]]; then
                if [[ $s != [Lks] && $o == (xtrace|printexitvalue|localloops|warnnestedvar) ]]; then
                    tag+=${tag:+, }'restored at return'
                elif [[ $s == [Lks] && $o == (privileged|restricted) ]]; then
                    tag+=${tag:+, }'not restored'
                fi
            fi
            segs+=( $sep c:$o ${tag:+"t: ($tag)"} )
            sep='t:, '
        done
        segs+=( '' )
    done
    for fact in ${=ZSD_AN_OPTIONS_FACT[$f/causes]}; do
        segs+=( "t:Unknown (${ZSD_AN_OPTIONS_CAUSE[$fact]}): " )
        sep=
        for o in ${(ps:\0:)ZSD_AN_OPTIONS_FACT[$f/unk/$fact]}; do
            segs+=( $sep "c:$o" )
            sep='t:, '
        done
        segs+=( '' )
    done
    # a subshell keeps every change to itself
    [[ -n ${ZSD_AN_OPTIONS_FACT[$f/real]} && $2 != subsh ]] || return 0
    if [[ $2 == body ]]; then
        segs+=( 't:scope: changes stay in the shell that sources the file' )
    elif [[ $s == '?' ]]; then
        segs+=( 't:scope: Unknown (the ' c:emulate 't: call is computed at run time)' )
    elif [[ $2 == anon ]]; then
        # localoptions of the code around it holds inside as well
        o=${f##* }
        while [[ -z $s && $o == */* ]]; do
            o=${o%/*}
            [[ -n ${ZSD_AN_OPTIONS_FACT[${f% *} $o/scond]} ]] || s=${ZSD_AN_OPTIONS_FACT[${f% *} $o/scope]}
        done
        [[ $s == [Lks] ]] && segs+=( 't:local to it' ) || segs+=( 't:not scoped' )
    elif [[ $s == [Lks] ]]; then
        segs+=( 't:scope: local to the function (' "c:${ZSD_AN_OPTIONS_WHY[$s]}" 't:)' )
    elif [[ $s == n ]]; then
        segs+=( 't:scope: not scoped (' c:emulate 't: without ' c:-L 't:): changes stay after return' )
    elif [[ $s == u ]]; then
        segs+=( 't:scope: not scoped (' c:localoptions 't: is unset): changes stay after return' )
    else
        # a function that leaves localoptions alone returns with the caller's setting
        segs+=( 't:scope: not scoped by this function: changes stay after return unless the caller has '
            c:localoptions 't: on' )
    fi
    [[ -n ${ZSD_AN_OPTIONS_FACT[$f/scond]} && $2 != body ]] &&
        segs+=( 't:. A conditional command also changes ' c:localoptions )
    if [[ $2 == function ]]; then
        if [[ $s == [Lks] && ${ZSD_AN_OPTIONS_FACT[$f/left]} == *[^Lks]* ]]; then
            segs+=( 't:. An earlier return keeps the changes' )
        elif [[ $s != [Lks] && ${ZSD_AN_OPTIONS_FACT[$f/left]} == *[Lks]* ]]; then
            segs+=( 't:. An earlier return takes them back' )
        fi
    fi
    segs+=( '' )
}

# Rows: the facts of the entity itself, then one row for each anonymous function or
# subshell that changes options. Blocks with the same facts share a row
zsd-an-options-emit() {
    local key=$1 nul=$'\0' b s
    local -a segs out row blocks flags
    integer i
    local -a times
    if [[ -n ${ZSD_AN_OPTIONS_FACT[$key fail]} ]]; then
        zsd-an-row $key Options "t:Unknown (${ZSD_AN_OPTIONS_FACT[$key fail]})"
        return
    fi
    b=function
    [[ ${ZSD_AN_KIND[$key]} == body ]] && b=body
    zsd-an-options-facts "$key ." $b
    out=( "${(@)segs}" )
    for b in ${=ZSD_AN_OPTIONS_FACT[$key]}; do
        [[ $b == . ]] && continue
        s='in anonymous function'
        [[ $b == *subsh'#'[0-9]## ]] && s='in subshell'
        [[ $b == *subsh*anon'#'[0-9]## ]] && s+=' in subshell'
        zsd-an-options-facts "$key $b" ${${b##*/}%%'#'*}
        # first character: 1 when the block is conditional
        s=${ZSD_AN_OPTIONS_FACT[$key $b/outer]}$s$nul${(pj:\0:)${(@)segs[1,-2]/#%/t:; }}
        i=${blocks[(ie)$s]}
        (( i > ${#blocks} )) && blocks+=( "$s" )
        (( times[i]++ ))
    done
    for (( i = 1; i <= ${#blocks}; i++ )); do
        s=${blocks[i]} flags=()
        (( times[i] > 1 )) && flags+=( "$times[i] times" )
        [[ $s == 1* ]] && flags+=( conditional )
        out+=( "t:${${s%%$nul*}[2,-1]}${flags:+ (${(j:, :)flags})}: " ${(ps:\0:)${s#*$nul}} '' )
    done
    (( ${#out} )) || out=( t:none '' )
    for s in "${(@)out}"; do
        if [[ -n $s ]]; then
            row+=( "$s" )
        else
            zsd-an-row $key Options "${(@)row}"
            row=()
        fi
    done
}

# vim: set expandtab filetype=zsh shiftwidth=4 softtabstop=4 tabstop=4:

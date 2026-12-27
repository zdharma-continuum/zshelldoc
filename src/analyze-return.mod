# This file is double-licensed under GPLv3 and MIT (see LICENSE file)
#
# Return field of zsd-analyze: status codes, stdout, REPLY and reply, the other
# parameters that an entity sets, and the header comment lines "$NAME - text".
#
# The scanner reads the text that zsh prints back, never the source: one statement per
# line, one tab per nesting level, "{" last and "}" first on a line. It walks
# ZSD_AN_FILETEXT and not the entity texts: only the file text shows where each
# definition of a name starts and ends, and a redirection after its closing brace.
# Generated and autoload entities come from ZSD_AN_TEXT.
#
# The functions from zsd-an-return-ev to zsd-an-return-text share the state that the last
# one declares: the events (ev_*), the stack of open blocks (st_*) and the current position.
# An event has a kind and the data a, b, c:
#   return, exit   the words after it, the separator before it, the keyword or "{" before it
#   out    print, echo or printf; stdout, fd:N, var:NAME or other; opt or first when a
#          run-time word is an option word or the first operand
#   cmd    command word, its precommand modifiers, its first five arguments
#   run    eval or source
#   asg    name; "= scalar", "+= array", "= read" and the like, " elem" with a subscript;
#          subscript, blank, value
#   arith  name, operator, subscript
#   pexp   name, flags, operator and subscript of ${name::=word}
#   decl   name or run-time word; command and flags; noval, dynamic or "val <form> <value>"
#   fnend  1 when a definition always ends in a return

# facts of an entity, by key. FALL is set for every entity that has facts. A subkey is
# "<key>/<parameter name>". Lists are joined by \x1e, the parts of an item by \x1f
typeset -gA ZSD_AN_RETURN_FALL ZSD_AN_RETURN_BAD ZSD_AN_RETURN_CODES ZSD_AN_RETURN_OUT
typeset -gA ZSD_AN_RETURN_UNK ZSD_AN_RETURN_CALLS ZSD_AN_RETURN_NAMES ZSD_AN_RETURN_FORMS
typeset -gA ZSD_AN_RETURN_MAYBE ZSD_AN_RETURN_INDIR
# not empty: run-time code, command words or names in the entity can assign any parameter
typeset -gA ZSD_AN_RETURN_OPEN
# after all scans: stdout class (yes, unknown, no), and REPLY or reply left by a callee
typeset -gA ZSD_AN_RETURN_CLASS ZSD_AN_RETURN_VIA
# kinds that the declarations of a name give, by name and by "<file>/<name>": global ones
# and local ones. POOL: the forms of all assignments to a name that is not local
typeset -gA ZSD_AN_RETURN_GDK ZSD_AN_RETURN_LDK ZSD_AN_RETURN_POOL

# an "&" in a pattern does not parse inside [[ ]]: these stay in parameters.
# The lexer spells "&>>" as ">>&" and "&>>|" as ">>&|"
typeset -g ZSD_AN_RETURN_REDIR='[0-9]#(\>\>[&]\||\>\>[&]|\>\>\||\>\>|\>\||\>[&]|\>|[&]\>\>\||[&]\>\>|[&]\>\||[&]\>|\<\<\<|\<\<-|\<\<|\<[&]|\<\>|\<)'
typeset -g ZSD_AN_RETURN_SEP='([&][&]|\|\||\||\|[&]|[&]|[&]\||[&]!|;)'
typeset -g ZSD_AN_RETURN_BG='(\||\|[&]|[&]|[&]\||[&]!)'
# two-character operators in brackets: with a backslash they do not match after ${~...}
typeset -g ZSD_AN_RETURN_ARIOP='([*][*]=|[<][<]=|[>][>]=|[&][&]=|[|][|]=|[\^][\^]=|[-+*/%&|^]=|=)'

# builtins and stdout: s = writes nothing, l = lists when it gets no operand,
# w = writes, p = can write. A declaration comes here in its list form only.
# Not here: rm, mkdir, sync, cap, clone and so on, builtins only after a zmodload
typeset -gA ZSD_AN_RETURN_BUILTIN
ZSD_AN_RETURN_BUILTIN=( : s true s false s break s continue s shift s unset s unfunction s
    unalias s rehash s wait s zparseopts s sysopen s zsystem s zcompile s logout s
    bye s getopts s let s test s '[' s disable l enable l trap l zformat s zle s kill s
    emulate l setopt l unsetopt l set l autoload l zmodload l hash l alias l sched l
    bindkey l zstyle l type w which w where w pwd w dirs w cd p pushd p popd p
    functions p whence p zpty p vared p strftime p zstat p stat p fc p history p jobs p
    limit p ulimit p times p echotc p echoti p zcurses p local p typeset p declare p
    integer p float p readonly p export p private p
    chdir p bg p fg p r p log p getln p compctl p zregexparse p ttyctl l umask l
    disown s pushln s suspend s unhash s unlimit s compadd s compset s compcall s
    comparguments s compdescribe s compfiles s compgroups s compquote s comptags s
    comptry s compvalues s pcre_compile s pcre_study s pcre_match s syserror s sysseek s
    zselect s zsetattr s zdelattr s zf_chgrp s zf_chmod s zf_chown s zf_ln s zf_mkdir s
    zf_mv s zf_rm s zf_rmdir s zf_sync s zprof l sysread p syswrite p zgetattr p
    zlistattr p zsocket p ztcp p zftp p )

# parameters whose kind the zsh manual fixes
typeset -gA ZSD_AN_RETURN_SPECIAL
ZSD_AN_RETURN_SPECIAL=( path array fpath array cdpath array manpath array module_path array
    mailpath array fignore array psvar array pipestatus array match array
    mbegin array mend array dirstack array funcstack array precmd_functions array
    preexec_functions array chpwd_functions array periodic_functions array
    zshaddhistory_functions array zshexit_functions array zsh_directory_name_functions array
    functions associative dis_functions associative functions_source associative
    aliases associative galiases associative saliases associative options associative
    commands associative parameters associative modules associative builtins associative
    nameddirs associative userdirs associative history associative widgets associative
    registers associative compstate associative region_highlight array killring array
    MBEGIN integer MEND integer OPTIND integer SECONDS integer RANDOM integer
    LINENO integer ERRNO integer COLUMNS integer LINES integer HISTSIZE integer
    SAVEHIST integer FUNCNEST integer SHLVL integer UID integer EUID integer GID integer
    EGID integer CURSOR integer CURRENT integer MARK integer HISTNO integer
    NUMERIC integer REGION_ACTIVE integer UNDO_LIMIT_NO integer YANK_START integer
    YANK_END integer )

# why stdout is Unknown, as the row prints it
typeset -gA ZSD_AN_RETURN_CAUSE
ZSD_AN_RETURN_CAUSE=( ext 'external command' und 'external or undefined command'
    dyn 'run-time command word' can 'builtin that can print' run 'code read at run time'
    fd 'output to a run-time file descriptor' callee 'callee' )

# One event: $1 kind, $2 $3 $4 its data, $5 where fd 1 of the statement goes
zsd-an-return-ev() {
    (( nev++ ))
    ev_kind[nev]=$1 ev_a[nev]=$2 ev_b[nev]=$3 ev_c[nev]=$4 ev_fate[nev]=${5:-out}
    ev_sub[nev]=$(( cursub | subnow )) ev_path[nev]=$curpath$condid ev_own[nev]=$curown
    ev_alw[nev]=$curalw
}

# curpath = ids of the open blocks from the innermost definition on. cursub = 1 in "( )",
# curalw = 1 behind "always"
zsd-an-return-recalc() {
    integer i
    curpath= cursub=0 curalw=0
    for (( i = ${#st_kind}; i >= 1; i-- )); do
        [[ -n ${st_id[i]} ]] && curpath=${st_id[i]}:$curpath
        [[ ${st_kind[i]} == (fn|anon) ]] || (( curalw |= st_alw[i] ))
        [[ ${st_kind[i]} == fn ]] && break
        [[ ${st_kind[i]} == subsh ]] && cursub=1
    done
}

# Open a block: $1 kind, $2 depth, $3 id for the path, $4 = 1: a "{" or an "if" that
# always runs
zsd-an-return-push() {
    st_kind+=( $1 ) st_depth+=( $2 ) st_id+=( "$3" ) st_first+=( $(( nev + 1 )) )
    st_own+=( "$curown" ) st_ret+=( 0 ) st_all+=( 1 ) st_else+=( 0 ) st_unc+=( ${4:-0} )
    # co: set by the statement that opens the block after "coproc"
    st_co+=( ${co:-0} ) st_alw+=( 0 )
}

# Close the innermost block. $1 = where its fd 1 goes, $2 = 1: it runs in a subshell.
# Both reach the events of the block that belong to the same entity
zsd-an-return-pop() {
    integer e=${st_first[-1]} i sub=$2 fin=0
    local k=${st_kind[-1]} owner=${st_own[-1]} f=$1
    # a coprocess is another shell, and its output goes to its pipe
    (( st_co[-1] )) && f=pipe sub=1
    [[ $k == if ]] && (( st_unc[-1] && st_all[-1] && st_ret[-1] && st_else[-1] && ! sub )) && fin=1
    [[ $k == brace ]] && (( st_unc[-1] && st_ret[-1] && ! sub )) && fin=1
    if [[ $k == (fn|top) ]]; then
        zsd-an-return-ev fnend ${st_ret[-1]}
        owner=$curown curown=${st_own[-1]}
    fi
    if [[ ( -n $f && $f != out ) || $sub -eq 1 || ${#fds} -gt 1 ]]; then
        for (( i = e; i <= nev; i++ )); do
            [[ ${ev_own[i]} == "$owner" ]] || continue
            if [[ ${ev_kind[i]} == out && ${ev_b[i]} == fd:* && -n ${fds[${ev_b[i]#fd:}]} ]]; then
                ev_fate[i]=${fds[${ev_b[i]#fd:}]} ev_b[i]=stdout
            elif [[ -n $f && $f != out && ${ev_fate[i]} == out ]]; then
                ev_fate[i]=$f
            elif [[ ${ev_fate[i]} == fd:* && -n ${fds[${ev_fate[i]#fd:}]} ]]; then
                ev_fate[i]=${fds[${ev_fate[i]#fd:}]}
            fi
            (( sub )) && ev_sub[i]=1
        done
    fi
    st_kind[-1]=() st_depth[-1]=() st_id[-1]=() st_first[-1]=() st_own[-1]=()
    st_ret[-1]=() st_all[-1]=() st_else[-1]=() st_unc[-1]=() st_co[-1]=() st_alw[-1]=()
    (( fin && ${#st_ret} )) && st_ret[-1]=1
    zsd-an-return-recalc
}

# $1 = "name=value", "name+=value" or "name[key]=value": sets a_name a_sub a_op a_val
zsd-an-return-asg() {
    local rest c
    integer i d=0
    local -a match mbegin mend
    [[ $1 == (#b)([A-Za-z_][A-Za-z0-9_]#|[0-9]##)(*) ]] || return 1
    a_name=$match[1] rest=$match[2] a_sub=
    if [[ $rest == \[* ]]; then
        for (( i = 1; i <= ${#rest}; i++ )); do
            c=$rest[i]
            [[ $c == '[' ]] && (( d++ ))
            [[ $c == ']' ]] && (( --d == 0 )) && break
        done
        (( i > ${#rest} )) && return 1
        a_sub=$rest[1,i] rest=$rest[i+1,-1]
    fi
    if [[ $rest == '+='* ]]; then
        a_op='+=' a_val=$rest[3,-1]
    elif [[ $rest == '='* ]]; then
        a_op='=' a_val=$rest[2,-1]
    else
        return 1
    fi
}

# Assignments in the arithmetic text $1. A subscript is opaque: OPTS[opt_-q,--quiet]
# holds no decrement of "quiet"
zsd-an-return-arith() {
    local t=$1 id='([A-Za-z_][A-Za-z0-9_]#)'
    # the greedy match finds the last assignment first
    local -a match mbegin mend hits
    local REPLY
    integer i
    # a substitution assigns nothing here, nested arithmetic does
    while [[ $t == (#b)(*)(\$\(*) ]]; do
        zsd-an-endof "$match[2]"
        case $? in
            (0) t="$match[1] 0 ${match[2][REPLY+1,-1]}" ;;
            (2) t="$match[1] (${match[2][4,REPLY-2]}) ${match[2][REPLY+1,-1]}" ;;
            (*) return ;;
        esac
    done
    t=${t//\`[^\`]#\`/ 0 }
    while [[ $t == (#b)(*)'${'[^{}]#'}'(*) ]]; do
        t="$match[1] 0 $match[2]"
    done
    t=${t//\$[#+]#[A-Za-z_0-9]##/ 0 }
    # innermost first, so a subscript inside a subscript goes as well
    while [[ $t == (#b)(*)\[[^\[\]]#\](*) ]]; do
        t=$match[1]$'\x01'$match[2]
    done
    t=${t//$'\x01'/[]}
    while [[ $t == (#b)(*)(++|--)[[:space:]]#${~id}(\[\]|)(*) ]]; do
        hits=( $match[3] "pre$match[2]" "$match[4]" "${hits[@]}" )
        t="$match[1] 0 $match[5]"
    done
    while [[ $t == (#b)(|*[^A-Za-z0-9_])${~id}(\[\]|)[[:space:]]#(++|--)(*) ]]; do
        hits=( $match[2] "post$match[4]" "$match[3]" "${hits[@]}" )
        t="$match[1] 0 $match[5]"
    done
    while [[ $t == (#b)(|*[^A-Za-z0-9_])${~id}(\[\]|)[[:space:]]#${~ZSD_AN_RETURN_ARIOP}(|[^=]*) ]]; do
        # 1.5, EPOCHREALTIME and most math functions make a float
        [[ ${match[5]%%,*} == *([0-9].|.[0-9]|EPOCHREALTIME|[A-Za-z0-9_]\()* && ${match[5]%%,*} != *(int|abs)\(* ]] && match[4]=float
        hits=( $match[2] "$match[4]" "$match[3]" "${hits[@]}" )
        t="$match[1] 0 $match[5]"
    done
    for (( i = 1; i <= ${#hits}; i += 3 )); do
        zsd-an-return-ev arith "${hits[i]}" "${hits[i+1]}" "${hits[i+2]}"
    done
}

# wtext[$1] is "(": wend = index of the paren that closes it
zsd-an-return-paren() {
    integer j=$1 d=0 n=${#wtext}
    while (( j <= n )); do
        case $wtext[j] in
            (\\)
                (( j++ )) ;;
            (\')
                (( j++ ))
                while (( j <= n )) && [[ $wtext[j] != \' ]]; do
                    (( j++ ))
                done ;;
            (\")
                (( j++ ))
                while (( j <= n )) && [[ $wtext[j] != \" ]]; do
                    if [[ $wtext[j] == \\ ]]; then
                        (( j++ ))
                    elif [[ $wtext[j,j+1] == '$(' ]]; then
                        zsd-an-return-paren $(( j + 1 ))
                        j=$wend
                    fi
                    (( j++ ))
                done ;;
            ('(')
                (( d++ )) ;;
            (')')
                (( --d == 0 )) && break ;;
        esac
        (( j++ ))
    done
    wend=$j
}

# Assignments that the expansions of the word $1 make in the current shell:
# ${name=w}, ${name:=w}, ${name::=w} and arithmetic. Substitutions run in a subshell
zsd-an-return-word() {
    wtext=$1
    integer i=1 n=${#wtext} j d p sq=0 dq=0
    local c c2 flags pre name sub op
    local -a match mbegin mend
    [[ $wtext == '(('*'))' ]] && zsd-an-return-arith "${wtext[3,-3]}"
    while (( i <= n )); do
        c=$wtext[i]
        if (( sq )); then
            [[ $c == \' ]] && sq=0
            (( i++ ))
            continue
        fi
        case $c in
            (\\)
                (( i += 2 ))
                continue ;;
            (\')
                (( dq )) || sq=1 ;;
            (\")
                (( dq = ! dq )) ;;
            ('`')
                j=$(( i + 1 ))
                while (( j <= n )) && [[ $wtext[j] != '`' ]]; do
                    [[ $wtext[j] == \\ ]] && (( j++ ))
                    (( j++ ))
                done
                i=$j ;;
            ('<'|'>'|'=')
                if (( i == 1 )) && [[ $wtext[2] == '(' ]]; then
                    zsd-an-return-paren 2
                    i=$wend
                fi ;;
            ('$')
                c2=$wtext[i+1]
                if [[ $c2 == \' ]] && (( ! dq )); then
                    j=$(( i + 2 ))
                    while (( j <= n )) && [[ $wtext[j] != \' ]]; do
                        [[ $wtext[j] == \\ ]] && (( j++ ))
                        (( j++ ))
                    done
                    i=$j
                elif [[ $wtext[i+1,i+2] == '((' ]]; then
                    j=$(( i + 3 )) d=2
                    while (( j <= n && d > 0 )); do
                        [[ $wtext[j] == '(' ]] && (( d++ ))
                        [[ $wtext[j] == ')' ]] && (( d-- ))
                        (( j++ ))
                    done
                    zsd-an-return-arith "${wtext[i+3,j-3]}"
                    # the expansions inside the arithmetic are read as well
                    (( i += 2 ))
                elif [[ $c2 == '(' ]]; then
                    zsd-an-return-paren $(( i + 1 ))
                    i=$wend
                elif [[ $c2 == '{' ]]; then
                    p=$(( i + 2 )) flags= pre=
                    if [[ $wtext[p] == '(' ]]; then
                        for (( j = p + 1; j <= n; j++ )); do
                            [[ $wtext[j] == ')' ]] && break
                        done
                        flags=$wtext[p+1,j-1]
                        p=$(( j + 1 ))
                    fi
                    while [[ $wtext[p] == [-+\#=~^] ]]; do
                        pre+=$wtext[p]
                        (( p++ ))
                    done
                    if [[ $wtext[p,p+60] == (#b)([A-Za-z_][A-Za-z0-9_]#|[0-9]##)* ]]; then
                        name=$match[1] sub=
                        (( p += ${#name} ))
                        while [[ $wtext[p] == '[' ]]; do
                            d=0
                            for (( j = p; j <= n; j++ )); do
                                [[ $wtext[j] == '[' ]] && (( d++ ))
                                [[ $wtext[j] == ']' ]] && (( --d == 0 )) && break
                            done
                            sub+=$wtext[p,j]
                            p=$(( j + 1 ))
                        done
                        op=
                        if [[ $wtext[p,p+2] == '::=' ]]; then
                            op='::='
                        elif [[ $wtext[p,p+1] == ':=' ]]; then
                            op=':='
                        elif [[ $wtext[p] == '=' ]]; then
                            op='='
                        fi
                        [[ -n $op && $pre != *[-+\#]* ]] &&
                            zsd-an-return-ev pexp $name "$flags" "$op $sub"
                    fi
                    (( i++ ))
                fi ;;
        esac
        (( i++ ))
    done
}

# The same for the words $@. Most words cannot assign: they are not scanned
zsd-an-return-words() {
    local tok
    for tok; do
        # only "${name...=" and arithmetic with "=", "++" or "--" can assign
        [[ $tok == *(\$\{*=|\(\(*(=|++|--))* ]] && zsd-an-return-word "$tok"
    done
}

# REPLY = where fd 1 of a command goes, from its redirections (rd) and the separator $1
# after it: out, pipe, dyn (a descriptor named at run time), fd:N or away. fds[N] = the same
# for each descriptor that they set: in "3>&1 >file", fd 3 is the old fd 1
zsd-an-return-fate() {
    local op t n
    local -a match mbegin mend
    fds=( 1 out )
    [[ $1 == ('|'|'|&') ]] && fds[1]=pipe
    for op t in "${rd[@]}"; do
        [[ $op == (#b)([0-9]#)(*) ]]
        n=${match[1]:-1}
        if [[ $match[2] == ('&>'*|'>>&'*) ]]; then
            fds[1]=away fds[2]=away
        elif [[ $match[2] != '>'* ]]; then
            continue
        elif [[ $match[2] != '>&' ]]; then
            fds[$n]=away
        elif [[ $t == (\$*|\"\$*|\{*) ]]; then
            fds[$n]=dyn
        elif [[ $t == <-> ]]; then
            fds[$n]=${fds[$t]:-fd:$t}
        else
            fds[$n]=away
        fi
    done
    REPLY=${fds[1]}
}

# A simple command: $1 $2 = the separators around it, the rest = its words.
# shortcut: zparseopts, zstyle -s, zstat -A and getopts also store into a named parameter
# and assign nothing here, add them when a documented function returns a value that way
zsd-an-return-simple() {
    local prev=$1 next=$2
    shift 2
    local -a s words mods asn names
    s=( "$@" )
    integer i=1 n=${#s} j named=0 sure=0
    local tok cmd fate form x m fl w dest dyn arr
    rd=()
    while (( i <= n )) && zsd-an-return-asg "${s[i]}"; do
        if [[ $a_val == '(' ]]; then
            for (( j = i + 1; j <= n; j++ )); do
                [[ ${s[j]} == ')' ]] && break
            done
            asn+=( "$a_name" "$a_sub" "$a_op" array "${(j: :)s[i+1,j-1]}" )
            i=$(( j + 1 ))
        else
            form=scalar
            [[ $a_val == '('*')' ]] && form=array
            asn+=( "$a_name" "$a_sub" "$a_op" $form "$a_val" )
            (( i++ ))
        fi
    done
    while (( i <= n )); do
        # \return and "local" run the builtin, too
        [[ ${s[i]} == *[\$\`]* ]] || s[i]=${(Q)s[i]}
        case ${s[i]} in
            (builtin|noglob|nocorrect|-|exec)
                mods+=( ${s[i]} )
                (( i++ )) ;;
            (command)
                mods+=( command )
                (( i++ ))
                # command -v and -V print how the name resolves
                while [[ ${s[i]} == -[pvV]## ]]; do
                    [[ ${s[i]} == *[vV]* ]] && mods+=( query )
                    (( i++ ))
                done ;;
            (*)
                break ;;
        esac
    done
    while (( i <= n )); do
        tok=${s[i]}
        if [[ $tok == ${~ZSD_AN_RETURN_REDIR} ]]; then
            rd+=( "$tok" "${s[i+1]}" )
            (( i += 2 ))
        elif [[ $tok == \{[A-Za-z0-9_]##\} && ${s[i+1]} == ${~ZSD_AN_RETURN_REDIR} ]]; then
            # {name}< file stores the new descriptor in name
            [[ ${s[i+2]} == - || $tok == \{[0-9]##\} ]] || zsd-an-return-ev asg ${tok[2,-2]} '= fdvar'
            (( i += 3 ))
        else
            words+=( "$tok" )
            (( i++ ))
        fi
    done
    zsd-an-return-fate "$next"
    fate=$REPLY
    # "REPLY=x cmd": the old value comes back after the command
    if (( ${#words} )); then
        for (( j = 1; j <= ${#asn}; j += 5 )); do
            [[ ${asn[j]} == (REPLY|reply) ]] && mods+=( tmp:${asn[j]} )
        done
    fi
    cmd=${words[1]} m=${(j:,:)mods}
    if (( ! ${#words} )); then
        # no command: the assignments stay. With one, they last for the command only
        for (( j = 1; j <= ${#asn}; j += 5 )); do
            zsd-an-return-ev asg ${asn[j]} "${asn[j+2]} ${asn[j+3]}${asn[j+1]:+ elem}" \
                "${asn[j+1]} ${${asn[j+4]}[1,100]}"
            # "items[++n]=v" counts n up, "opts[--all]=1" is a key
            [[ ${asn[j+1]} == \[(\+\+[[:IDENT:]]##|[[:IDENT:]]##\+\+)\] ]] && zsd-an-return-arith "${asn[j+1][2,-2]}"
        done
        (( ! ${#asn} && ${#rd} )) && zsd-an-return-ev cmd '<redir-only>' "$m" "${(j: :)rd}" $fate
    fi
    zsd-an-return-words "${s[@]}"
    (( ${#words} )) || return 0
    # logout is no exit: outside a login shell it fails
    [[ $cmd == bye ]] && ! zsd-an-known bye "$rfile" && cmd=exit
    case $cmd in
        (return|exit)
            zsd-an-return-ev $cmd "${(j: :)words[2,-1]}" "$prev" "$firstctx"
            [[ -z $condid && $prev != ('|'|'|&') && $next != ${~ZSD_AN_RETURN_BG} ]] && st_ret[-1]=1 ;;
        (local|typeset|declare|integer|float|readonly|export|private)
            for (( j = 2; j <= ${#words}; j++ )); do
                w=${words[j]}
                [[ $w == (\"[-+A-Za-z_]*\"|\'[-+A-Za-z_]*\') ]] && w=${w[2,-2]}
                [[ $w == (-|--) ]] && continue
                if [[ $w == +*g* ]]; then
                    # "+g" makes a local, with -x as well
                    cmd=local
                elif [[ $w == [-+][A-Za-z]* ]]; then
                    fl+=${w[2,-1]}
                    # -F 3: the number belongs to the option
                    [[ $w == *[EFiLRZ] && ${words[j+1]} == <-> ]] && (( j++ ))
                elif zsd-an-return-asg "$w"; then
                    form=scalar
                    # the lexer splits name=() into "name=" "()", a later one into "name=(" ")"
                    if [[ -z $a_val && ${words[j+1]} == '()' ]]; then
                        form=array
                        (( j++ ))
                    elif [[ $a_val == '(' ]]; then
                        form=array
                        while (( ++j <= ${#words} )) && [[ ${words[j]} != ')' ]]; do
                            :
                        done
                    elif [[ $a_val == '('*')' ]]; then
                        form=array
                    fi
                    [[ $fl == *[fpm]* ]] || zsd-an-return-ev decl $a_name "$cmd -$fl" "val $form ${a_val[1,100]}"
                    (( named++ ))
                elif [[ $fl == *[fpm]* ]]; then
                    # function names, or names to print
                    continue
                elif [[ $fl == *T* ]] && (( named++ )); then
                    # the array of a tied pair, then its separator
                    (( named == 2 )) && zsd-an-return-ev decl "$w" "$cmd -a$fl" noval
                elif [[ $w == [A-Za-z_][A-Za-z0-9_]# ]]; then
                    zsd-an-return-ev decl $w "$cmd -$fl" noval
                else
                    # $1=$2: the name ends at the "="
                    [[ $w == (#b)(|\")((\$\{[^\}]#\}|\$|[^=\"\{\}\$\`\(]##)##)(|\")(|+)=* ]] && w=$match[2] sure=1
                    zsd-an-return-ev decl "$w" "$cmd -$fl" dynamic
                fi
            done
            # without a name that is sure to be there, or with -p or -f, the command lists:
            # an unquoted run-time word and a quoted list can expand to nothing
            { [[ $sure -eq 0 && -z ${words[2,-1]:#([-+]*|\$*|\`*|\"*@*)} ]] || [[ $fl == *[pfm]* && $cmd != (integer|float) ]] } &&
                zsd-an-return-ev cmd $cmd "$m" '' $fate ;;
        (print|echo|printf)
            dest=stdout
            if [[ $cmd != echo ]]; then
                for (( j = 2; j <= ${#words}; j++ )); do
                    w=${words[j]}
                    if [[ $w == (-|--) ]]; then
                        # a run-time word before "--" is an option word
                        [[ -n $dyn ]] && dyn=opt
                        break
                    elif [[ ( $w == \$* && $w != \$\'* ) || $w == \"\$* ]]; then
                        dyn=first
                        continue
                    fi
                    [[ $w == -* ]] || break
                    [[ $cmd == printf && $w != -v* ]] && break
                    if [[ $w == -[A-Za-z]#u* ]]; then
                        x=${w#-[A-Za-z]#u}
                        [[ -z $x ]] && x=${words[++j]}
                        [[ $x == 1 ]] || dest=fd:$x
                    elif [[ $w == -[A-Za-z]#v* ]]; then
                        x=${w#-[A-Za-z]#v}
                        [[ -z $x ]] && x=${words[++j]}
                        dest=var:$x
                    elif [[ $w == -[A-Za-z]#[sSzp][A-Za-z]# && $cmd == print ]]; then
                        dest=other
                    elif [[ $w == -[A-Za-z]#[CxXf] ]]; then
                        (( j++ ))
                    fi
                done
            fi
            # print -u3 x 3>&1
            [[ $dest == fd:* && -n ${fds[${dest#fd:}]} ]] && fate=${fds[${dest#fd:}]} dest=stdout
            zsd-an-return-ev out $cmd $dest "$dyn" $fate
            [[ $dest == var:[A-Za-z_][A-Za-z0-9_]# ]] && zsd-an-return-ev asg ${dest#var:} '= print-v' ;;
        (read)
            for (( j = 2; j <= ${#words}; j++ )); do
                w=${words[j]}
                if [[ $w == -?* ]]; then
                    # -u and -d take a word, -k and -t take a number when one follows. It can touch the letter
                    x=${w%%[ud]*}
                    [[ $x == *A* ]] && arr=A
                    # -e and -E print the words, and -e assigns nothing
                    [[ $x == *[eE]* ]] && zsd-an-return-ev out read stdout '' $fate
                    [[ $x == *e* ]] && fl=e
                    [[ $w == ${x}[ud] || ( $w == -[A-Za-z]#[kt] && ${words[j+1]} == <->(|.<->) ) ]] && (( j++ ))
                    continue
                fi
                # "?text" and ${(%):-"?text"} are a prompt, no name
                [[ $w == \$\{\(%\):-\"\?* ]] && continue
                w=${${(Q)w}%%\?*}
                [[ -n $w ]] || continue
                named=1
                # shortcut: a run-time name is not reported, add it to the indirect targets when it shows up
                [[ $w == [A-Za-z_][A-Za-z0-9_]# ]] && names+=( $w )
            done
            (( named )) || names=( ${${arr:+reply}:-REPLY} )
            [[ -n $fl ]] && names=()
            for w in $names; do
                zsd-an-return-ev asg $w "= read$arr"
            done ;;
        (eval)
            # shortcut: the text is never scanned, scan it when it is literal and it matters
            zsd-an-return-ev run eval '' '' $fate
            # eval "name=...": the name is literal, the value is not
            if zsd-an-return-asg "${(Q)words[2]}"; then
                form=scalar
                [[ $a_val == '('* ]] && form=array
                zsd-an-return-ev asg $a_name "$a_op $form${a_sub:+ elem}" "$a_sub ?"
            fi ;;
        (source|.)
            zsd-an-return-ev run source '' '' $fate ;;
        (set)
            w=${words[3]}
            if [[ ${words[2]} != [-+]A || -z $w ]]; then
                zsd-an-return-ev cmd set "$m" "${(j: :)${(@)words[2,6]}}" $fate
            elif [[ $w == [A-Za-z_][A-Za-z0-9_]# ]]; then
                zsd-an-return-ev asg $w '= array'
            else
                zsd-an-return-ev decl "$w" 'typeset -ga' dynamic
            fi ;;
        (let)
            for w in "${(@)words[2,-1]}"; do
                zsd-an-return-arith "${(Q)w}"
            done ;;
        (*)
            zsd-an-return-ev cmd "$cmd" "$m" "${(j: :)${(@)words[2,6]}}" $fate ;;
    esac
}

# One statement: $1 $2 = the separators around it, $3 = 1: it runs on a condition,
# $4 = depth, the rest = its words
zsd-an-return-segment() {
    local prev=$1 next=$2
    integer cond=$3 od=$4 co=0
    shift 4
    local -a s
    s=( "$@" )
    local w tok
    while [[ ${s[1]} == ('!'|coproc|time) ]]; do
        # the output of a coprocess goes to its pipe
        [[ ${s[1]} == coproc ]] && next='|' co=1
        shift s
    done
    (( ${#s} )) || return 0
    w=${s[1]} condid=
    (( cond )) && condid=c$(( ++seq )):
    # not the last part of a pipeline, or in the background: a subshell
    [[ $next == ${~ZSD_AN_RETURN_BG} ]] && subnow=1
    case $w in
        (if|while|until)
            if [[ $w == if ]]; then
                zsd-an-return-push if $od b$(( ++seq )) $(( ! cond ))
            else
                zsd-an-return-push loop $od b$(( ++seq ))
            fi
            zsd-an-return-recalc
            shift s
            (( ${#s} )) && zsd-an-return-segment '' "$next" 0 $(( od + 1 )) "${s[@]}"
            return ;;
        (for|select)
            # select stores the line that it reads
            [[ $w == select ]] && zsd-an-return-ev asg REPLY '= read'
            zsd-an-return-push loop $od b$(( ++seq ))
            if [[ ${s[2]} == '(('* ]]; then
                w=${${(j: :)s[2,-1]}% do}
                zsd-an-return-arith "${${w#\(\(}%\)\)*}"
            else
                # the loop variable is set where the loop stands
                for tok in "${(@)s[2,-1]}"; do
                    [[ $tok == in ]] && break
                    zsd-an-return-ev asg "$tok" '= forvar' "${${${s[(I)in]}:#0}:+in}"
                done
            fi
            zsd-an-return-recalc
            zsd-an-return-words "${s[@]}"
            return ;;
        (repeat|case)
            zsd-an-return-push ${w/repeat/loop} $od b$(( ++seq ))
            zsd-an-return-recalc
            zsd-an-return-words "${s[@]}"
            return ;;
        ('{')
            if [[ -z $condid && $next != ${~ZSD_AN_RETURN_BG} ]]; then
                zsd-an-return-push brace $od '' 1
            else
                zsd-an-return-push brace $od "${condid%:}"
            fi
            condid=
            zsd-an-return-recalc
            laststruct="$prev{"
            return ;;
        ('(')
            zsd-an-return-push subsh $od "${condid%:}"
            condid=
            zsd-an-return-recalc
            return ;;
        ('[['|'(('*)
            zsd-an-return-words "${s[@]}"
            return ;;
    esac
    if [[ ${s[-1]} == '{' && ${s[-2]} == '()' ]]; then
        condid=
        if (( ${#s} == 2 )); then
            zsd-an-return-push anon $od a$(( ++seq ))
        else
            # each definition of a name is a scope of its own: the id keeps them apart
            zsd-an-return-push fn $od f$(( ++seq ))
            curown=
            for tok in "${(@)s[1,-3]}"; do
                zsd-an-enc "${(Q)tok}"
                curown+=$rfile/$REPLY$'\0'
            done
            curown=${curown%$'\0'}
        fi
        zsd-an-return-recalc
        return
    fi
    zsd-an-return-simple "$prev" "$next" "${s[@]}"
    condid=
}

# The statements of a line: $1 = 1 when the first one runs on a condition, $2 = depth,
# the rest = the words. "[[ ]]" and the header of "for (( ; ; ))" are never split
zsd-an-return-list() {
    integer cond=$1 od=$2 i=1 n
    shift 2
    local -a t seg
    t=( "$@" )
    n=${#t}
    local tok next prev close
    firstctx=$laststruct laststruct=
    while (( i <= n )); do
        seg=()
        while (( i <= n )); do
            tok=${t[i]}
            if [[ -n $close ]]; then
                [[ $tok == "$close" ]] && close=
            elif [[ $tok == '[[' ]]; then
                close=']]'
            elif [[ $tok == '((' ]]; then
                # only "for (( ; ; ))" comes in several words
                close='))'
            elif [[ $tok == ${~ZSD_AN_RETURN_SEP} ]]; then
                break
            fi
            seg+=( "$tok" )
            (( i++ ))
        done
        next=${t[i]}
        (( i++ ))
        if (( ${#seg} )); then
            zsd-an-return-segment "$prev" "$next" $cond $od "${seg[@]}"
            subnow=0
            [[ ${seg[1]} == (if|while|until) ]] && (( od++ ))
        fi
        firstctx=
        prev=$next
        [[ $next == ('&&'|'||') ]] && cond=1
    done
}

# One logical line: $1 = its number of leading tabs, $2 = the text after them,
# $3 = its words joined by NUL
zsd-an-return-line() {
    integer depth=$1 j d sub=0
    local text=$2 first
    local -a toks lines lwords
    # a case arm prints as "(pattern) first-command": cut the pattern
    if [[ ${st_kind[-1]} == case && $text == '('* ]] && (( depth == st_depth[-1] + 1 )); then
        wtext=$text
        zsd-an-return-paren 1
        st_id[-1]=b$(( ++seq ))
        zsd-an-return-recalc
        # after a pattern the lexer knows no reserved word, so it joins the lines of
        # "if (" ... ")": split what follows again
        zsd-an-chunks "${text[wend+1,-1]## #}"
        lines=( "${reply[@]}" ) lwords=( "${ZSD_AN_WORDS[@]}" )
        zsd-an-return-line $(( depth + 1 )) "${lines[1]}" "${lwords[1]}"
        for (( j = 2; j <= ${#lines}; j++ )); do
            zsd-an-return-line ${#${(M)lines[j]##$'\t'#}} "${lines[j]##$'\t'#}" "${lwords[j]}"
        done
        return
    fi
    toks=( ${(ps:\0:)3} )
    [[ ${toks[-1]} == (';;'|';&'|';|') ]] && toks[-1]=()
    (( ${#toks} )) || return 0
    first=${toks[1]}
    case $first in
        ('}'|')'|fi|done|esac)
            if [[ $first:${st_kind[-1]} != ('}':(brace|fn|anon)|')':subsh|fi:if|done:loop|esac:case) ]]; then
                bad=1
                return
            fi
            laststruct=
            # "} always {" goes on with the same block: one path, one redirection after it
            if [[ ${toks[2]} == always ]]; then
                st_alw[-1]=1
                zsd-an-return-recalc
                return
            fi
            # after the closer: arguments of an anonymous function, redirections, more statements
            rd=() j=2
            while (( j <= ${#toks} )) && [[ ${toks[j]} != ${~ZSD_AN_RETURN_SEP} ]]; do
                if [[ ${toks[j]} == ${~ZSD_AN_RETURN_REDIR} ]]; then
                    rd+=( "${toks[j]}" "${toks[j+1]}" )
                    (( j++ ))
                fi
                (( j++ ))
            done
            zsd-an-return-fate "${toks[j]}"
            [[ ${toks[j]} == ${~ZSD_AN_RETURN_BG} ]] && sub=1
            zsd-an-return-pop $REPLY $sub
            (( j < ${#toks} )) && zsd-an-return-list 0 $depth "${(@)toks[j,-1]}" ;;
        (then|else|elif)
            if [[ ${st_kind[-1]} != if ]]; then
                bad=1
                return
            fi
            # a branch is a block of its own. All of them must end in a return
            st_id[-1]=b$(( ++seq ))
            [[ $first == then ]] || (( st_ret[-1] )) || st_all[-1]=0
            st_ret[-1]=0
            [[ $first == else ]] && st_else[-1]=1
            zsd-an-return-recalc
            laststruct=${first:#elif}
            [[ $first == elif ]] && zsd-an-return-list 0 $(( depth + 1 )) "${(@)toks[2,-1]}" ;;
        (do)
            laststruct=do ;;
        (*)
            zsd-an-return-list 0 $depth "${toks[@]}"
            # "A && return x || return y" always returns
            j=${toks[(I)\|\|]}
            if (( j > 2 )) && [[ ${toks[j+1]} == (return|exit) && -z ${(M)toks[j+2,-1]:#${~ZSD_AN_RETURN_SEP}} ]]; then
                d=${${toks[1,j-1]}[(I)[&][&]]}
                (( d )) && [[ ${toks[d+1]} == (return|exit) && -z ${(M)toks[d+2,j-1]:#${~ZSD_AN_RETURN_SEP}} ]] &&
                    st_ret[-1]=1
            fi ;;
    esac
}

# REPLY = kind that the declaration event $1 gives, empty when it gives none
zsd-an-return-dkind() {
    local cmd=${ev_b[$1]%% *} fl=${ev_b[$1]#* -}
    if [[ $fl == *A* ]]; then
        REPLY=associative
    elif [[ $fl == *a* || ${ev_c[$1]} == 'val array'* ]]; then
        REPLY=array
    elif [[ $cmd == integer || $fl == *i* ]]; then
        REPLY=integer
    elif [[ $cmd == float || $fl == *[EF]* ]]; then
        REPLY=float
    elif [[ ${ev_c[$1]} == val* ]]; then
        REPLY=scalar
    else
        REPLY=
    fi
}

# Status 0 when the declaration event $1 makes a global: -g, export, file level, or -x.
# global_export is on by default, and only local and private ignore it.
# shortcut: a file that is itself the body of a function gets its locals listed as set,
# tell such files apart when zsd takes them
zsd-an-return-dglobal() {
    [[ ${ev_b[$1]} == (export\ *|*\ -*g*|(typeset|declare|integer|float|readonly)\ -*x*) ]] ||
        [[ ${ZSD_AN_KIND[$key]} == body && ${ev_path[$1]} != *a<->:* ]]
}

# REPLY = local, nonlocal or maybe: is the name $2 local where event $1 assigns it.
# maybe: a declaration exists, but later, or in a block that does not hold the event
zsd-an-return-local() {
    local d p scope
    REPLY=nonlocal
    for d in ${=fld[$2]}; do
        p=${ev_path[d]}
        # innermost anonymous function or definition of the declaration
        scope=${(M)p##*[af]<->:}
        [[ -n $scope && ${ev_path[$1]} != $scope* ]] && continue
        if (( d < $1 )) && [[ ${ev_path[$1]} == $p* ]]; then
            REPLY=local
            return
        fi
        REPLY=maybe
    done
}

# Status 0: a declaration before event $1 can keep what a callee stores in $2 inside
zsd-an-return-hidden() {
    local d scope
    for d in ${=fld[$2]}; do
        scope=${(M)ev_path[d]##*[af]<->:}
        [[ $d -lt $1 && ${ev_path[$1]} == $scope* ]] && return 0
    done
    return 1
}

# REPLY = how the command of event $1 concerns stdout: silent, writer, call:<key> or
# u:<cause>:<name> (not known)
zsd-an-return-class() {
    local w=${ev_a[$1]} m=${ev_b[$1]} a=${ev_c[$1]} cls
    if [[ $w == '<redir-only>' ]]; then
        # "< file" alone runs $READNULLCMD on the file
        REPLY=silent
        [[ $a == '< '* && $m != *exec* ]] && REPLY=writer
        return
    fi
    if [[ $m != *(command|builtin)* && $w != *[\$\`]* ]] && zsd-an-known "$w" "$rfile" &&
        [[ " ${ZSD_AN_CALLS[$key]}" == *" ${(q)REPLY} "* ]]; then
        REPLY=call:$REPLY
    elif [[ $m == *query* ]]; then
        REPLY=writer
    elif [[ $m == *command* ]]; then
        REPLY=u:ext:$w
    elif [[ $w == *[\$\`]* ]]; then
        REPLY=u:dyn:$w
    elif [[ $w == emulate && " $a " == *' -c '* ]]; then
        REPLY=u:run:emulate
    elif [[ $w == set && $a == (|*\ )[-+]o || $w == kill && $a == -l* || $w == zle && $a == -l[aL]# ]]; then
        REPLY=writer
    elif [[ $w == alias && $a != *=* && $a == (|*\ )[^-+]* ]]; then
        # "alias name" prints the alias
        REPLY=u:can:alias
    else
        cls=${ZSD_AN_RETURN_BUILTIN[$w]}
        case $cls in
            (s|l)
                REPLY=silent
                # no operand that is sure to be there: the builtin can list
                if [[ $cls == l && ( -z ${${(z)a}:#*[\$\`]*} || ( $w == (bindkey|zstyle|alias|hash|zmodload) && $a == -[Ll](| *) ) || $w$a == umask-S ) ]] ||
                    [[ $w == (alias|bindkey|zstyle|autoload|zle) && $a == *\$* ]]; then
                    REPLY=u:can:$w
                fi ;;
            (w)
                REPLY=writer ;;
            (p)
                REPLY=u:can:$w
                # the result goes to a parameter
                [[ $w == (zstat|stat) && $a == *(-A|-H)* || $w == strftime && $a == -s* ]] && REPLY=silent ;;
            (*)
                REPLY=u:und:$w ;;
        esac
    fi
}

# Status 0 when the parameter $1 is local at each return of it. Two declarations can stand in
# both branches of an "if"
zsd-an-return-own() {
    local i REPLY
    [[ -n ${fld[$1]} ]] || return
    (( ${#${=fld[$1]}} < 2 )) || return 0
    for i in $evs; do
        [[ ${ev_kind[i]} == (return|exit) && ${ev_a[i]} == (|\")(\$|)(\{|)$1(\}|)(|\") ]] || continue
        zsd-an-return-local $i $1
        [[ $REPLY == local ]] || return
    done
}

# Status 0 when each return of the parameter $2 follows an assignment that always runs.
# Only assignments after the event $1 count
zsd-an-return-preset() {
    local i k
    for i in $evs; do
        [[ ${ev_kind[i]} == (return|exit) && ${ev_a[i]} == (|\")(\$|)(\{|)$2(\}|)(|\") ]] || continue
        for k in $evs; do
            [[ $k -gt $1 && $k -lt $i && ${ev_kind[k]} == asg && ${ev_a[k]} == $2 &&
                ${ev_path[i]} == ${(b)ev_path[k]}* ]] && continue 2
        done
        return 1
    done
}

# The facts of the entity $1 from its events $2...
zsd-an-return-derive() {
    local key=$1 rfile=${1%/*}
    shift
    local -a evs codes names maybe unk calls indir vals match mbegin mend
    local -A forms fld seen joined
    local k n form c v item out scope open other
    integer i j fall=0
    evs=( "$@" )

    # all declarations first: a later one makes an earlier assignment "maybe local"
    for i in $evs; do
        # one in a subshell ends with it
        [[ ${ev_kind[i]} == decl && ${ev_c[i]} != dynamic ]] && (( ! ev_sub[i] )) || continue
        zsd-an-return-dkind $i
        n=${ev_a[i]}
        if zsd-an-return-dglobal $i; then
            [[ -n $REPLY ]] && ZSD_AN_RETURN_GDK[$n]+="$REPLY " ZSD_AN_RETURN_GDK[$rfile/$n]+="$REPLY "
        else
            # a new local without a type is a scalar
            fld[$n]+="$i " ZSD_AN_RETURN_LDK[$n]+="${REPLY:-scalar} " ZSD_AN_RETURN_LDK[$rfile/$n]+="${REPLY:-scalar} "
        fi
    done

    for i in $evs; do
        k=${ev_kind[i]} n= form=
        case $k in
            (fnend)
                (( ev_a[i] )) || fall=1 ;;
            (return|exit)
                # in "( )" both end only that. An exit in an anonymous function ends the shell
                (( ev_sub[i] )) || [[ $k == return && ${ev_path[i]} == *a<->:* ]] && continue
                c=${ev_a[i]}
                [[ $c == \"*\" ]] && c=${c[2,-2]}
                if [[ $k == return && ${ev_alw[i]} == 1 ]]; then
                    # zsh keeps the status of the block before "always"
                    item=A
                elif [[ -z $c ]]; then
                    # a bare return gives $?: 0 after a condition that held
                    if [[ ${ev_b[i]} == '&&' || ${ev_c[i]} == (then|'&&{') ]]; then
                        item=L0
                    elif [[ ${ev_b[i]} == '||' || ${ev_c[i]} == (else|'||{') ]]; then
                        item=Z
                    else
                        item=P
                    fi
                elif [[ $c == (-|)<-> ]]; then
                    item=L$c
                elif [[ $c == '$?' ]]; then
                    item=P
                elif [[ $c != *__zsdA_* ]] && [[ $c == (#b)(\$|)([A-Za-z_][A-Za-z0-9_]#) || $c == (#b)(\$\{)([A-Za-z_][A-Za-z0-9_]#)\} ]]; then
                    item=N$match[2]
                else
                    item=X${ev_a[i]}
                fi
                # "E" marks the status of an exit
                [[ $k == exit ]] && item=E$item
                [[ -n ${seen[c$item]} ]] || codes+=( "$item" )
                seen[c$item]=1 ;;
            (out)
                [[ -n ${joined[${ev_b[i]}]} ]] && ev_b[i]=stdout
                [[ -n ${joined[${ev_fate[i]}]} ]] && ev_fate[i]=out
                if [[ ${ev_b[i]} == stdout && ${ev_fate[i]} == out ]]; then
                    [[ ${ev_c[i]} == opt ]] && out+=o || out+=p
                elif [[ ${ev_b[i]} == fd:[^0-9]* && ${ev_fate[i]} == out ||
                    ${ev_b[i]} == stdout && ${ev_fate[i]} == dyn ]]; then
                    unk+=( fd$'\x1f' )
                fi ;;
            (cmd)
                # exec 3>&1: from here on fd 3 is stdout
                [[ ${ev_a[i]} == '<redir-only>' && ${ev_b[i]} == *exec* && ${ev_c[i]} == (#b)(|*' ')(<2->)'>& 1'(|' '*) ]] &&
                    joined[fd:$match[2]]=1
                zsd-an-return-class $i
                case $REPLY in
                    (call:*)
                        c=${REPLY#call:} item=
                        for v in REPLY reply; do
                            [[ ${ev_b[i]} == *tmp:$v* ]] || zsd-an-return-hidden $i $v && item+="$v "
                        done
                        calls+=( "$c"$'\x1f'"${ev_fate[i]}"$'\x1f'"${ev_sub[i]}"$'\x1f'"$item" )
                        [[ ${ev_fate[i]} == dyn ]] && unk+=( fd$'\x1f' ) ;;
                    (writer)
                        [[ ${ev_fate[i]} == out ]] && out+=p ;;
                    (u:*)
                        [[ $REPLY == u:(dyn|run):* ]] && open=1
                        REPLY=${REPLY#u:}
                        [[ ${ev_fate[i]} == (out|dyn) ]] && unk+=( "${REPLY%%:*}"$'\x1f'"${REPLY#*:}" ) ;;
                esac ;;
            (run)
                open=1
                [[ ${ev_fate[i]} == (out|dyn) ]] && unk+=( run$'\x1f'"${ev_a[i]}" ) ;;
            (asg)
                n=${ev_a[i]}
                case ${ev_b[i]} in
                    ('= array'|'+= array'|'= readA') form=A ;;
                    ('= scalar'|'= read'|'= forvar'|'= print-v') form=S ;;
                    ('= fdvar') form=I ;;
                    (*) form=E ;;
                esac ;;
            (arith)
                n=${ev_a[i]} form=I
                [[ ${ev_b[i]} == float ]] && form=F
                [[ -n ${ev_c[i]} ]] && form=E ;;
            (pexp)
                if [[ ${ev_b[i]} == *P* ]]; then
                    (( ev_sub[i] )) || indir+=( $i )
                    continue
                fi
                n=${ev_a[i]} form=S
                [[ ${ev_c[i]} == *'['* ]] && form=E
                [[ ${ev_b[i]} == *A* ]] && form=A
                [[ ${ev_b[i]} == *AA* ]] && form=H ;;
            (decl)
                zsd-an-return-dglobal $i || continue
                if [[ ${ev_c[i]} == dynamic ]]; then
                    (( ev_sub[i] )) || indir+=( $i )
                    continue
                fi
                n=${ev_a[i]}
                zsd-an-return-dkind $i
                # no type and no value: a scalar unless the parameter exists
                form=${${REPLY:+D}:-S} ;;
        esac
        # zsh takes these back at the end of the function or of the always block, and an
        # assignment in a subshell is lost
        [[ -n $n && $n != (<->|argv|TRY_BLOCK_*) ]] && (( ! ev_sub[i] )) || continue
        [[ $n == OPTIND && ${ZSD_AN_KIND[$key]} != body ]] && continue
        # -g, -x and export change a local that exists already
        zsd-an-return-local $i $n
        [[ $REPLY == local ]] && continue
        if [[ $REPLY == maybe ]]; then
            (( ${maybe[(Ie)$n]} )) || maybe+=( $n )
            continue
        fi
        (( ${+forms[$n]} )) || names+=( $n )
        forms[$n]+=$form
    done

    # the values of a parameter that is a status code
    for (( i = 1; i <= ${#codes}; i++ )); do
        [[ ${codes[i]} == (E|)N* ]] || continue
        v=${codes[i]#*N} vals=() other=
        # run-time code can assign it, and one that is not local can hold a value of the caller
        [[ -z $open && ${#indir} -eq 0 ]] && { zsd-an-return-own $v || zsd-an-return-preset 0 $v } || other=1
        for j in $evs; do
            [[ ${ev_a[j]} == $v ]] && (( ! ev_sub[j] )) || continue
            # an anonymous function that declares the name has its own
            for k in ${=fld[$v]}; do
                scope=${(M)ev_path[k]##*[af]<->:}
                [[ $scope == *a<->: && ${ev_path[j]} == $scope* ]] && continue 2
            done
            # "?" stands for a value that is no literal, an empty one as well
            case ${ev_kind[j]}:${ev_b[j]}:${ev_c[j]} in
                (decl:*:'val scalar '*) vals+=( "${${(Q)${ev_c[j]#val scalar }}:-?}" ) ;;
                (decl:(integer*|*\ -*i*):noval) vals+=( 0 ) ;;
                (decl:*:noval) zsd-an-return-preset $j $v || vals+=( '?' ) ;;
                (asg:'= scalar':*) vals+=( "${${(Q)${ev_c[j]# }}:-?}" ) ;;
                ((asg|arith|pexp):*) vals+=( '?' ) ;;
            esac
        done
        # a command that gets the name can store into it: zstyle -s, getopts, a function
        for j in $evs; do
            [[ ${ev_kind[j]} == cmd && " ${ev_c[j]} " == *" $v "* ]] && other=1
        done
        vals=( "${(@u)vals}" )
        if (( ${#vals} )) && [[ -z ${vals:#<->} ]]; then
            codes[i]+=$'\x1f'"S$vals"$'\x1f'$other
        elif [[ ${#vals} -eq 1 && ${vals[1]} == '$?' ]]; then
            codes[i]+=$'\x1f'H$'\x1f'$other
        fi
    done

    # indirect targets: type, target, kind, default name
    for i in $indir; do
        v=${ev_a[i]} c=scalar
        if [[ ${ev_kind[i]} == decl ]]; then
            zsd-an-return-dkind $i
            c=${REPLY:-scalar}
            [[ ${(Q)v} == (#b)\$(\{|)([A-Za-z_][A-Za-z0-9_]#|[0-9]##)(\}|) ]] && v=$match[2]
        elif [[ ${ev_b[i]} == *AA* ]]; then
            c=associative
        elif [[ ${ev_b[i]} == *A* ]]; then
            c='array, or associative when the target is one'
        fi
        item=U$'\x1f'"\$$v"$'\x1f'$c$'\x1f'
        if [[ $v == <-> ]]; then
            item=P$'\x1f'"\$$v"$'\x1f'$c$'\x1f'
        elif [[ $v == [A-Za-z_][A-Za-z0-9_]# ]]; then
            # the parameter that holds the name: what the entity gives it
            vals=()
            for j in $evs; do
                [[ ${ev_a[j]} == $v ]] || continue
                case ${ev_kind[j]}:${ev_b[j]}:${ev_c[j]} in
                    (decl:*:'val scalar '*) vals+=( "${ev_c[j]#val scalar }" ) ;;
                    (asg:'= forvar':) vals+=( each ) ;;
                    (asg:'= scalar':*) vals+=( "${ev_c[j]# }" ) ;;
                    (pexp:*P*:*) ;;
                    ((asg|arith|pexp):*) vals+=( '?' ) ;;
                esac
            done
            n=${vals[1]}
            [[ $n == \"*\" ]] && n=${n[2,-2]}
            if (( ${#vals} != 1 )); then
                :
            elif [[ $n == each ]]; then
                item=E$'\x1f'$'\x1f'$c$'\x1f'
            elif [[ $n == (#b)\$(\{|)(<->)(\}|) ]]; then
                item=P$'\x1f'"\$$match[2]"$'\x1f'$c$'\x1f'
            elif [[ $n == (#b)\$\{(<->):-([A-Za-z_][A-Za-z0-9_]#)\} ]]; then
                item=P$'\x1f'"\$$match[1]"$'\x1f'$c$'\x1f'$match[2]
            fi
        else
            item=U$'\x1f'${ev_a[i]}$'\x1f'$c$'\x1f'
        fi
        [[ -n ${seen[i$item]} ]] || ZSD_AN_RETURN_INDIR[$key]+=$item$'\x1e'
        seen[i$item]=1
    done

    (( ${#indir} )) && open=1
    ZSD_AN_RETURN_FALL[$key]=$fall ZSD_AN_RETURN_OUT[$key]=$out ZSD_AN_RETURN_OPEN[$key]=$open
    ZSD_AN_RETURN_CODES[$key]=${(pj:\x1e:)codes} ZSD_AN_RETURN_UNK[$key]=${(pj:\x1e:)${(u)unk}}
    ZSD_AN_RETURN_CALLS[$key]=${(pj:\x1e:)${(u)calls}}
    ZSD_AN_RETURN_NAMES[$key]="$names" ZSD_AN_RETURN_MAYBE[$key]="$maybe"
    for n in $names; do
        ZSD_AN_RETURN_FORMS[$key/$n]=${forms[$n]}
        ZSD_AN_RETURN_POOL[$n]+=${forms[$n]}
    done
}

# Scan the printed text $1 of the file $2. $3 = key of the entity that owns the
# statements outside every definition
zsd-an-return-text() {
    local -a ev_kind ev_a ev_b ev_c ev_fate ev_sub ev_path ev_own ev_alw
    # a block. kind: top fn anon brace subsh if loop case. own: the owner outside.
    # ret: its list ended in a return, all: so did each branch before, unc: always runs,
    # alw: the part behind "always"
    local -a st_kind st_depth st_id st_first st_own st_ret st_all st_else st_unc st_co st_alw
    local -a chunks words rd reply match mbegin mend
    local -A fev fds
    local rfile=$2 curown=$3 curpath condid laststruct firstctx wtext
    local a_name a_sub a_op a_val REPLY MATCH o
    integer nev=0 seq=0 cursub=0 curalw=0 subnow=0 bad=0 co=0 wend c
    zsd-an-chunks "$1"
    chunks=( "${reply[@]}" ) words=( "${ZSD_AN_WORDS[@]}" )
    zsd-an-return-push top 0 ''
    for (( c = 1; c <= ${#chunks} && ! bad; c++ )); do
        zsd-an-return-line ${#${(M)chunks[c]##$'\t'#}} "${chunks[c]##$'\t'#}" "${words[c]}"
    done
    if (( bad || ${#st_kind} != 1 )); then
        # never a guess: no facts for the entities of this text
        ZSD_AN_RETURN_BAD[$3]='the block structure of the printed code was not understood'
        return
    fi
    fds=()
    zsd-an-return-pop out 0
    for (( c = 1; c <= nev; c++ )); do
        for o in "${(@ps:\0:)ev_own[c]}"; do
            fev[$o]+="$c "
        done
    done
    for o in "${(@k)fev}"; do
        (( ${+ZSD_AN_KIND[$o]} )) && zsd-an-return-derive "$o" ${=fev[$o]}
    done
}

# REPLY = kind of the parameter $1 that an entity of the file $3 assigns in the forms $2:
# A array form, H associative flag, S scalar form, I arithmetic, F that with a float, E element or "+=",
# D typed declaration. The declarations of the own file count before those of other files
zsd-an-return-kind() {
    local -a g u
    g=( ${(u)=ZSD_AN_RETURN_GDK[$3/$1]:-${ZSD_AN_RETURN_GDK[$1]}} )
    u=( ${(u)=ZSD_AN_RETURN_LDK[$3/$1]:-${ZSD_AN_RETURN_LDK[$1]}} )
    # a declaration without a type keeps the type of a special parameter
    if (( ${#g} == 1 )) && [[ $g != scalar || -z ${ZSD_AN_RETURN_SPECIAL[$1]} ]]; then
        REPLY=$g
    elif [[ -n ${ZSD_AN_RETURN_SPECIAL[$1]} ]]; then
        REPLY=${ZSD_AN_RETURN_SPECIAL[$1]}
    elif [[ $2 == *H* ]]; then
        REPLY=associative
    elif [[ $2 == *A* ]]; then
        REPLY=array
        [[ "$u" == associative ]] && REPLY+=', or associative when a caller declares it'
    elif [[ $2 == *S* || ( $2 == *[FI]* && ${ZSD_AN_RETURN_POOL[$1]} == *S* ) ]]; then
        REPLY=scalar
    elif [[ $2 == *F* ]]; then
        REPLY=float
    elif [[ $2 == *I* ]]; then
        # arithmetic makes an integer of a parameter that does not exist
        REPLY=integer
    elif (( ${#u} == 1 )); then
        REPLY="$u, declared elsewhere"
    else
        REPLY='Unknown (no declaration fixes the kind)'
    fi
}

# Once, after all scans: stdout through callees and REPLY, reply left by callees
zsd-an-return-close() {
    local key c ckey v cls
    local -a p
    integer changed=1
    for key in "${(@k)ZSD_AN_RETURN_FALL}"; do
        cls=no
        [[ -n ${ZSD_AN_RETURN_UNK[$key]} ]] && cls=unknown
        [[ -n ${ZSD_AN_RETURN_OUT[$key]} ]] && cls=yes
        ZSD_AN_RETURN_CLASS[$key]=$cls
    done
    while (( changed )); do
        changed=0
        for key in "${(@k)ZSD_AN_RETURN_FALL}"; do
            for c in "${(@ps:\x1e:)ZSD_AN_RETURN_CALLS[$key]}"; do
                p=( "${(@ps:\x1f:)c}" )
                ckey=$p[1]
                [[ -n $ckey && $ckey != "$key" ]] || continue
                # a callee without facts: its stdout is not known
                cls=${ZSD_AN_RETURN_CLASS[$ckey]:-unknown}
                if [[ $p[2] == out && $cls != no && ${ZSD_AN_RETURN_CLASS[$key]} != (yes|$cls) ]]; then
                    ZSD_AN_RETURN_CLASS[$key]=$cls
                    changed=1
                fi
                (( p[3] )) && continue
                for v in REPLY reply; do
                    [[ -z ${ZSD_AN_RETURN_VIA[$key/$v]} && " $p[4]" != *" $v "* ]] || continue
                    if [[ " ${ZSD_AN_RETURN_NAMES[$ckey]} " == *" $v "* || -n ${ZSD_AN_RETURN_VIA[$ckey/$v]} ]]; then
                        ZSD_AN_RETURN_VIA[$key/$v]=1
                        changed=1
                    fi
                done
            done
        done
    done
}

# seg += the words $@ as code, with ", " between them
zsd-an-return-join() {
    local w
    for w; do
        seg+=( "c:$w" 't:, ' )
    done
    (( $# )) && seg[-1]=()
}

# reply = names of the callees of $1 that pass the test $2, in call order:
# yes or unknown = their stdout class, REPLY or reply = they leave it set
zsd-an-return-callees() {
    local c ckey
    local -a p
    reply=()
    for c in "${(@ps:\x1e:)ZSD_AN_RETURN_CALLS[$1]}"; do
        p=( "${(@ps:\x1f:)c}" )
        ckey=$p[1]
        [[ -n $ckey && $ckey != "$1" ]] || continue
        if [[ $2 == (yes|unknown) ]]; then
            [[ $p[2] == out && ${ZSD_AN_RETURN_CLASS[$ckey]:-unknown} == $2 ]] || continue
        else
            (( ! p[3] )) && [[ " $p[4]" != *" $2 "* ]] && [[ " ${ZSD_AN_RETURN_NAMES[$ckey]} " == *" $2 "* || -n ${ZSD_AN_RETURN_VIA[$ckey/$2]} ]] || continue
        fi
        (( ${reply[(Ie)${ZSD_AN_NAME[$ckey]}]} )) || reply+=( "${ZSD_AN_NAME[$ckey]}" )
    done
}

# Status 0 when a function that the entity $1 runs in its own shell can assign the
# parameter $2 through dynamic scope
zsd-an-return-touched() {
    local c
    local -a p todo
    local -A seen
    todo=( "$1" ) seen[$1]=1
    while (( ${#todo} )); do
        for c in "${(@ps:\x1e:)ZSD_AN_RETURN_CALLS[$todo[1]]}"; do
            p=( "${(@ps:\x1f:)c}" )
            [[ -n $p[1] && $p[3] == 0 && -z ${seen[$p[1]]} ]] || continue
            [[ -n ${ZSD_AN_RETURN_FALL[$p[1]]} && -z ${ZSD_AN_RETURN_OPEN[$p[1]]} &&
                " ${ZSD_AN_RETURN_NAMES[$p[1]]} ${ZSD_AN_RETURN_MAYBE[$p[1]]} " != *" $2 "* ]] || return 0
            seen[$p[1]]=1
            todo+=( "$p[1]" )
        done
        shift todo
    done
    return 1
}

# One row "<$3>: name (kind), ..." in the field $2 for the parameters $4... that the entity $1 sets
zsd-an-return-names() {
    local key=$1 field=$2 label=$3 n
    local -a seg
    shift 3
    (( $# )) || return 0
    for n; do
        zsd-an-return-kind $n "${ZSD_AN_RETURN_FORMS[$key/$n]}" "${key%/*}"
        seg+=( "c:$n" "t: ($REPLY)" 't:, ' )
    done
    seg[-1]=()
    zsd-an-row "$key" $field "t:$label: " "${seg[@]}"
}

zsd-an-return-scan() {
    local key=$1
    case ${ZSD_AN_KIND[$key]} in
        (body) zsd-an-return-text "${ZSD_AN_FILETEXT[${key%/*}]}" "${key%/*}" "$key" ;;
        (generated|autoload) zsd-an-return-text "${ZSD_AN_TEXT[$key]}" "${key%/*}" "$key" ;;
    esac
}

zsd-an-return-emit() {
    local key=$1 item n v c text
    local -a seg codes p names lines taken cause computed reply match mbegin mend
    local -A grp
    local REPLY
    integer i
    (( ${#ZSD_AN_RETURN_CLASS} )) || zsd-an-return-close

    if [[ -z ${ZSD_AN_RETURN_FALL[$key]} ]]; then
        text=${ZSD_AN_RETURN_BAD[$key]:-${ZSD_AN_RETURN_BAD[${key%/*}/.body.]}}
        zsd-an-row "$key" Return "t:Unknown (${text:-not analysed})"
    else
        # what the caller gets comes first: REPLY and reply, other results, stdout, status
        names=( ${=ZSD_AN_RETURN_NAMES[$key]} )
        zsd-an-return-names "$key" Return result ${(M)names:#REPLY} ${(M)names:#reply}
    fi

    # "$NAME - text" in the header comment is a claim, not a fact from the code.
    # The separator is "-", ":", an en dash or an em dash (written as UTF-8 bytes)
    lines=( "${(@f)ZSD_AN_DESC[$key]}" )
    for (( i = 1; i <= ${#lines}; i++ )); do
        [[ ${lines[i]} == (#b)[[:blank:]]#\#[[:blank:]]#\$([A-Za-z_][A-Za-z0-9_]#)[[:blank:]]#(-|:|$'\xe2\x80\x93'|$'\xe2\x80\x94')[[:blank:]]##(?*) ]] || continue
        n=$match[1] text=$match[3] taken=( $i )
        # lines indented by 3 or more blanks continue the text
        while [[ ${lines[i+1]} == (#b)[[:blank:]]#\#[[:blank:]](#c3,)([^[:blank:]\$]*) ]]; do
            text+=" $match[1]"
            taken+=( $(( ++i )) )
        done
        zsd-an-row "$key" Return 't:documented: ' "c:\$$n" "t: - $text (header comment)"
        zsd-an-desc-take "$key" $taken
    done
    [[ -n ${ZSD_AN_RETURN_FALL[$key]} ]] || return 0

    # parameters whose name comes from an argument are results, a computed name is a side effect
    seg=()
    for item in ${(ps:\x1e:)ZSD_AN_RETURN_INDIR[$key]}; do
        p=( "${(@ps:\x1f:)item}" )
        case $p[1] in
            (E) seg+=( "t:each positional argument ($p[3])" ) ;;
            (U) computed+=( "c:$p[2]" "t: ($p[3]; name Unknown (computed at run time))" 't:, ' ); continue ;;
            (P)
                seg+=( "c:$p[2]" "t: ($p[3]" )
                [[ -n $p[4] ]] && seg+=( 't:; default name ' "c:$p[4]" )
                seg+=( 't:)' ) ;;
        esac
        seg+=( 't:, ' )
    done
    if (( ${#seg} )); then
        seg[-1]=()
        zsd-an-row "$key" Return 't:sets the parameter named by: ' "${seg[@]}"
    fi

    # stdout: yes, Unknown, or no row. The causes are a note
    if [[ ${ZSD_AN_RETURN_CLASS[$key]} == yes ]]; then
        seg=( 't:stdout: yes' )
        if [[ -z ${ZSD_AN_RETURN_OUT[$key]} ]]; then
            zsd-an-return-callees "$key" yes
            seg+=( 't:, via ' )
            zsd-an-return-join "${reply[@]}"
        fi
        [[ ${ZSD_AN_RETURN_OUT[$key]} == *o* ]] &&
            seg+=( 't:; a run-time option word of ' 'c:print' 't: can move the output' )
        zsd-an-row "$key" Return "${seg[@]}"
    elif [[ ${ZSD_AN_RETURN_CLASS[$key]} == unknown ]]; then
        zsd-an-return-callees "$key" unknown
        names=()
        for item in ${(ps:\x1e:)ZSD_AN_RETURN_UNK[$key]} callee$'\x1f'${^reply}; do
            c=${item%%$'\x1f'*}
            (( ${names[(Ie)$c]} )) || names+=( $c )
            grp[$c]+=${item#*$'\x1f'}$'\x1e'
        done
        zsd-an-row "$key" Return 't:stdout: Unknown'
        seg=( 't:why stdout is Unknown: ' )
        for c in $names; do
            seg+=( "t:${ZSD_AN_RETURN_CAUSE[$c]}" )
            p=( ${(ps:\x1e:)grp[$c]} )
            (( ${#p} )) && seg+=( 't:: ' )
            zsd-an-return-join "${p[@]}"
            seg+=( 't:; ' )
        done
        seg[-1]=()
        cause=( "${seg[@]}" )
    fi

    # explicit codes in order of first appearance, then the fall-through
    seg=( 't:status: ' )
    codes=( ${(ps:\x1e:)ZSD_AN_RETURN_CODES[$key]} )
    for item in $codes; do
        p=( "${(@ps:\x1f:)${item#E}}" )
        text=${p[1][2,-1]}
        case ${p[1][1]} in
            (L) seg+=( "c:$text" ) ;;
            (X) seg+=( "c:$text" 't: (expression)' ) ;;
            (P) seg+=( 't:status of the preceding command' ) ;;
            (A) seg+=( 't:status of the block before ' c:always ) ;;
            (Z) seg+=( 't:non-zero status of the preceding command' ) ;;
            (N)
                seg+=( "c:$text" )
                [[ -n $p[3] ]] || zsd-an-return-touched "$key" "$text" &&
                    text=', or a value set elsewhere' || text=
                if [[ $p[2] == S* ]]; then
                    seg+=( 't: (' )
                    for v in ${=p[2][2,-1]}; do
                        seg+=( "c:$v" 't: or ' )
                    done
                    seg[-1]="t:$text)"
                elif [[ $p[2] == H ]]; then
                    seg+=( 't: (holds ' 'c:$?' "t: of the preceding command$text)" )
                fi ;;
        esac
        [[ $item == E* ]] && seg+=( 't: (' c:exit 't: ends the shell)' )
        seg+=( 't:, ' )
    done
    (( ${#codes} )) && seg[-1]=()
    if (( ${ZSD_AN_RETURN_FALL[$key]} )); then
        (( ${#codes} )) && seg+=( 't:; ' )
        seg+=( 't:status of the last command' )
        names=( ${${codes:#E*}:+return} ${${(M)codes:#E*}:+exit} )
        (( ${#codes} )) && seg+=( "t: when no ${(j: or :)names} runs" )
    fi
    zsd-an-row "$key" Return "${seg[@]}"

    # side effects, in order of first assignment
    names=( ${=ZSD_AN_RETURN_NAMES[$key]} )
    zsd-an-return-names "$key" Notes sets ${names:#(REPLY|reply)}

    if (( ${#computed} )); then
        computed[-1]=()
        zsd-an-row "$key" Notes 't:sets the parameter named by: ' "${computed[@]}"
    fi

    # a local declaration exists, but not on every path to the assignment
    if [[ -n ${ZSD_AN_RETURN_MAYBE[$key]} ]]; then
        seg=( 't:may set: ' )
        zsd-an-return-join ${=ZSD_AN_RETURN_MAYBE[$key]}
        zsd-an-row "$key" Notes "${seg[@]}" 't:; Unknown (a local declaration of the name is not on every path)'
    fi

    # not assigned and not local here, but a callee in the same shell sets it
    seg=()
    for v in REPLY reply; do
        [[ -n ${ZSD_AN_RETURN_VIA[$key/$v]} ]] && (( ! ${names[(Ie)$v]} )) || continue
        zsd-an-return-callees "$key" $v
        seg+=( "c:$v" 't: (' )
        zsd-an-return-join "${reply[@]}"
        seg+=( 't:)' 't:, ' )
    done
    if (( ${#seg} )); then
        seg[-1]=()
        zsd-an-row "$key" Notes 't:left set by callee: ' "${seg[@]}"
    fi

    (( ${#cause} )) && zsd-an-row "$key" Notes "${cause[@]}"
    return 0
}

# vim: set expandtab filetype=zsh shiftwidth=4 softtabstop=4 tabstop=4:

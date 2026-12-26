#!/usr/bin/env zsh
#
# check-docs.zsh - independent check of the documentation that zsd wrote
#
# usage: check-docs.zsh [--pdf FILE] [--repo DIR] [--baseline FILE] [--only LIST] DOCDIR SOURCE...
#
#   DOCDIR           directory with the generated <source basename>.adoc files
#   SOURCE...        the documented source files, in the order given to zsd
#   --pdf FILE       the combined PDF (default: DOCDIR/zsdoc.pdf)
#   --repo DIR       git repository that must not change (default: top level of the first SOURCE)
#   --baseline FILE  expected output of "git status --short" in that repository
#   --only LIST      run only these checks, for development (letters separated by commas)
#
# Checks:
#   a  every function defined in the sources has an entry, and every function entry has a
#      definition at the stated lines
#   b  every Calls list names the direct callees in order of first appearance
#   c  Called by is the exact inverse of Calls
#   d  every callee is the entry of a defined function or of an autoload function
#   e  every entry starts and ends on the same PDF page
#   f  "git status --short" of the repository equals the baseline
#
# zsd finds definitions and calls with zsh's parser. This script must not repeat that method:
# the lexer only splits raw source lines into words, and the state machine in scan() tracks
# command position, function extents, case patterns, array literals and conditions itself.
#
# Exit status: 0 all checks pass, 1 a check fails, 2 usage error.
# check-selftest.zsh runs this script on a fixture with one seeded fault per check.

emulate -R zsh
# noaliases: with aliases active, ${(Q)...} expands an alias name inside "$(name ...)"
setopt extendedglob typesetsilent noaliases

typeset -F SECONDS
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR GIT_PREFIX
typeset -g NL=$'\n' TAB=$'\t' US=$'\x1f' MASK=$'\x01' END=__chk_end__
# characters that end a word when a name is searched in plain text
typeset -g WB=$'[:space:]()`;|&"\'<>'

typeset -ga SOURCES FAILS NOTES
typeset -gA RUN FAILN SUMMARY
typeset -g DOCDIR OPT_PDF OPT_REPO OPT_BASELINE OPT_ONLY

# Scan results. A body is "<file>/B" (script body), "<file>/N:<name>" (function) or
# "<file>/G:<parent>:<n>" (function defined in eval text). A position is line * 1000000 + column.

# definitions outside strings and here-documents: file, name word, line
typeset -ga D_FILE D_NAME D_LINE
# literal command words: body, word, position, 1 after builtin or command
typeset -gA D_TOP
typeset -ga C_KEY C_NAME C_POS C_BYP
# every word outside comments: body US text, position
typeset -ga T_TEXT T_POS
# functions defined in eval text: body, parent body, line
typeset -ga G_KEY G_PARENT G_LINE
# "file/word" for each word of an autoload command
typeset -gA AUTOWORDS
typeset -gA GENCOUNT SEPS KEEP PRE
typeset -g SFILE

SEPS=( ';' 1 '&&' 1 '||' 1 '|' 1 '|&' 1 '&' 1 '&|' 1 '&!' 1 )
KEEP=( if 1 elif 1 while 1 until 1 then 1 do 1 else 1 '!' 1 time 1 coproc 1 always 1 )
PRE=( noglob 1 nocorrect 1 eval 1 exec 1 - 1 builtin 1 command 1 )

# parsed documents: an entry id is "<enc file>:<id part>"
typeset -ga E_ORDER
typeset -gA E_FILE E_PART E_KIND E_SRC E_CALLS E_BY

usage() {
    print -u2 -r -- "usage: check-docs.zsh [--pdf FILE] [--repo DIR] [--baseline FILE] [--only LIST] DOCDIR SOURCE..."
    exit 2
}

# fail LETTER TEXT: one failure of a check; the report shows the first 20 of each check
fail() {
    FAILN[$1]=$(( ${FAILN[$1]:-0} + 1 ))
    (( FAILN[$1] <= 20 )) && FAILS+=( "$1: $2" )
}

# dec ID-PART: REPLY = the text that an identifier encodes (.<hex code point>. is one character)
dec() {
    local s=$1
    REPLY=
    while [[ $s == (#b)([^.]#).([0-9a-f]##).(*) ]]; do
        REPLY+=$match[1]${(#)$(( 16#$match[2] ))}
        s=$match[3]
    done
    REPLY+=$s
}

# show ENTRY: REPLY = file/name of an entry, for messages
show() {
    local f part=${1#*:}
    dec ${1%%:*}; f=$REPLY
    case $part in
        (.body.) REPLY="$f/(script body)" ;;
        (.body..gen.<->) REPLY="$f/(script body), generated function ${part##*.gen.}" ;;
        (*.gen.<->) dec ${part%.gen.<->}; REPLY="$f/$REPLY, generated function ${part##*.gen.}" ;;
        (*) dec $part; REPLY=$f/$REPLY ;;
    esac
}

# ------------------------------------------------------------------------------------------
# source side: definitions and command words from the raw lines
# ------------------------------------------------------------------------------------------

# align TEXT: offs = offset in TEXT of every word of toks
align() {
    local s=$1 t
    integer p=1 k j c len nt=${#toks} sl=${#1}
    offs=()
    for (( k = 1; k <= nt; k++ )); do
        t=${toks[k]}; len=${#t}
        while :; do
            case ${s[p]} in
                ([[:blank:]]) (( p++ )) ;;
                (\\) [[ ${s[p+1]} == $NL ]] || break; (( p += 2 )) ;;
                ($NL) [[ $t == ';' ]] && break; (( p++ )) ;;
                (*) break ;;
            esac
        done
        offs+=( $p )
        if [[ ${s[p,p+len-1]} == "$t" ]]; then (( p += len ))
        elif [[ $t == ';' && ${s[p]} == $NL ]]; then (( p++ ))
        elif (( p > sl )); then :
        elif [[ $t == [0-9]#[\<\>\&\|]## && ${s[p,p+len-1]} == [0-9]#[\<\>\&\|\!]## ]]; then
            # the lexer spells >! as >| and &>> as >>&
            (( p += len ))
        else
            # the lexer removes backslash-newline inside a word
            j=$p
            for (( c = 1; c <= len; )); do
                if [[ ${s[j,j+1]} == \\$NL && ${t[c,c+1]} != \\$NL ]]; then (( j += 2 ))
                elif [[ ${s[j]} == "${t[c]}" ]]; then (( j++, c++ ))
                else break
                fi
            done
            if (( c > len )); then
                # keep the text as written: positions inside the word stay exact
                toks[k]=${s[p,j-1]}; p=$j
            else
                NOTES+=( "$SFILE: a word of the lexer is not in the text: ${${t[1,60]}//$NL/\\n}" )
                (( p += len ))
            fi
        fi
    done
}

# wrapped WORD: status 0 when the "(" that starts WORD closes at its last character
wrapped() {
    integer i d=0 n=${#1}
    for (( i = 1; i <= n; i++ )); do
        case ${1[i]} in
            (\\) (( i++ )) ;;
            ('(') (( d++ )) ;;
            (')') (( --d == 0 )) && { (( i == n )); return } ;;
        esac
    done
    return 1
}

# substs WORD [h]: SUBS = "first last" for the code inside every outermost $( ), ` `, <( ), >( )
# and =( ) of WORD. With h, WORD is here-document text: quotes and "#" are literal there.
# shortcut: a ")" inside a case pattern or a parameter flag ends the code early; the word
# search of check b covers what is lost then
substs() {
    typeset -g SS=$1
    typeset -gi SP=1 SN=${#1} SLV=0
    typeset -ga SUBS=()
    if [[ $2 == h ]]; then
        while (( SP <= SN )); do
            case ${SS[SP]} in
                (\\) (( SP += 2 )); continue ;;
                (\`) (( ++SP )); ss-btick; continue ;;
                (\$) ss-dollar && continue ;;
            esac
            (( ++SP ))
        done
    else
        ss-normal ''
    fi
}
# The ss-* functions move SP, the read position in SS.
# ss-cmd: SP is at the first inner character; ends after the matching ")"
ss-cmd() {
    integer s=$SP
    (( ++SLV )); ss-normal ')'; (( --SLV ))
    (( SLV == 0 )) && SUBS+=( "$s $(( SP - 1 ))" )
    (( ++SP ))
}
# ss-btick: SP is after the opening backtick; ends after the closing one
ss-btick() {
    integer s=$SP
    while (( SP <= SN )) && [[ ${SS[SP]} != \` ]]; do [[ ${SS[SP]} == \\ ]] && (( ++SP )); (( ++SP )); done
    (( SLV == 0 )) && SUBS+=( "$s $(( SP - 1 ))" )
    (( ++SP ))
}
# ss-dollar: SP is at "$"; status 0 when it consumed a substitution
ss-dollar() {
    if [[ ${SS[SP+1]} == '(' ]]; then
        if [[ ${SS[SP+2]} == '(' ]]; then (( SP += 3 )); ss-arith; return 0; fi
        (( SP += 2 )); ss-cmd; return 0
    fi
    return 1
}
# ss-normal [END]: plain code up to the end of SS, or up to the ")" that closes it
ss-normal() {
    local endc=$1 c
    integer depth=0
    while (( SP <= SN )); do
        c=${SS[SP]}
        case $c in
            (\\) (( SP += 2 )); continue ;;
            (\')
                (( ++SP ))
                if (( SP > 2 )) && [[ ${SS[SP-2]} == '$' ]]; then
                    while (( SP <= SN )) && [[ ${SS[SP]} != \' ]]; do [[ ${SS[SP]} == \\ ]] && (( ++SP )); (( ++SP )); done
                else
                    while (( SP <= SN )) && [[ ${SS[SP]} != \' ]]; do (( ++SP )); done
                fi
                (( ++SP )); continue ;;
            (\") (( ++SP )); ss-dquote; continue ;;
            (\`) (( ++SP )); ss-btick; continue ;;
            (\$) ss-dollar && continue ;;
            ([\<\>=])
                if [[ ${SS[SP+1]} == '(' ]] && { (( SP == 1 )) || [[ ${SS[SP-1]} == [[:space:]=] ]] }; then
                    (( SP += 2 )); ss-cmd; continue
                fi ;;
            ('#')
                if (( SP > 1 )) && [[ ${SS[SP-1]} == [[:space:]] ]]; then
                    while (( SP <= SN )) && [[ ${SS[SP]} != $NL ]]; do (( ++SP )); done
                    continue
                fi ;;
            ('(') (( ++depth )) ;;
            (')')
                if (( depth == 0 )) && [[ $endc == ')' ]]; then return 0; fi
                (( depth > 0 )) && (( --depth )) ;;
        esac
        (( ++SP ))
    done
}
# ss-dquote: SP is after the opening quote; ends after the closing one
ss-dquote() {
    local c
    integer b=0
    while (( SP <= SN )); do
        c=${SS[SP]}
        case $c in
            (\\) (( SP += 2 )); continue ;;
            (\")
                (( ++SP ))
                if (( b > 0 )); then ss-dquote; continue; fi
                return 0 ;;
            (\`) (( ++SP )); ss-btick; continue ;;
            (\$)
                ss-dollar && continue
                if [[ ${SS[SP+1]} == '{' ]]; then (( ++b, SP += 2 )); continue; fi ;;
            ('}') (( b > 0 )) && (( --b )) ;;
        esac
        (( ++SP ))
    done
}
# ss-arith: SP is after "$(("; ends after the closing "))"
ss-arith() {
    local c
    integer depth=0
    while (( SP <= SN )); do
        c=${SS[SP]}
        case $c in
            (\\) (( SP += 2 )); continue ;;
            (\`) (( ++SP )); ss-btick; continue ;;
            (\$) ss-dollar && continue ;;
            ('(') (( ++depth )) ;;
            (')')
                if (( depth == 0 )); then
                    [[ ${SS[SP+1]} == ')' ]] && { (( SP += 2 )); return 0 }
                else
                    (( --depth ))
                fi ;;
        esac
        (( ++SP ))
    done
}

# inner WORD LINE COL BODY [h]: scan the code of every substitution inside WORD, which starts at LINE, COL
inner() {
    local w=$1 body=$4 s head
    local -a subs
    integer a b pl pc
    substs "$w" $5
    subs=( "${SUBS[@]}" )
    for s in "${subs[@]}"; do
        a=${s% *} b=${s#* }
        (( b >= a )) || continue
        head=${w[1,a-1]}
        if [[ $head == *$NL* ]]; then pl=$(( $2 + ${#${head//[^$NL]/}} )); pc=$(( a - ${#${head%$NL*}} - 1 ))
        else pl=$2; pc=$(( $3 + a - 1 )); fi
        scan "${w[a,b]}" "$body" $pl $pc s
    done
}

# scan TEXT BODY LINE COL MODE: walk code of the file SFILE that starts at LINE, COL
#   BODY  whose code it is: B script body, N:<name> a function, G:<parent>:<n> defined in eval text
#   MODE  empty: a whole file; s: code inside a word; e: the text of an eval argument
# shortcut: a definition has one name and a brace body ("function a b {" gives only a,
# "f() cmd" gives no definition), upgrade when a documented source uses these forms
scan() {
    local text=$1 owner=$2 cur=$2 mode=$5
    integer bline=$3 bcol=$4
    local -a lines toks offs ow od ol
    local chunk t nxt unq head pre pendingdef defcand delim cmd level
    integer n i=1 j k h nt start depth=0 cmdpos=1 inarr=0 incond=0 casedepth=0 pat=0 patdepth=0 patend
    integer paren=0 casepending=0 fnkw=0 forpending=0 skipnext=0 anon=0 pendingline=0 defline=0
    integer multi cl cc pl pc off pos quoted evaldone
    lines=( "${(@f)text}" )
    n=${#lines}
    while (( i <= n )); do
        chunk=${lines[i]}; start=$i; (( i++ ))
        [[ $chunk == [[:blank:]]#(|\#*) ]] && continue
        # an open quote or expansion swallows the sentinel, a trailing backslash its ";"
        while :; do
            toks=( "${(@Z+c+)${:-$chunk$NL$END}}" )
            [[ ${toks[-1]} == $END && ${toks[-2]} == ';' ]] && break
            (( i > n )) && break
            chunk+=$NL${lines[i]}; (( i++ ))
        done
        if [[ ${toks[-1]} == $END ]]; then toks[-1]=()
        else toks[-1]=${toks[-1]%$NL$END}; fi
        align "$chunk"
        nt=${#toks}
        multi=0; [[ $chunk == *$NL* ]] && multi=1
        cl=$(( bline + start - 1 )); cc=1; (( start == 1 )) && cc=$bcol
        # zinit style: a "}" in column 1 ends a function at the top level; this limits the
        # damage of a brace that the lexer shows where the parser sees none
        if [[ -z $mode && $chunk == '}'* ]] && (( depth != 1 )); then
            NOTES+=( "$SFILE:$cl: brace depth $depth at a } in column 1" )
            (( ${#ow} > 1 )) && { ow=( "${ow[1]}" ); ol=( ${ol[1]} ) }
            (( ${#ow} )) && od=( 0 )
            cur=${ow[-1]:-$owner}; depth=1
        fi
        for (( k = 1; k <= nt; k++ )); do
            t=${toks[k]}
            [[ $t == \#* ]] && continue
            (( skipnext == 2 )) && { skipnext=0; continue }     # here-document delimiter
            nxt=${toks[k+1]}; off=${offs[k]}; pl=$cl; pc=$(( cc + off - 1 ))
            if (( multi )); then
                head=${chunk[1,off-1]}
                [[ $head == *$NL* ]] && { pl=$(( cl + ${#${head//[^$NL]/}} )); pc=$(( off - ${#${head%$NL*}} - 1 )) }
            fi
            pos=$(( pl * 1000000 + pc ))
            # inner code is already inside a word of its body; a generated function is a new body
            [[ -z $mode || $cur != $owner ]] && { T_TEXT+=( "$SFILE/$cur$US$t" ); T_POS+=( $pos ) }
            evaldone=0
            if (( skipnext )); then skipnext=0                  # redirection target, repeat count
            elif [[ $t == ([0-9]|)('<<'|'<<-') ]]; then
                delim=${(Q)nxt}; quoted=0; [[ $nxt == *[\'\"\\]* ]] && quoted=1
                j=$i
                while (( j <= n )) && [[ ${lines[j]##[[:blank:]]#} != "$delim" ]]; do (( j++ )); done
                if (( j > n )); then
                    NOTES+=( "$SFILE:$pl: no end of the here-document $delim" )
                else
                    if [[ -z $mode || $cur != $owner ]]; then
                        for (( h = i; h < j; h++ )); do
                            [[ -n ${lines[h]} ]] && { T_TEXT+=( "$SFILE/$cur$US${lines[h]}" ); T_POS+=( $(( (bline + h - 1) * 1000000 + 1 )) ) }
                        done
                    fi
                    (( quoted || j == i )) || inner "${(F)lines[i,j-1]}" $(( bline + i - 1 )) 1 "$cur" h
                    i=$(( j + 1 ))
                fi
                skipnext=2
            elif (( inarr )); then
                [[ $t == ')' ]] && { inarr=0; (( forpending )) && { forpending=0; cmdpos=1 } }
            elif (( incond )); then
                [[ $t == ']]' ]] && { incond=0; cmdpos=1 }
            elif (( pat )); then
                patend=0
                if [[ $t == '(' ]]; then (( patdepth++ ))
                elif [[ $t == ')' ]]; then
                    (( patdepth > 0 )) && (( patdepth-- ))
                    (( patdepth == 0 )) && patend=1
                elif [[ $t == esac ]] && (( patdepth == 0 )); then
                    pat=0; (( casedepth-- )); cmdpos=0
                elif (( patdepth == 0 )) && [[ $t == '('*')' ]]; then
                    # the lexer returns the first pattern after "in" as one word
                    wrapped "$t" && patend=1
                fi
                # "|" or a word that touches the closing paren continues the pattern
                if (( patend )) && [[ $nxt != '|' ]]; then
                    if (( offs[k+1] != off + ${#t} )) || [[ $nxt == (';'|';;'|';&'|';|'|'&&'|'||'|'&'|) ]]; then
                        pat=0; cmdpos=1
                    fi
                fi
            elif (( ${+SEPS[$t]} )); then cmdpos=1; pre=; forpending=0
            elif [[ $t == (';;'|';&'|';|') ]]; then
                (( casedepth > 0 )) && { pat=1; patdepth=0 }
                cmdpos=0; pre=
            elif [[ $t == '(' && -z $pendingdef ]]; then
                if (( forpending )); then inarr=1; else cmdpos=1; (( paren++ )); fi
            elif [[ $t == '))' ]]; then cmdpos=1; forpending=0
            elif [[ $t == ('{'|'(') ]]; then
                # a function body in braces or in parens
                if [[ $t == '{' ]]; then level=$(( depth++ )); else level=p$(( paren++ )); fi
                forpending=0
                (( fnkw )) && { fnkw=0; anon=1 }
                if [[ -n $pendingdef ]]; then
                    if [[ $mode == e ]]; then
                        GENCOUNT[$SFILE/$owner]=$(( ${GENCOUNT[$SFILE/$owner]:-0} + 1 ))
                        cur="G:$owner:${GENCOUNT[$SFILE/$owner]}"
                        G_KEY+=( "$SFILE/$cur" ); G_PARENT+=( "$SFILE/$owner" ); G_LINE+=( $pendingline )
                        ol+=( 0 )
                    else
                        # a name word that is no literal names the function as it is written
                        cur="N:${${(Q)pendingdef}//$MASK/#}"; ol+=( $pendingline )
                        [[ -n $mode ]] && ol[-1]=0
                    fi
                    ow+=( "$cur" ); od+=( $level ); pendingdef=; anon=0
                elif (( anon )); then
                    ow+=( "$cur" ); od+=( $level ); ol+=( 0 ); anon=0
                fi
                cmdpos=1; pre=
            elif [[ $t == ('}'|')') ]]; then
                if [[ $t == '}' ]]; then level=$(( --depth )); else level=p$(( --paren )); fi
                if (( ${#od} )) && [[ ${od[-1]} == $level ]]; then
                    if (( ol[-1] )); then
                        D_FILE+=( "$SFILE" ); D_NAME+=( "${ow[-1]#N:}" ); D_LINE+=( ${ol[-1]} )
                        # a function inside another one is known to its own file only
                        [[ ${ow[-2]:-$owner} == B ]] && D_TOP[$SFILE/${ow[-1]#N:}]=1
                    fi
                    ow[-1]=(); od[-1]=(); ol[-1]=()
                    cur=${ow[-1]:-$owner}
                fi
                cmdpos=0; pre=
            elif [[ $t == '()' ]]; then
                # the lexer returns NAME=() after a typeset word as "NAME=" "()": an empty array
                if (( k == 1 || offs[k-1] + ${#toks[k-1]} != off )) || [[ ${toks[k-1]} != *= ]]; then
                    if [[ -n $pendingdef ]]; then :
                    elif [[ -n $defcand ]]; then pendingdef=$defcand; pendingline=$defline
                    else anon=1
                    fi
                    defcand=; cmdpos=1
                fi
            elif [[ $t == '[[' ]]; then incond=1
            elif [[ $t == *'=(' ]]; then inarr=1
            elif (( cmdpos )); then
                cmd=
                if (( ${+KEEP[$t]} )); then :
                elif (( ${+PRE[$t]} )); then pre=$t
                elif [[ $t == case ]]; then casepending=1; cmdpos=0
                elif [[ $t == esac ]]; then (( casedepth-- )); cmdpos=0
                elif [[ $t == function ]]; then fnkw=1; cmdpos=0
                elif [[ $t == (for|foreach|select) ]]; then forpending=1; cmdpos=0
                elif [[ $t == repeat ]]; then skipnext=1
                elif [[ $t == [[:IDENT:]]##(\[*\]|)(|+)=* || $t == '(('*'))' ]]; then :
                elif [[ $t == [0-9]#[\<\>\&\|]## ]]; then skipnext=1
                elif [[ $nxt == '()' ]]; then defcand=$t; defline=$pl
                else
                    unq=$t; [[ $t == *[\'\"\\]* ]] && unq=${(Q)t}
                    if [[ $pre == eval && $t == [\'\"]* ]]; then
                        # (Q) drops a backslash-newline in double quotes: keep it, zsd counts source lines
                        [[ $t == \"* ]] && unq=${(Q)${t//(#b)\\(?)/\\${match[1]/$NL/\\$NL}}}
                        scan "$unq" "$cur" $pl $(( pc + 1 )) e; evaldone=1
                    elif [[ -n $unq && $unq != *[\$\`]* ]]; then
                        cmd=$unq
                        C_KEY+=( "$SFILE/$cur" ); C_NAME+=( "$unq" ); C_POS+=( $pos )
                        [[ $pre == (builtin|command) ]] && C_BYP+=( 1 ) || C_BYP+=( 0 )
                    fi
                    cmdpos=0; pre=; pendingdef=; anon=0
                fi
            else
                if (( casepending )) && [[ $t == in ]]; then casepending=0; (( casedepth++ )); pat=1; patdepth=0
                elif (( fnkw )); then fnkw=0; pendingdef=$t; pendingline=$pl
                elif [[ $cmd == autoload ]]; then AUTOWORDS[$SFILE/${(Q)t}]=1
                fi
            fi
            if (( ! evaldone )) && [[ $t == (*('$('|'`'|'<('|'>(')*|'=('*) ]]; then
                inner "$t" $pl $pc "$cur"
            fi
        done
    done
    [[ -z $mode ]] && (( depth )) && NOTES+=( "$SFILE: brace depth $depth at the end of the file" )
    return 0
}

scan-sources() {
    local src text
    for src in $SOURCES; do
        [[ -r $src ]] || continue
        SFILE=${src:t}
        text=$(<$src)
        # with the c flag "#" after "(" starts a comment, so a pattern (#i)x loses its tail:
        # hide that "#", except in $(#
        text=${text//'(#'/"($MASK"}
        text=${text//"\$($MASK"/'$(#'}
        scan "$text" B 1 1 ''
    done
}

# ------------------------------------------------------------------------------------------
# document side: entries parsed back from the AsciiDoc
# ------------------------------------------------------------------------------------------

# read-doc DOC FILE: the entries of one per-file document
read-doc() {
    local doc=$1 file=$2 l cur= field= lit= src a t tf fpart part
    integer ln=0 sig=0
    for l in "${(@f)$(<$doc)}"; do
        (( ln++ ))
        if [[ $l == (#b)'[[fn:'([^:\]]##):([^\]]##)']]' ]]; then
            [[ -n $cur ]] && fail a "$doc: entry $cur has no Source line with an end anchor"
            fpart=$match[1] part=$match[2]
            cur=$fpart:$part field= lit= sig=0 src=
            dec $fpart
            [[ $REPLY == $file ]] || fail a "$doc:$ln: entry $cur belongs to the file $REPLY"
            (( ${+E_KIND[$cur]} )) && fail a "$doc:$ln: entry $cur is defined twice"
            E_ORDER+=( $cur ); E_FILE[$cur]=$file; E_PART[$cur]=$part; E_KIND[$cur]=function
            unset "E_CALLS[$cur]" "E_BY[$cur]"
            continue
        fi
        [[ -n $cur ]] || continue
        if [[ -z $field ]] && (( ! sig )) && [[ -n $lit || $l == ....(.)# ]]; then
            # the signature is literal text up to the line that repeats its opening
            if [[ -z $lit ]]; then lit=$l; elif [[ $l == "$lit" ]]; then lit=; sig=1; fi
            continue
        fi
        if [[ $l == (#b)([A-Z][a-z]##(| [a-z]##))::(|[[:blank:]]*) ]]; then
            field=$match[1]
            case $field in
                (Calls) E_CALLS[$cur]= ;;
                ('Called by') E_BY[$cur]= ;;
                (Source) src=${l#Source::} ;;
            esac
        elif [[ $field == Source ]]; then
            src+=" $l"
        elif [[ $l == (#b)(. |)xref:(*).adoc'#fn:'([^:\[]##):([^\[]##)'['* ]]; then
            a=$match[2] tf=$match[3] t=$match[3]:$match[4]
            case $field in
                (Calls)
                    E_CALLS[$cur]+="$t "
                    dec $tf
                    [[ $a == $REPLY ]] || { show $cur; fail d "$REPLY: the link to $t goes to the document $a.adoc" } ;;
                ('Called by')
                    E_BY[$cur]+="$t "
                    dec $tf
                    [[ $a == $REPLY ]] || { show $cur; fail c "$REPLY: the Called by link to $t goes to the document $a.adoc" } ;;
            esac
        fi
        [[ $field == Source ]] || continue
        if [[ $src == (#b)(*)'[[end:'([^\]]##)']]' ]]; then
            [[ $match[2] == $cur ]] || fail e "$doc:$ln: entry $cur ends with the anchor end:$match[2]"
            src=${match[1]##[[:blank:]]##}
        elif [[ $l == -- ]]; then
            fail e "$doc:$ln: entry $cur has no end anchor on its Source line"
        else
            continue
        fi
        E_SRC[$cur]=$src
        part=${cur#*:}
        if [[ $part == .body. ]]; then E_KIND[$cur]=body
        elif [[ $part == *.gen.<-> ]]; then E_KIND[$cur]=gen
        elif [[ $src == (pass:c\[|)'autoload function'* ]]; then E_KIND[$cur]=autoload
        fi
        (( ${+E_CALLS[$cur]} )) || fail c "$doc: entry $cur has no Calls field"
        (( ${+E_BY[$cur]} )) || fail c "$doc: entry $cur has no Called by field"
        cur= field=
    done
    [[ -n $cur ]] && fail a "$doc: entry $cur has no Source line with an end anchor"
}

# ------------------------------------------------------------------------------------------
# the checks
# ------------------------------------------------------------------------------------------

# count-defs: DEFN and DEFLINES = number of definitions and their lines per "file/name"
typeset -gA DEFN DEFLINES
count-defs() {
    local key
    integer i n=${#D_NAME}
    for (( i = 1; i <= n; i++ )); do
        key=${D_FILE[i]}/${D_NAME[i]}
        DEFN[$key]=$(( ${DEFN[$key]:-0} + 1 ))
        DEFLINES[$key]+="${D_LINE[i]} "
    done
    for key in "${(@k)DEFLINES}"; do DEFLINES[$key]=${(j: :)${(on)=DEFLINES[$key]}}; done
}

check-a() {
    local e key src lines
    local -A seen bodies
    integer nfun=0 nbody=0 ngen=0 nauto=0 line
    for e in $E_ORDER; do
        case ${E_KIND[$e]} in
            (body) (( nbody++ )); bodies[${E_FILE[$e]}]+=x; continue ;;
            (gen) (( ngen++ )); continue ;;
            (autoload) (( nauto++ )); continue ;;
        esac
        (( nfun++ ))
        dec ${E_PART[$e]}; key=${E_FILE[$e]}/$REPLY
        seen[$key]=1
        if (( ! ${+DEFN[$key]} )); then
            fail a "$key: the entry is not marked as body, generated or autoload, and the source has no definition of that name"
            continue
        fi
        # the Source value is "<file>:<line>", with "(<n> definitions, lines a, b, c)" for several sites
        src=${E_SRC[$e]}
        if [[ $src == (#b)[^[:blank:]]##:(<->)(|[[:blank:]]*) ]]; then
            line=$match[1]; lines=${DEFLINES[$key]}
            (( line == ${lines%% *} )) || fail a "$key: the entry states line $line, the first definition is at line ${lines%% *}"
            if [[ $src == (#b)*'('(<->)' definitions, lines '([0-9, ]##)')'* ]]; then
                [[ ${match[2]//,/} == $lines && $match[1] == ${DEFN[$key]} ]] || fail a "$key: the entry states $match[1] definitions at lines ${match[2]}, the source has ${DEFN[$key]} at lines ${lines// /, }"
            elif (( ${DEFN[$key]} > 1 )); then
                fail a "$key: the source has ${DEFN[$key]} definitions at lines ${lines// /, }, the entry states one"
            fi
        else
            fail a "$key: the entry states no line, the definition is at line ${${DEFLINES[$key]}%% *}"
        fi
    done
    for key in ${(ok)DEFN}; do
        (( ${+seen[$key]} )) || fail a "$key: defined at line ${DEFLINES[$key]%% *}, but it has no entry"
    done
    for src in $SOURCES; do
        [[ ${bodies[${src:t}]} == x ]] || fail a "${src:t}: ${#bodies[${src:t}]} script body entries, expected 1"
    done
    SUMMARY[a]="${#D_NAME} definitions of ${#DEFN} names; entries: $nfun function, $nbody body, $ngen generated, $nauto autoload"
}

# word-search BODY NAME: REPLY = position of the first NAME that stands as a whole word in the
# words of BODY, strings and here-documents included; status 1 when there is none
word-search() {
    local t padded head
    integer i idx pos
    i=${T_TEXT[(i)${(b)1}$US(|*[$WB])${(b)2}(|[$WB]*)]}
    (( i <= ${#T_TEXT} )) || return 1
    t=${T_TEXT[i]#*$US}; padded=" $t "
    idx=${padded[(i)[$WB]${(b)2}[$WB]]}
    head=${t[1,idx-1]}; pos=${T_POS[i]}
    if [[ $head == *$NL* ]]; then REPLY=$(( (pos / 1000000 + ${#${head//[^$NL]/}}) * 1000000 + idx - ${#${head%$NL*}} - 1 ))
    else REPLY=$(( pos + idx - 1 )); fi
}

check-b() {
    local -A known first byp found listed genmap docgens visited
    local -a scanned docs
    local e key name t pos prevname pkey part who
    integer line=0 i n prev order nchecked=0 ncallees=0 ncmd=0 nword=0 nauto=0 nfound=0
    # a known function is defined in a source or documented as autoload
    n=${#D_NAME}
    for t in ${(k)D_TOP}; do known[${t#*/}]=1; done
    for e in $E_ORDER; do
        [[ ${E_KIND[$e]} == autoload ]] && { dec ${E_PART[$e]}; known[$REPLY]=1 }
    done
    n=${#C_NAME}
    for (( i = 1; i <= n; i++ )); do
        name=${C_NAME[i]}
        (( ${+known[$name]} || ${+DEFN[${C_KEY[i]%%/*}/$name]} )) || continue
        key=${C_KEY[i]}$TAB$name
        # builtin and command never run a function
        if (( C_BYP[i] )); then byp[$key]=1
        elif (( ! ${+first[$key]} )); then first[$key]=${C_POS[i]}; found[${C_KEY[i]}]+=$name$NL
        elif (( C_POS[i] < ${first[$key]} )); then first[$key]=${C_POS[i]}
        fi
    done
    # generated entries are numbered per containing entity: every function that eval text
    # defines there has one, with or without calls
    for e in $E_ORDER; do
        [[ ${E_KIND[$e]} == gen ]] || continue
        part=${${E_PART[$e]}%.gen.<->}
        if [[ $part == .body. ]]; then pkey=${E_FILE[$e]}/B
        else dec $part; pkey=${E_FILE[$e]}/N:$REPLY; fi
        docgens[$pkey]+="${${E_PART[$e]}##*.gen.}:$e "
    done
    for pkey in ${(u)G_PARENT} ${(k)docgens:|G_PARENT}; do
        scanned=()
        n=${#G_KEY}
        for (( i = 1; i <= n; i++ )); do
            [[ ${G_PARENT[i]} == $pkey ]] || continue
            scanned+=( ${G_KEY[i]} )
        done
        docs=( ${${(on)=docgens[$pkey]}#*:} )
        if (( ${#docs} == ${#scanned} )); then
            for (( i = 1; i <= ${#docs}; i++ )); do genmap[${docs[i]}]=${scanned[i]}
                line=${G_LINE[${G_KEY[(ie)${scanned[i]}]}]}
                [[ ${E_SRC[${docs[i]}]} == *:$line ]] || { show ${docs[i]}; fail b "$REPLY: the entry states ${E_SRC[${docs[i]}]}, eval defines the function at line $line" }
            done
        else
            who=${${pkey/%\/B//(script body)}/\/N://}
            fail b "$who: generated entries: ${#docs}; functions that the scan finds in eval text there: ${#scanned}"
        fi
    done
    for e in $E_ORDER; do
        case ${E_KIND[$e]} in
            (autoload) (( nauto++ )); continue ;;
            (body) key=${E_FILE[$e]}/B ;;
            (gen) key=${genmap[$e]}; [[ -n $key ]] || continue ;;
            (*) dec ${E_PART[$e]}; key=${E_FILE[$e]}/N:$REPLY ;;
        esac
        (( nchecked++ ))
        visited[$key]=1
        show $e; who=$REPLY
        listed=() prev=0 prevname= order=1
        for t in ${=E_CALLS[$e]}; do
            (( ncallees++ ))
            [[ ${t#*:} == (.body.|*.gen.<->) ]] && continue     # check d reports it
            dec ${t#*:}; name=$REPLY
            if (( ${+listed[$name]} )); then fail b "$who: the callee $name is listed twice"; continue; fi
            listed[$name]=1
            pos=${first[$key$TAB$name]}
            if [[ -n $pos ]]; then (( ncmd++ ))
            elif word-search $key $name; then
                (( nword++ ))
                fail b "$who: the callee $name is at no command position; the name is only a word at line $(( REPLY / 1000000 ))"; continue
            else fail b "$who: the callee $name does not occur in the body"; continue
            fi
            if (( order && pos <= prev )); then
                fail b "$who: $prevname (first at line $(( prev / 1000000 ))) is listed before $name (first at line $(( pos / 1000000 )))"
                order=0
            fi
            prev=$pos prevname=$name
        done
        for name in ${(f)found[$key]}; do
            (( nfound++ ))
            (( ${+listed[$name]} )) || fail b "$who: calls $name at line $(( ${first[$key$TAB$name]} / 1000000 )), but the entry does not list it"
        done
    done
    # a function without an entry is a failure of check a; a script body has no definition to miss
    for key in ${(M)${(ok)found}:#*/B}; do
        (( ${+visited[$key]} )) && continue
        name=${found[$key]%%$NL*}
        fail b "${key%/B}/(script body): calls $name at line $(( ${first[$key$TAB$name]} / 1000000 )), but the file has no script body entry"
    done
    SUMMARY[b]="Bodies compared: $nchecked. Documented callees: $ncallees ($ncmd at a command position, $nword by word search). Callees found by the scan: $nfound. Uses after builtin or command, not counted: ${#byp}. Autoload entries without a body in the sources: $nauto."
}

check-c() {
    local e t who
    integer ncalls=0 nby=0
    for e in $E_ORDER; do
        for t in ${=E_CALLS[$e]}; do
            (( ncalls++ ))
            (( ${+E_KIND[$t]} )) || continue    # check d reports it
            [[ " ${E_BY[$t]}" == *" $e "* ]] && continue
            show $e; who=$REPLY; show $t
            fail c "$who calls $REPLY, but $REPLY does not list it under Called by"
        done
        for t in ${=E_BY[$e]}; do
            (( nby++ ))
            show $e; who=$REPLY
            [[ ${(M)#${=E_BY[$e]}:#$t} == 1 ]] || { fail c "$who lists the caller $t more than once"; continue }
            if (( ! ${+E_KIND[$t]} )); then fail c "$who is called by $t, which has no entry"; continue; fi
            [[ " ${E_CALLS[$t]}" == *" $e "* ]] && continue
            show $t
            fail c "$who lists $REPLY under Called by, but $REPLY does not call it"
        done
    done
    SUMMARY[c]="$ncalls calls, $nby called-by"
}

check-d() {
    local e t who want f
    local -A autoent src
    integer ndef=0 nauto=0 i
    # the files that a file sources, the last one first
    for (( i = 1; i < ${#T_TEXT}; i++ )); do
        [[ ${T_TEXT[i]#*$US} == (source|.) ]] && src[${T_TEXT[i]%%/*}]="${${(Q)T_TEXT[i+1]#*$US}:t} ${src[${T_TEXT[i]%%/*}]}"
    done
    for e in $E_ORDER; do
        [[ ${E_KIND[$e]} == autoload ]] || continue
        show $e
        autoent[$REPLY]=1
        # an autoload command in its file must name the function
        (( ${+AUTOWORDS[$REPLY]} )) || fail d "$REPLY: documented as an autoload function, but no autoload command in the file names it"
    done
    for e in $E_ORDER; do
        for t in ${=E_CALLS[$e]}; do
            show $e; who=$REPLY
            if (( ! ${+E_KIND[$t]} )); then fail d "$who: the callee $t has no entry"; continue; fi
            show $t
            case ${E_KIND[$t]} in
                (autoload) (( nauto++ )) ;;
                (function)
                    if (( ${+DEFN[$REPLY]} )); then (( ndef++ ))
                    else fail d "$who: the callee $REPLY is not defined in the sources"; fi ;;
                (*) fail d "$who: the callee $REPLY is no function (its entry is ${E_KIND[$t]})"; continue ;;
            esac
            # the caller's own file wins, then the one that it sources last, then the first source
            # file; a definition before an autoload
            want=
            for f in ${E_FILE[$e]} ${=src[${E_FILE[$e]}]} ${SOURCES:t}; do
                (( ${+D_TOP[$f/${REPLY#*/}]} )) && { want=$f; break }
                [[ $f == ${E_FILE[$e]} ]] && (( ${+DEFN[$f/${REPLY#*/}]} )) && { want=$f; break }
            done
            [[ -z $want ]] && for f in ${E_FILE[$e]} ${SOURCES:t}; do
                (( ${+autoent[$f/${REPLY#*/}]} )) && { want=$f; break }
            done
            [[ -z $want || $want == ${REPLY%%/*} ]] || fail d "$who: the callee ${REPLY#*/} links to ${REPLY%%/*}, the call runs the one in $want"
        done
    done
    SUMMARY[d]="$(( ndef + nauto )) callees resolve to an entry: $ndef defined functions, $nauto autoload functions"
}

# pdf-dests FILE: print "pages N", then "NAME PAGE" for every named destination fn:* and end:*.
# Asciidoctor PDF keeps the id of an anchor as the name of a destination.
# shortcut: reads what Prawn writes (one classic xref table, an indirect name tree with ASCII
# names), upgrade when the PDF comes from another producer or is rewritten after the build
pdf-dests() {
    setopt localoptions nomultibyte     # byte offsets
    local LC_ALL=C
    local data=$(<$1) line name text catalog
    local -A off next pageno destobj
    local -a sorted
    integer xrefoff n=0 root=0 pages=0 i
    die() { print -r -- "error: $1"; exit 2 }
    [[ ${data[-1024,-1]} == (#b)*startxref[[:space:]]##(<->)[[:space:]]##%%EOF* ]] || die "no startxref"
    xrefoff=$match[1]
    [[ ${data[xrefoff+1,xrefoff+4]} == xref ]] || die "a cross-reference stream is not supported"
    for line in "${(@f)data[xrefoff+5,-1]}"; do
        if [[ $line == (#b)(<->)' '(<->)' '([nf])[[:space:]]# ]]; then
            [[ $match[3] == n ]] && off[$n]=$(( 10#$match[1] ))
            (( n++ ))
        elif [[ $line == (#b)(<->)' '<->[[:space:]]# ]]; then n=$match[1]
        elif [[ $line == */Prev' '* ]]; then die "an incremental update is not supported"
        elif [[ $line == (#b)*/Root' '(<->)' '<->' R'* ]]; then root=$match[1]
        fi
    done
    (( root )) || die "no /Root in the trailer"
    sorted=( ${(on)off} $xrefoff )
    for (( i = 1; i < ${#sorted}; i++ )); do next[${sorted[i]}]=${sorted[i+1]}; done
    # obj N: REPLY = text of object N
    obj() {
        integer o=${off[$1]:--1}
        (( o >= 0 )) || die "object $1 is missing"
        REPLY=${data[o+1,${next[$o]}]}
        [[ $REPLY == $1' '<->' obj'* ]] || die "object $1 is not at its xref offset"
        REPLY=${${REPLY#*obj}%%endobj*}
    }
    # ref KEY TEXT: REPLY = number of the object that /KEY points to
    ref() {
        [[ $2 == (#b)*/$1[[:space:]]##(<->)' '<->' R'* ]] && REPLY=$match[1] && return
        [[ $2 == */$1[[:space:]]#('<<'|'[')* ]] && die "an inline /$1 is not supported"
        return 1
    }
    walk-pages() {
        local kid text
        obj $1; text=$REPLY
        if [[ $text == */Type[[:space:]]#/Pages* ]]; then
            [[ $text == (#b)*/Kids[[:space:]]#'['([^']']#)']'* ]] || die "page tree node $1 has no /Kids"
            # "N 0 R": 0 is the generation number
            for kid in ${(M)${=match[1]}:#<->}; do (( kid )) && walk-pages $kid; done
        else
            pageno[$1]=$(( ++pages ))
        fi
    }
    walk-names() {
        local text arr kid
        obj $1; text=$REPLY
        if [[ $text == (#b)*/Kids[[:space:]]#'['([^']']#)']'* ]]; then
            for kid in ${(M)${=match[1]}:#<->}; do (( kid )) && walk-names $kid; done
        elif [[ $text == (#b)*/Names[[:space:]]#'['(*)']'* ]]; then
            arr=$match[1]
            while [[ $arr == (#b)[[:space:]]#'('([^'()\\']#)')'[[:space:]]#(<->)' '<->' R'(*) ]]; do
                destobj[$match[1]]=$match[2] arr=$match[3]
            done
            [[ $arr == [[:space:]]# ]] || die "unsupported name tree entry: ${arr[1,60]}"
        fi
    }
    obj $root; catalog=$REPLY
    ref Pages $catalog || die "no /Pages in the catalog"
    walk-pages $REPLY
    if ref Names $catalog; then
        obj $REPLY
        ref Dests $REPLY && walk-names $REPLY
    fi
    (( ${#destobj} )) || die "no named destinations"
    print -r -- "pages $pages"
    for name in ${(ok)destobj}; do
        [[ $name == (fn|end):* ]] || continue
        obj ${destobj[$name]}
        [[ $REPLY == (#b)[[:space:]]#'['[[:space:]]#(<->)' '<->' R'* ]] || die "unsupported destination for $name: ${REPLY[1,60]}"
        print -r -- "$name ${pageno[$match[1]]:-0}"
    done
}

check-e() {
    local pdf=$OPT_PDF out l e who
    local -A page
    local -a extra
    integer pages=0 npdf=0 s
    [[ -r $pdf ]] || { fail e "the PDF $pdf is missing"; return }
    for l in $DOCDIR/*.adoc(N); do
        [[ $l -nt $pdf ]] && { fail e "the PDF $pdf is older than $l; build it again"; return }
    done
    out=$(pdf-dests $pdf) || { fail e "$pdf cannot be read: ${out#error: }"; return }
    for l in ${(f)out}; do
        if [[ $l == pages\ * ]]; then pages=${l#pages }
        else
            page[${l% *}]=${l##* }
            [[ $l == fn:* ]] && { (( npdf++ )); (( ${+E_KIND[${${l% *}#fn:}]} )) || extra+=( ${${l% *}#fn:} ) }
        fi
    done
    for e in $E_ORDER; do
        show $e; who=$REPLY
        s=${page[fn:$e]:-0}
        if (( ! ${+page[fn:$e]} )); then fail e "$who: no start anchor in the PDF"
        elif (( ! ${+page[end:$e]} )); then fail e "$who: no end anchor in the PDF (starts on page $s)"
        elif (( s == 0 || s != ${page[end:$e]} )); then fail e "$who: starts on page $s and ends on page ${page[end:$e]}"
        fi
    done
    (( npdf == ${#E_ORDER} )) || fail e "the PDF has $npdf entries, the AsciiDoc has ${#E_ORDER}${extra:+; only in the PDF: ${extra[1,5]}}"
    SUMMARY[e]="${#E_ORDER} entries in the AsciiDoc, $npdf in the PDF, $pages pages"
}

check-f() {
    local repo=$OPT_REPO base=$OPT_BASELINE now want l
    local -a a b
    if [[ -z $repo ]]; then
        repo=$(GIT_OPTIONAL_LOCKS=0 command git -C ${SOURCES[1]:A:h} rev-parse --show-toplevel 2>/dev/null) ||
            { fail f "${SOURCES[1]} is not inside a git repository; name one with --repo"; return }
    fi
    [[ -n $base ]] || { fail f "no baseline; name the file with --baseline"; return }
    [[ -r $base ]] || { fail f "the baseline $base is missing"; return }
    now=$(GIT_OPTIONAL_LOCKS=0 command git -C $repo status --short 2>&1) ||
        { fail f "git status fails in $repo: ${now%%$NL*}"; return }
    want=$(<$base)
    a=( ${(f)now} ) b=( ${(f)want} )
    for l in ${a:|b}; do fail f "not in the baseline: $l"; done
    for l in ${b:|a}; do fail f "only in the baseline: $l"; done
    [[ $now == "$want" ]] || (( FAILN[f] )) || fail f "same lines as the baseline, in another order"
    SUMMARY[f]="lines of git status --short in $repo: ${#a}; lines of the baseline $base: ${#b}"
}

# ------------------------------------------------------------------------------------------
# main
# ------------------------------------------------------------------------------------------

while [[ $1 == --* ]]; do
    case $1 in
        (--pdf) (( $# >= 2 )) || usage; OPT_PDF=$2; shift 2 ;;
        (--repo) (( $# >= 2 )) || usage; OPT_REPO=$2; shift 2 ;;
        (--baseline) (( $# >= 2 )) || usage; OPT_BASELINE=$2; shift 2 ;;
        (--only) (( $# >= 2 )) || usage; OPT_ONLY=$2; shift 2 ;;
        (--) shift; break ;;
        (*) usage ;;
    esac
done
(( $# >= 2 )) || usage
DOCDIR=$1; shift
SOURCES=( "$@" )
: ${OPT_PDF:=$DOCDIR/zsdoc.pdf}
for c in a b c d e f; do RUN[$c]=1; done
if [[ -n $OPT_ONLY ]]; then
    for c in a b c d e f; do RUN[$c]=0; done
    for c in ${(s:,:)OPT_ONLY}; do
        [[ $c == [a-f] ]] || usage
        RUN[$c]=1
    done
fi

# identifiers encode characters as code points: decoding needs a UTF-8 locale
for c in '' en_US.UTF-8 C.UTF-8; do
    [[ -n $c ]] && LC_ALL=$c
    [[ ${(#):-8734} == ∞ ]] && break
done 2>/dev/null
[[ ${(#):-8734} == ∞ ]] || { print -u2 "check-docs: no UTF-8 locale"; exit 2 }

# missing INPUT LETTERS: a check whose input is missing fails
missing() {
    local c
    for c in ${(s::)2}; do (( RUN[$c] )) && fail $c "input is missing: $1"; done
}

if (( RUN[a] + RUN[b] + RUN[c] + RUN[d] + RUN[e] )); then
    for src in $SOURCES; do
        doc=$DOCDIR/${src:t}.adoc
        if [[ -r $doc ]]; then read-doc $doc ${src:t}
        else missing $doc abcde; fi
    done
fi
if (( RUN[a] + RUN[b] + RUN[d] )); then
    for src in $SOURCES; do [[ -r $src ]] || missing $src abd; done
    scan-sources
    count-defs
    for l in $NOTES; do print -r -- "note: $l"; done
fi
for c in a b c d e f; do (( RUN[$c] )) && check-$c; done

integer nrun=0 nfail=0
typeset -a failed
for c in a b c d e f; do
    if (( ! RUN[$c] )); then print -r -- "$c: not run (--only $OPT_ONLY)"; continue; fi
    (( nrun++ ))
    if (( FAILN[$c] )); then
        (( nfail++ )); failed+=( $c )
        print -r -- "$c: FAIL - ${FAILN[$c]} failure${${FAILN[$c]:#1}:+s}${SUMMARY[$c]:+; ${SUMMARY[$c]}}"
        print -rl -- "    "${^${(M)FAILS:#$c: *}#$c: }
        (( FAILN[$c] > 20 )) && print -r -- "    ... and $(( FAILN[$c] - 20 )) more"
    else
        print -r -- "$c: ok - ${SUMMARY[$c]}"
    fi
done
if (( nfail )); then
    printf 'check-docs: FAIL - %d of %d checks failed (%s) in %.1f s\n' $nfail $nrun ${(j:, :)failed} $SECONDS
    exit 1
fi
if (( nrun < 6 )); then
    printf 'check-docs: ok - %d of 6 checks ran and passed in %.1f s; this is not a full verification (--only %s)\n' $nrun $SECONDS $OPT_ONLY
else
    printf 'check-docs: ok - all 6 checks passed in %.1f s\n' $SECONDS
fi

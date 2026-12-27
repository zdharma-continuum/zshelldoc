# vim:ft=zsh

# pdf-dests FILE: print "pages N", then "NAME PAGE" for every named destination fn:* and end:*.
# Asciidoctor PDF keeps the id of an anchor as the name of a destination.
# shortcut: reads what Prawn writes (one classic xref table, an indirect name tree with ASCII
# names), upgrade when the PDF comes from another producer or is rewritten after the build
pdf-dests() {
    setopt localoptions extendedglob typesetsilent nomultibyte     # byte offsets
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
            # an escaped character, as in see\(1\), is no paren of the string
            arr=${match[1]//\\?/}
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

# vim: set expandtab filetype=zsh shiftwidth=4 softtabstop=4 tabstop=4:

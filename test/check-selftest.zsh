#!/usr/bin/env zsh
#
# check-selftest.zsh - self-test of check-docs.zsh
#
# usage: zsh -f test/check-selftest.zsh
#
# Writes a small source file with its documents, a PDF and a git repository to a temporary
# directory. check-docs.zsh must pass there, and each seeded fault must make exactly the
# expected checks fail with the expected message. Needs git.
#
# Exit status: 0 every case gives the expected result, 1 otherwise.

emulate -R zsh
setopt extendedglob noaliases

typeset -g here=${0:A:h} NL=$'\n' tmp doc
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_COMMON_DIR GIT_PREFIX
typeset -gi cases=0 bad=0
tmp=$(mktemp -d ${TMPDIR:-/tmp}/check-selftest.XXXXXX) || exit 2
trap '[[ -d $tmp && $tmp == */check-selftest.* ]] && rm -rf -- $tmp' EXIT
mkdir $tmp/doc && git init -q $tmp/repo 2>/dev/null || { print -u2 "check-selftest: git init fails"; exit 2 }
doc=$tmp/doc/h.zsh.adoc

# the source: calls in every position that the checks must tell apart
cat > $tmp/repo/h.zsh <<'END-OF-SOURCE'
autoload -Uz \
    is-at-least; zmodload zsh/zpty

.helper() { print one }
→other() { print two }

# the scanner does not see the command after "if (( ))": the word search finds it
shortif() {
    if (( $# )) .helper
    →other
}

usesbuiltin() {
    builtin .helper
    command →other
    →other
}

withgen() {
    eval "function $1 { .helper }"
}

dyn() {
    $1 arg
    .helper
}

passer() {
    trap '.helper' INT
    zle -N w →other
    →other  # .helper in a comment
}

nested-outer() {
    "inner"() { .helper }
    inner
    cat <<END
→other in a here-document, $(.helper) in its substitution
END
}

is-at-least 5.0 && .helper
eval "top_$x() { →other }"
eval "print x; \
    cont_$x() { .helper }"

late() {
    eval "open_$1() { .helper; $2"
}
END-OF-SOURCE
# staged, so that the status does not depend on the user's setting for untracked files
git -C $tmp/repo add h.zsh
GIT_OPTIONAL_LOCKS=0 git -C $tmp/repo status --short > $tmp/baseline

# link ID: REPLY = a function link as zsd writes it
link() { REPLY="xref:h.zsh.adoc#fn:h.2e.zsh:${1}[\`pass:c[$1]\`]" }

# entry ID CALLS CALLERS SOURCE [FIELDS]: one entry in the markup of zsd
#   CALLS, CALLERS  lists of ids; FIELDS  lines between Called by and Source
entry() {
    local id=$1 t
    local -a l none
    print -r -- "[[fn:h.2e.zsh:$id]]${NL}== pass:c[$id]${NL}${NL}[%unbreakable]${NL}--${NL}....${NL}$id \"\$@\"${NL}....${NL}"
    print -r -- "pass:c[Summary.]${NL}${NL}[%hardbreaks]${NL}pass:c[Calls:: in a description is no field]${NL}"
    print -r -- "[horizontal]${NL}Arguments::${NL}\`pass:c[\$1]\`"
    for t in ${=2}; do link $t; l+=( ". $REPLY" ); done
    if (( $#l )); then print -r -- "Calls::"; print -rl -- $l
    elif [[ $id == late ]]; then print -r -- "Calls::${NL}Unknown callee: the text of \`\`eval\`\` does not parse before run time"
    else none+=( calls ); fi
    [[ $id == dyn ]] && print -r -- "${NL}+${NL}Unknown callee: the command word \`pass:c[\$1]\` is computed at run time"
    l=(); for t in ${=3}; do link $t; l+=( $REPLY ); done
    if (( $#l )); then print -r -- "Called by::${NL}pass:c[h.zsh]:${NL}${(pj:,\n:)l}"; else none+=( callers ); fi
    [[ -n $5 ]] && print -r -- $5
    (( $#none )) && print -r -- "None:: options, ${(j:, :)none}"
    print -r -- "Source:: $4[[end:h.2e.zsh:$id]]${NL}--${NL}"
}

# mkpdf [ID]: a PDF with the anchors of every entry on page 1; the entry ID ends on page 2
mkpdf() {
    local -a ids objs names
    local id pdf xref
    integer i
    ids=( ${${(M)${(f)"$(<$doc)"}:#'[[fn:'*']]'}//(\[\[fn:|\]\])/} )
    objs=( '<< /Type /Catalog /Pages 2 0 R /Names 5 0 R >>' '<< /Type /Pages /Kids [3 0 R 4 0 R] /Count 2 >>'
           '<< /Type /Page /Parent 2 0 R >>' '<< /Type /Page /Parent 2 0 R >>' '<< /Dests 6 0 R >>' '' )
    for id in $ids; do
        names+=( "(end:$id) $(( $#objs + 1 )) 0 R" )
        [[ $id == *:$1 ]] && objs+=( '[4 0 R /XYZ 0 800 null]' ) || objs+=( '[3 0 R /XYZ 0 100 null]' )
        names+=( "(fn:$id) $(( $#objs + 1 )) 0 R" ); objs+=( '[3 0 R /XYZ 0 800 null]' )
    done
    objs[6]="<< /Names [${(j: :)names}] >>"
    pdf="%PDF-1.4$NL" xref="xref${NL}0 $(( $#objs + 1 ))${NL}0000000000 65535 f $NL"
    for (( i = 1; i <= $#objs; i++ )); do
        xref+="${(l:10::0:)${#pdf}} 00000 n $NL"
        pdf+="$i 0 obj$NL${objs[i]}${NL}endobj$NL"
    done
    print -rn -- "$pdf${xref}trailer$NL<< /Size $(( $#objs + 1 )) /Root 1 0 R >>${NL}startxref$NL${#pdf}$NL%%EOF$NL" > $tmp/doc/zsdoc.pdf
}

# fixture: the correct documents
fixture() {
    link passer
    {
        print -r -- "[[file:h.2e.zsh]]${NL}= pass:c[h.zsh]${NL}"
        entry .body. 'is-at-least .2e.helper' '' 'pass:c[h.zsh]:1'
        entry .2e.helper '' '.body. shortif withgen.gen.1 dyn nested-outer inner .body..gen.2' 'pass:c[h.zsh]:4' "Referenced by::${NL}passed by name in: $REPLY"
        entry .2192.other '' 'shortif usesbuiltin passer .body..gen.1' 'pass:c[h.zsh]:5'
        entry shortif '.2e.helper .2192.other' '' 'pass:c[h.zsh]:8'
        entry usesbuiltin .2192.other '' 'pass:c[h.zsh]:13' 'Uses:: `builtin`, `command`'
        entry withgen '' '' 'pass:c[h.zsh]:19'
        entry withgen.gen.1 .2e.helper '' 'pass:c[h.zsh]:20'
        entry dyn .2e.helper '' 'pass:c[h.zsh]:23'
        entry passer .2192.other '' 'pass:c[h.zsh]:28'
        entry nested-outer 'inner .2e.helper' '' 'pass:c[h.zsh]:34'
        entry inner .2e.helper nested-outer 'pass:c[h.zsh]:35'
        entry .body..gen.1 .2192.other '' 'pass:c[h.zsh]:43'
        entry .body..gen.2 .2e.helper '' 'pass:c[h.zsh]:45'
        entry late '' '' 'pass:c[h.zsh]:47'
        entry is-at-least '' .body. 'autoload function (loaded from $fpath, not defined in pass:c[h.zsh])'
    } > $doc
}

# change OLD NEW: replace the one OLD in the documents
change() {
    local text=$(<$doc)
    [[ $text == *$1* ]] || { print -r -- "FAIL  the fixture does not hold: $1"; (( bad++ )) }
    print -r -- "${text/$1/$2}" > $doc
}

# drop ID: remove the entry ID from the documents
drop() {
    local text=$(<$doc) a="[[fn:h.2e.zsh:$1]]" b="[[end:h.2e.zsh:$1]]$NL--$NL"
    print -r -- "${text%%$a*}${text#*$b}" > $doc
}

# expect CASE FAILED MESSAGE: check-docs.zsh must fail exactly the checks FAILED and print MESSAGE
expect() {
    local out last
    integer rc
    # sourced in a subshell: the checker runs in the zsh that runs this test
    out=$( source $here/check-docs.zsh --baseline $tmp/baseline $tmp/doc $tmp/repo/h.zsh 2>&1 ); rc=$?
    last=${out##*$NL}
    (( cases++ ))
    if [[ -z $2 && $rc == 0 && $last == *"all 6 checks passed"* ]] ||
       [[ -n $2 && $rc == 1 && $last == *"($2)"* && $out == *$3* ]]; then
        print -r -- "ok    $1"
    else
        print -r -- "FAIL  $1: expected ${2:+the failed checks ($2) and the message '$3'}${2:+, }got status $rc and:"
        print -rl -- "      "${^${(f)out}}
        (( bad++ ))
    fi
}

fixture; mkpdf
expect 'correct documents' ''

fixture; drop withgen; mkpdf
expect 'a: an entry is removed' a 'h.zsh/withgen: defined at line 19, but it has no entry'

fixture; link inner; t=". $REPLY"; link .2e.helper; change "$t$NL. $REPLY" ". $REPLY$NL$t"; mkpdf
expect 'b: two callees are swapped' b 'h.zsh/nested-outer: .helper (first at line 38) is listed before inner (first at line 36)'

fixture; link .2192.other; change "Calls::$NL. $REPLY${NL}Uses:: \`builtin\`, \`command\`${NL}None:: options, callers" "Uses:: \`builtin\`, \`command\`${NL}None:: options, calls, callers"
link usesbuiltin; change "$REPLY,$NL" ''; mkpdf
expect 'b: a callee is missing' b 'h.zsh/usesbuiltin: calls →other at line 16, but the entry does not list it'

fixture; link dyn; change "$REPLY,$NL" ''; mkpdf
expect 'c: a caller is removed' c 'h.zsh/dyn calls h.zsh/.helper, but h.zsh/.helper does not list it under Called by'

fixture; change "None:: options, callers${NL}Source:: pass:c[h.zsh]:28" ". xref:h.zsh.adoc#fn:h.2e.zsh:print[print]${NL}None:: options, callers${NL}Source:: pass:c[h.zsh]:28"; mkpdf
expect 'd: a callee is no function' 'b, d' 'h.zsh/passer: the callee h.2e.zsh:print has no entry'

fixture; entry zmodload '' '' 'autoload function (loaded from $fpath, not defined in pass:c[h.zsh])' >> $doc; mkpdf
expect 'd: an autoload entry without an autoload command' 'b, d' 'h.zsh/zmodload: documented as an autoload function, but no autoload command in the file names it'

fixture; mkpdf dyn
expect 'e: an entry ends on the next page' e 'h.zsh/dyn: starts on page 1 and ends on page 2'

fixture; mkpdf; touch -t 200001010000 $tmp/doc/zsdoc.pdf
expect 'e: the PDF is older than the documents' e 'build it again'

fixture; change 'pass:c[h.zsh]:28' 'pass:c[h.zsh]:27'; mkpdf
expect 'a: an entry states a wrong line' a 'the entry states line 27, the first definition is at line 28'

fixture; change 'pass:c[h.zsh]:20' 'pass:c[h.zsh]:19'; mkpdf
expect 'b: a generated entry states a wrong line' b 'eval defines the function at line 20'

fixture; change 'the text of ``eval`` does not parse before run time' 'the command word is computed at run time'; mkpdf
expect 'b: eval text that does not parse is not stated' b 'h.zsh/late: generated entries: 0; functions that the scan finds in eval text there: 1'

fixture; link dyn; change "$REPLY,$NL" "$REPLY,$NL$REPLY,$NL"; mkpdf
expect 'c: a caller is listed twice' c 'more than once'

fixture; link passer; change "None:: options, callers${NL}Source:: pass:c[h.zsh]:28" "None:: options, calls, callers${NL}Source:: pass:c[h.zsh]:28"; mkpdf
expect 'c: calls are listed and stated as none' 'b, c' 'lists calls and states that there are none'

fixture; mkpdf; print > $tmp/repo/new-file; git -C $tmp/repo add new-file
expect 'f: the repository has a new file' f 'not in the baseline: A  new-file'

if (( bad )); then print -r -- "check-selftest: FAIL - $bad of $cases cases"; exit 1; fi
print -r -- "check-selftest: ok - $cases cases"

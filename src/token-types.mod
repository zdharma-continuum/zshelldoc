emulate -L zsh
setopt extended_glob no_octal_zeroes no_short_loops null_glob typeset_silent warn_create_global

typeset -gA TOKEN_TYPES
TOKEN_TYPES=(
    # Precommand
    '-' 1
    'builtin' 1
    'command' 1
    'doas' 1
    'eatmydata' 1
    'exec' 1
    'nice' 1
    'nocorrect' 1
    'noglob' 1
    'pkexec' 1
    'setsid' 1
    'ssh-agent' 1
    'stdbuf' 1
    'sudo' 1
    # Control flow - tokens that at "command position" are followed by a command
    $'\x28' 2 # (
    $'\x7b' 2 # {
    '!' 2 # reserved word; unrelated to $histchars[1]
    '()' 2
    'coproc' 2
    'do' 2
    'elif' 2
    'else' 2
    'if' 2
    'then' 2
    'time' 2
    'until' 2
    'while' 2
    # Command separators
    '&&' 3
    '|' 3
    '||' 3

    '&!' 4
    '&' 4
    '&|' 4
    ';' 4
    '|&' 4
)

# reply = the shell words of the text $1. The comments are missing: with the flag "c" to keep them,
# one behind "done" in $( ) is a syntax error there, and the rest of the text becomes one word
zsd-lex() {
    local text=$1
    # the lexer takes the "#" of a glob flag, "(#i)", for a comment: hide it, except in "$(#"
    text=${text//(#b)"(#"([a-zA-Z][^[:space:]\)]#\))/($'\x01'$match[1]}
    text=${text//"\$("$'\x01'/\$(#}
    reply=(${(Z+Cn+)text})
    reply=("${(@)reply//$'\x01'/#}")
}

# Status 1: zsh cannot parse the text $1, or it takes the rest of it for a here-document with one of
# the delimiters $2... Then a nested function has no entry, and its words count for the outer one
zsd-scan-parses() {
    (
        # with no_short_loops, "for x (a b) print $x" does not parse
        emulate -R zsh
        functions[zsd-scan-text]=$1
        (( ${+functions[zsd-scan-text]} )) && [[ -z ${(M)@[2,-1]:#${functions[zsd-scan-text]##*$'\n'}} ]]
    ) 2>/dev/null
}

# The scanners call this for each word, in order. start = 1: a command can start here. code = 0: the
# word is part of an array, a condition or a case pattern, where "{" and "function" are plain text
zsd-scan-context() {
    start=0 code=0
    # "(#i)" is a glob flag
    [[ $token != \#* || ( $prev_token$spaces = "(" && $token = \#[a-zA-Z][^[:space:]]# ) ]]
    comment=$?
    # "function {a,b}() { ... }" counts for the first name, like "function a b { ... }"
    [[ $token = "()" && $prev_token = "}" ]] && prev_token=${ZSD_PB_WORDS[i-2]%%,*}
    # a "}" at the start of a line ends a function, also when the end of a pattern was missed. In a
    # pattern it is the end of "case word { ... }", but not in "})" and "}|x)"
    [[ $token = "}" && ( $spaces = *$'\n' ||
        ( $ctx = pattern && $parens -eq 0 && $next_spaces$next_token != (")"|"|") ) ) ]] && ctx=
    case $ctx in
        (array)
            [[ $token = "(" ]] && (( ++ parens ))
            [[ $token = ")" ]] && (( parens -- == 0 )) && ctx=
            return
            ;;
        (condition)
            [[ $token = "]]" ]] && ctx=
            return
            ;;
        (case)
            (( comment )) || ctx=word
            ;;
        (word)
            # "case word in" or "case word {"
            if (( ! comment )); then
                [[ $token = (in|"{") ]] && ctx=pattern parens=0 || ctx=
            fi
            ;;
        (pattern)
            if [[ $token = "(" ]]; then
                (( ++ parens ))
                return
            elif [[ $token = ")" && $parens -eq 0 ]]; then
                ctx= lead=1
                return
            elif [[ $token = ")" ]]; then
                (( -- parens )) && return
            elif [[ $parens -gt 0 || $token != (esac|\(*\)) ]]; then
                return
            fi
            # "(a|b)*)" and "(a)|b)" go on after the paren
            [[ $token = esac || ( $next_token != "|" && ( -n $next_spaces || $next_token = \;* ) ) ]] && ctx= lead=1
            return
            ;;
    esac
    # "{a,b}.txt" is plain text, "{}" and "{${x} y}" are blocks
    [[ $token != "{" || -n $next_spaces || $next_token = "}" ||
        ${#${next_token//[^\}]/}} -le ${#${next_token//[^\{]/}} ]] && code=1
    # a backslash at the line end continues the command
    if [[ -z $prev_token || ${spaces//\\(|$'\r')$'\n'/} = *$'\n'* ]]; then
        start=1
    elif [[ $comment -eq 0 || ${TOKEN_TYPES[$prev_token]} = 2 ]]; then
        # a comment behind code is about that code, one behind "else" is about what follows
        start=$lead
    fi
    lead=0
    if [[ $token = *=\( ]]; then
        # "x=( ... ) cmd" runs cmd, "local x=( ... ) y" does not run y
        ctx=array parens=0 lead=$start
    elif [[ $token = "[[" && $start -eq 1 ]]; then
        ctx=condition
    elif [[ $token = case && $start -eq 1 ]]; then
        ctx=case
    elif [[ $token = (";;"|";&"|";|") ]]; then
        ctx=pattern parens=0
    elif [[ $token = ")" || ${TOKEN_TYPES[$token]} = [234] ]]; then
        lead=1
    elif [[ ${TOKEN_TYPES[$token]} = 1 || $token = [[:IDENT:]]##(\[*\]|)(|+)=* ]]; then
        # "IFS=x eval" runs eval, "print - eval" does not
        lead=$start
    fi
}

# vim: set expandtab filetype=zsh shiftwidth=4 softtabstop=4 tabstop=4:

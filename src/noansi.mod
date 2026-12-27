# vim:ft=zsh

# --noansi: print -P writes %F and %B as escape sequences on every terminal
zsd-noansi() {
    print() {
        setopt local_options extended_glob
        local -a match mbegin mend
        [[ $1 = -[^-]#P* || ( $1 = -[^-]* && $2 = -[^-]#P* ) ]] && set -- "${@//(#b)((\%\%)|\%(F\{[^\}]#\}|[fBb]))/$match[2]}"
        builtin print "$@"
    }
}

# vim: set expandtab filetype=zsh shiftwidth=4 softtabstop=4 tabstop=4:

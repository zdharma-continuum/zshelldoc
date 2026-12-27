# Input of the autoload test. Never run: parsed only.
# The golden output is in autoload/. The functions are in autoload-functions/.
autoload -Uz af_self af_loader af_plain af_own
helper() { print hi }
# The own definition wins over the file.
af_own() { helper }
af_self one two
af_loader
af_plain
af_own
# this comment belongs to no function


# The file defines the function, then calls it.
af_loader() {
# The file defines the function, then calls it.
typeset -g AF_LOADED=1
af_loader() { helper; return 3 }
af_loader "$@"
}


:
af_plain() {
af_sub() { eval "$1" }
helper $1
}


# The file holds only the definition.
#
# $1 - first word
af_self() {
# The file holds only the definition.
#
# $1 - first word
af_self() {
    emulate -L zsh
    print -r -- $1 $2
    helper
    return 4
}
}

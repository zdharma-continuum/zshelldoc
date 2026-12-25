#!/bin/bash
# Input of the fallback test. Never executed: parsed only.
# zsh does not parse the case arm that ends in ";;&". The golden output is in fallback/.

# Runs the cases.
main() {
    helper
    case "$1" in
        a) echo a ;;&
        *) echo any ;;
    esac
    other
}

# Says hello.
helper() {
    echo hi
}

other() { helper; }
main "$@"

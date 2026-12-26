# -*- mode: sh; sh-indentation: 4;
# -*-
# vim: ft=zsh sw=4
# Second file of the test. It calls the first one.

myfun1() {
    echo "Cross-calls test"
}

function myfun3() {
    echo "Cross-calls test"
}

uses-command() {
    uname
    mock
}

myfun1
myfun2

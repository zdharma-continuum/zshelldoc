myfun1() {
    echo "Cross-calls test"
}

function myfun2() {
    echo "Cross-calls test"
}

mock() {
    uname() { :; }
    uname
}

myfun1
myfun3

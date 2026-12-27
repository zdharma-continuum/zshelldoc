#!/bin/bash
# Input of the fallback test. Never run: parsed only.
# zsh reads the shift as a here-document that has no end.
names[1<<2]=x

# Says hello.
hello() { echo hi; }
hello

# Input of the comment block test. Never run: parsed only. The golden output is in blocks/.

# synopsis {{{blocks.zsh [options],
# in two lines}}}

# env-vars {{{
# PATH -> paths to executables
# MANPATH -> paths to manuals
# }}}

# Env-Vars {{{
# FOO -> a second block
# }}}

# The words synopsis and env-vars, without a block.
b_words() { :; }

# Usage:
#   b_usage [-q] name
#   b_usage --all
# Returns:
#   the path
b_usage() { print $1 }

# Usage: b_inline name
b_inline() { print $1 }

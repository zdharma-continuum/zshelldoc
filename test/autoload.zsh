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

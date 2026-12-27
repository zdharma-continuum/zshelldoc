# [2.0.0](https://github.com/zdharma-continuum/zshelldoc/compare/v1.1.0...v2.0.0) (2026-12-27)


### Bug Fixes

* add build dir to .gitignore ([6544863](https://github.com/zdharma-continuum/zshelldoc/commit/6544863fbdfe9c2a45f84cdedab3bf9ce838de81))
* **adoc:** repair links and comment blocks ([#24](https://github.com/zdharma-continuum/zshelldoc/issues/24)) ([1050101](https://github.com/zdharma-continuum/zshelldoc/commit/10501019052039e253679ca94725ab30173dcdb9))
* **analyze:** stop failing on long eval text ([#23](https://github.com/zdharma-continuum/zshelldoc/issues/23)) ([2f2ad61](https://github.com/zdharma-continuum/zshelldoc/commit/2f2ad61981e727ead5cb9818aeacffe4d6101b3d))
* change branch for workflows location ([03b7b60](https://github.com/zdharma-continuum/zshelldoc/commit/03b7b60c695289617031929538549d7cdcb8e355))
* **cli:** stop on unknown options ([#18](https://github.com/zdharma-continuum/zshelldoc/issues/18)) ([11045f1](https://github.com/zdharma-continuum/zshelldoc/commit/11045f1d56417b33cb7ac7a85266788fa50dbac9))
* correct zsh shebangs & remove comments ([91cc55f](https://github.com/zdharma-continuum/zshelldoc/commit/91cc55ff3c5419e22f7df238db43bf824ff3dafc))
* **docker:** keep documents and stop on signals ([#25](https://github.com/zdharma-continuum/zshelldoc/issues/25)) ([71e6923](https://github.com/zdharma-continuum/zshelldoc/commit/71e692399dd73a0cc57e10a95083ecba4081b272))
* git ignore build zsd programs ([cf20b32](https://github.com/zdharma-continuum/zshelldoc/commit/cf20b32858aed4e11a2344c044ed407cec225f41))
* install target ([e59993f](https://github.com/zdharma-continuum/zshelldoc/commit/e59993f74cb07b645d34e625fc8133ea1d77ab5c))
* install target ([5015ce3](https://github.com/zdharma-continuum/zshelldoc/commit/5015ce3efcbe06f9538e756d62c6f63acdf038b6))
* logging and recognize functions starting with `.` ([d09cdb2](https://github.com/zdharma-continuum/zshelldoc/commit/d09cdb229fee3af890e3599fa88f2b9769426a43))
* makefile output and phony targets ([b2c4871](https://github.com/zdharma-continuum/zshelldoc/commit/b2c4871b2b371882ef0949426a76350977f37d97))
* Makefile zsd targets ([2181217](https://github.com/zdharma-continuum/zshelldoc/commit/21812175fcaaac2b86b49afedf996157edcc6641))
* **scan:** keep output inside zsdoc ([#9](https://github.com/zdharma-continuum/zshelldoc/issues/9)) ([2f98b98](https://github.com/zdharma-continuum/zshelldoc/commit/2f98b98b6e523fd3635cabb13bf0ddef7a7989ed))
* **scan:** share one tracker of commands ([#22](https://github.com/zdharma-continuum/zshelldoc/issues/22)) ([4ba13aa](https://github.com/zdharma-continuum/zshelldoc/commit/4ba13aae6bb3da17f8eaf368f00f083ea286c5d5))
* **zsd:** run no code from names and arguments ([#21](https://github.com/zdharma-continuum/zshelldoc/issues/21)) ([3f127ff](https://github.com/zdharma-continuum/zshelldoc/commit/3f127ff29e857554e36709290b78b1d848038985))


### Features

* **action:** add a github action ([#16](https://github.com/zdharma-continuum/zshelldoc/issues/16)) ([ceffc8e](https://github.com/zdharma-continuum/zshelldoc/commit/ceffc8e3913e550660ee848608bfc8dbd652710c))
* add commit & file lint ci workflows ([8430a4b](https://github.com/zdharma-continuum/zshelldoc/commit/8430a4ba9e3cc4efea11d0612f3a483319c1575a))
* add commit and file lint ci pipeline ([fe37f07](https://github.com/zdharma-continuum/zshelldoc/commit/fe37f07a91b37f7d02c5c04d4183a8aefd88493c))
* **adoc:** draw call trees with graphviz ([#30](https://github.com/zdharma-continuum/zshelldoc/issues/30)) ([e434aaf](https://github.com/zdharma-continuum/zshelldoc/commit/e434aafe4d609b50c54a84e57dc716b14532edea))
* **adoc:** render one entry per function ([#8](https://github.com/zdharma-continuum/zshelldoc/issues/8)) ([151e767](https://github.com/zdharma-continuum/zshelldoc/commit/151e767f573fce71dcf49cdfbd2cfd9571b56223))
* **adoc:** use less space for each entry ([#29](https://github.com/zdharma-continuum/zshelldoc/issues/29)) ([8eeb017](https://github.com/zdharma-continuum/zshelldoc/commit/8eeb0174f507f331c8feb4d18834d99186366323))
* **analyze:** find calls with the zsh parser ([#7](https://github.com/zdharma-continuum/zshelldoc/issues/7)) ([608185f](https://github.com/zdharma-continuum/zshelldoc/commit/608185fb7290a1d02aeb453c2f08bfa512fdcb61))
* **completion:** add a zsh completion ([#19](https://github.com/zdharma-continuum/zshelldoc/issues/19)) ([56aa92d](https://github.com/zdharma-continuum/zshelldoc/commit/56aa92dd773896d71ed75178c7c66b69e00d4a11))
* follow Makefile conventions ([d59946b](https://github.com/zdharma-continuum/zshelldoc/commit/d59946b8c5ba31325c8d240770df58d46c1add58))
* **html:** add filter, phone and dark layouts ([#10](https://github.com/zdharma-continuum/zshelldoc/issues/10)) ([b5f2ab1](https://github.com/zdharma-continuum/zshelldoc/commit/b5f2ab127ebff9b01dbbee48161c014fee908b02))
* **man:** build man pages with asciidoctor ([#17](https://github.com/zdharma-continuum/zshelldoc/issues/17)) ([5d2cc4e](https://github.com/zdharma-continuum/zshelldoc/commit/5d2cc4eabff35bc2f3c589fc5ad0ca7d5de52ee4))


### BREAKING CHANGES

* **adoc:** the documents have a new layout, and zsdoc/data has no call tree files.

* build: list modules and pass on datadir

An installed zsd could not find its theme in a custom datadir. The
shared noansi helper goes into every program that prints colors.

Signed-off-by: Vladislav Doster <mvdoster@gmail.com>

* fix(adoc): show hooks from every file

A hook mark vanished when another file defined the function. A failed
write now gives a non-zero status.

Signed-off-by: Vladislav Doster <mvdoster@gmail.com>

* fix(adoc): drop comment frames from summaries

Lines such as "# -----" became the summary of a function.

Signed-off-by: Vladislav Doster <mvdoster@gmail.com>

* fix(adoc): put many callers on shared lines

An entry with callers from many files was longer than a page.

Signed-off-by: Vladislav Doster <mvdoster@gmail.com>

* feat(adoc): keep line breaks of file headers

Copyright lines ran together into one sentence.

Signed-off-by: Vladislav Doster <mvdoster@gmail.com>

* feat(adoc): list absent fields on one line

Rows with "none" and the default status hid the useful facts. Return now
starts with the results. Side effects and the causes of an Unknown
stdout move to the new field Notes.

Signed-off-by: Vladislav Doster <mvdoster@gmail.com>

* fix(adoc): tell references from direct callers

None said "callers" although Referenced by named a possible caller.

Signed-off-by: Vladislav Doster <mvdoster@gmail.com>

* fix(adoc): state that eval text is not read

Calls now says that the text of eval does not parse before run time.

Signed-off-by: Vladislav Doster <mvdoster@gmail.com>

* perf(adoc): skip the search for absent blocks

A file without a synopsis or env-vars block made the pattern retry at
every character.

Signed-off-by: Vladislav Doster <mvdoster@gmail.com>

* fix(adoc): complete a summary with only usage

A comment that starts with a lone "Usage:" got a summary that names
nothing. The line below it now completes the summary.

Signed-off-by: Vladislav Doster <mvdoster@gmail.com>

## Changes since v1.1

* zsd finds functions and calls with zsh's own parser. It parses the files
  and never runs them. Some files do not parse as zsh. They go to the word
  scanner of earlier versions.
* A function entry now has a signature, a summary and the fields Arguments,
  Return and Options. Calls lists the direct callees in order of first
  appearance. zsd cannot derive every fact. It
  then prints Unknown with the cause.
* The script body, nested functions, functions generated by eval and
  autoload functions are entries. The document of a file starts with an
  index. The new master document zsdoc.adoc ends with an alphabetical index.
* In a header comment, the first sentence is the summary. A line "$1 - text"
  documents an argument. A line "$REPLY - text" documents a named output.
* New option --version.
* New options --html, --pdf and --title. zsd runs asciidoctor and
  asciidoctor-pdf with the theme and the styles in share/.
* New make target docker. It builds an image with zsd, zsh 5.9.3,
  asciidoctor and asciidoctor-pdf.
* New GitHub Action. It builds the documents in a workflow.
* New option --man. It builds one man page for each file with asciidoctor.
* The call tree is folded and shows the calls of each function once. The
  HTML pages draw it with Graphviz when asciidoctor-diagram is installed.
* Entries take less space. The signature shows only for functions with
  arguments, Calls is one line, and None lists a missing header comment.
* New completion for zsh, share/_zsd. make install copies it.
* zsd stops on an unknown option. Before, it took the option for a file.
  --title=T and -- work now.
* zsd prints one line for each document, and only warnings and errors with
  --quiet. --verbose prints every step. Output to a file or a pipe has no
  colors. NO_COLOR turns them off everywhere.
* zsd no longer needs the tree program. --bash no longer changes the output.
  The documents no longer have the man page layout and the line counts.
* Warnings and errors go to stderr, also with --quiet.
* zsdoc/data has the new directories analysis and calls-legacy. It no longer
  has call_tree.zsd, rev_call_tree.zsd and trees.
* New test/check-docs.zsh checks the documents against the sources.
* A comment at the top of a file can have an empty line after it. It then
  describes the script body and not the first function.
* The text of a here-document no longer adds Uses, Exports, Hook and autoload
  entries. The words of arrays, conditions and case patterns add none either.
* zsd skips a file with the name of an earlier file. It also skips a name that
  breaks AsciiDoc links, such as a--b.zsh. Both give a warning.
* zsd ignores the shell options that ~/.zshenv sets. "sh zsd" no longer runs
  code that is part of a file name.
* The new line None lists what a function does not have. Side effects moved
  from Return to the new field Notes.
* The HTML pages have a filter for function names and a dark mode.
* The PDF footer names the file and the function. Each file starts on a new
  page.

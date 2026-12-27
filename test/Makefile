SHELL = /bin/sh
PROGRAMS = ../zsd ../zsd-transform ../zsd-detect ../zsd-analyze ../zsd-to-adoc
# git keeps no empty directory: the golden directories hold none
PRUNE = find zsdoc -type d -empty -delete

test: selftest nested real-zsyh cross-calls calls fields blocks scan autoload fallback

.PHONY: test selftest nested real-zsyh cross-calls calls fields blocks scan autoload fallback clean
# every test writes ./zsdoc
.NOTPARALLEL:

selftest: $(PROGRAMS)
	@echo "=== Testing: record reader, document checker, file names, install and options ==="
	zsh -f ../zsd-to-adoc --selftest
	zsh -f check-selftest.zsh
	zsh -f names.zsh
	zsh -f install.zsh
	zsh -f cli.zsh
	@echo

nested: $(PROGRAMS) nested.zsh
	@echo "=== Testing: nested.zsh ==="
	rm -rf zsdoc
	../zsd -q nested.zsh
	@zsh -c 'exit 0' || { echo "Zsh unavailable, cannot test if scripts compile (nested.zsh)"; exit 1; }
	@zsh -c 'zcompile "zsdoc/data/bodies/nested.zsh" 2>/dev/null || echo "Error compiling script body"'
	@zsh -c 'zcompile "zsdoc/data/functions/nested.zsh/dummy" 2>/dev/null || echo "Error compiling function: dummy"'
	@zsh -c 'zcompile "zsdoc/data/functions/nested.zsh/test1" 2>/dev/null || echo "Error compiling function: test1"'
	@zsh -c 'zcompile "zsdoc/data/functions/nested.zsh/test2" 2>/dev/null || echo "Error compiling function: test2"'
	@zsh -c 'zcompile "zsdoc/data/functions/nested.zsh/test3" 2>/dev/null || echo "Error compiling function: test3"'
	@zsh -c 'zcompile "zsdoc/data/functions/nested.zsh/test4" 2>/dev/null || echo "Error compiling function: test4"'
	@zsh -c 'zcompile "zsdoc/data/functions/nested.zsh/test5" 2>/dev/null || echo "Error compiling function: test5"'
	@zsh -c 'zcompile "zsdoc/data/functions/nested.zsh/test6" 2>/dev/null || echo "Error compiling function: test6"'
	@find zsdoc/data/functions zsdoc/data/bodies -iname '*.zwc' -exec rm -f \{\} \;
	@$(PRUNE)
	diff -r zsdoc nested
	@echo

real-zsyh: $(PROGRAMS) real-zsyh.zsh
	@echo "=== Testing: real-zsyh.zsh ==="
	rm -rf zsdoc
	../zsd -q real-zsyh.zsh
	@zsh -c 'exit 0' || { echo "Zsh unavailable, cannot test if scripts compile (real-zsyh.zsh)"; exit 1; }
	@zsh -c 'zcompile "zsdoc/data/bodies/real-zsyh.zsh" 2>/dev/null || echo "Error compiling script body"'
	@zsh -c 'zcompile "zsdoc/data/functions/real-zsyh.zsh/_zsh_highlight" 2>/dev/null || echo "Error compiling function: _zsh_highlight"'
	@zsh -c 'zcompile "zsdoc/data/functions/real-zsyh.zsh/_zsh_highlight_add_highlight" 2>/dev/null || echo "Error compiling function: _zsh_highlight_add_highlight"'
	@zsh -c 'zcompile "zsdoc/data/functions/real-zsyh.zsh/_zsh_highlight_apply_zle_highlight" 2>/dev/null || echo "Error compiling function: _zsh_highlight_apply_zle_highlight"'
	@zsh -c 'zcompile "zsdoc/data/functions/real-zsyh.zsh/_zsh_highlight_bind_widgets" 2>/dev/null || echo "Error compiling function: _zsh_highlight_bind_widgets"'
	@zsh -c 'zcompile "zsdoc/data/functions/real-zsyh.zsh/_zsh_highlight_buffer_modified" 2>/dev/null || echo "Error compiling function: _zsh_highlight_buffer_modified"'
	@zsh -c 'zcompile "zsdoc/data/functions/real-zsyh.zsh/_zsh_highlight_call_widget" 2>/dev/null || echo "Error compiling function: _zsh_highlight_call_widget"'
	@zsh -c 'zcompile "zsdoc/data/functions/real-zsyh.zsh/_zsh_highlight_cursor_moved" 2>/dev/null || echo "Error compiling function: _zsh_highlight_cursor_moved"'
	@zsh -c 'zcompile "zsdoc/data/functions/real-zsyh.zsh/_zsh_highlight_load_highlighters" 2>/dev/null || echo "Error compiling function: _zsh_highlight_load_highlighters"'
	@zsh -c 'zcompile "zsdoc/data/functions/real-zsyh.zsh/_zsh_highlight_preexec_hook" 2>/dev/null || echo "Error compiling function: _zsh_highlight_preexec_hook"'
	@find zsdoc/data/functions zsdoc/data/bodies -iname '*.zwc' -exec rm -f \{\} \;
	@$(PRUNE)
	diff -r zsdoc real-zsyh
	@echo

cross-calls: $(PROGRAMS) cross-calls1.zsh cross-calls2.zsh
	@echo "=== Testing: cross-calls1.zsh, cross-calls2.zsh ==="
	rm -rf zsdoc
	../zsd -q cross-calls1.zsh cross-calls2.zsh
	@zsh -c 'exit 0' || { echo "Zsh unavailable, cannot test if scripts compile (cross-calls*.zsh)"; exit 1; }
	@zsh -c 'zcompile "zsdoc/data/bodies/cross-calls1.zsh" 2>/dev/null || echo "Error compiling 1st script body"'
	@zsh -c 'zcompile "zsdoc/data/bodies/cross-calls2.zsh" 2>/dev/null || echo "Error compiling 2nd script body"'
	@zsh -c 'zcompile "zsdoc/data/functions/cross-calls1.zsh/myfun1" 2>/dev/null || echo "Error compiling function: cross-calls1.zsh/myfun1"'
	@zsh -c 'zcompile "zsdoc/data/functions/cross-calls1.zsh/myfun2" 2>/dev/null || echo "Error compiling function: cross-calls1.zsh/myfun2"'
	@zsh -c 'zcompile "zsdoc/data/functions/cross-calls2.zsh/myfun1" 2>/dev/null || echo "Error compiling function: cross-calls2.zsh/myfun1"'
	@zsh -c 'zcompile "zsdoc/data/functions/cross-calls2.zsh/myfun3" 2>/dev/null || echo "Error compiling function: cross-calls2.zsh/myfun3"'
	@find zsdoc/data/functions zsdoc/data/bodies -iname '*.zwc' -exec rm -f \{\} \;
	@$(PRUNE)
	diff -r zsdoc cross-calls
	@echo

# the call constructs: every Calls list in calls/calls.zsh.adoc is the expected one
calls: $(PROGRAMS) calls.zsh
	@echo "=== Testing: calls.zsh ==="
	rm -rf zsdoc
	../zsd -q calls.zsh
	@$(PRUNE)
	diff -r zsdoc calls
	@echo

fields: $(PROGRAMS) fields.zsh
	@echo "=== Testing: fields.zsh ==="
	rm -rf zsdoc
	../zsd -q fields.zsh
	@$(PRUNE)
	diff -r zsdoc fields
	@echo

# synopsis and env-vars blocks, and "Usage:" comments
blocks: $(PROGRAMS) blocks.zsh
	@echo "=== Testing: blocks.zsh ==="
	rm -rf zsdoc
	../zsd -q --scomm blocks.zsh
	@$(PRUNE)
	diff -r zsdoc blocks
	@echo

# Uses, Exports, Environment and Hook come from a word scanner, not from the parser
scan: $(PROGRAMS) scan.zsh
	@echo "=== Testing: scan.zsh ==="
	rm -rf zsdoc
	../zsd -q scan.zsh
	@$(PRUNE)
	diff -r zsdoc scan
	@echo

# autoload-functions/colors writes a file into zsdoc when a pass runs it
autoload: $(PROGRAMS) autoload.zsh
	@echo "=== Testing: autoload.zsh ==="
	rm -rf zsdoc
	../zsd -q -f autoload-functions autoload.zsh
	@$(PRUNE)
	diff -r zsdoc autoload
	@echo

# .bash, not .sh: the lint job of the organization formats every .sh file
fallback: $(PROGRAMS) fallback.bash shift.bash
	@echo "=== Testing: fallback.bash, shift.bash ==="
	rm -rf zsdoc
	../zsd -q fallback.bash shift.bash
	@$(PRUNE)
	diff -r zsdoc fallback
	@echo

clean:
	rm -rf zsdoc

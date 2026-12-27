SHELL = /bin/sh
prefix = /usr/local
bindir = $(prefix)/bin
datadir = $(prefix)/share
srcdir = .

VERSION = 0.1.0
bin_PROGRAMS = zsd zsd-transform zsd-detect zsd-analyze zsd-to-adoc

all: $(bin_PROGRAMS)

zsd: src/zsd.preamble src/zsd.main src/noansi.mod src/pdf-dests.mod
	@cat src/zsd.preamble > zsd
	@echo "" >> zsd
	@cat src/noansi.mod >> zsd
	@echo "" >> zsd
	@cat src/pdf-dests.mod >> zsd
	@echo "" >> zsd
	@cat src/zsd.main >> zsd
	@chmod +x zsd

zsd-transform: src/zsd-transform.preamble src/zsd-transform.main src/zsd-process-buffer src/zsd-trim-indent src/token-types.mod src/noansi.mod
	@cat src/zsd-transform.preamble > zsd-transform
	@echo "" >> zsd-transform
	@cat src/noansi.mod >> zsd-transform
	@echo "" >> zsd-transform
	@echo "zsd-process-buffer() {" >> zsd-transform
	@cat src/zsd-process-buffer >> zsd-transform
	@echo "}" >> zsd-transform
	@echo "" >> zsd-transform
	@echo "zsd-trim-indent() {" >> zsd-transform
	@cat src/zsd-trim-indent >> zsd-transform
	@echo "}" >> zsd-transform
	@echo "" >> zsd-transform
	@cat src/token-types.mod >> zsd-transform
	@echo "" >> zsd-transform
	@cat src/zsd-transform.main >> zsd-transform
	@chmod +x zsd-transform

zsd-detect: src/zsd-detect.preamble src/zsd-detect.main src/zsd-process-buffer src/token-types.mod src/noansi.mod
	@cat src/zsd-detect.preamble > zsd-detect
	@echo "" >> zsd-detect
	@cat src/noansi.mod >> zsd-detect
	@echo "" >> zsd-detect
	@echo "zsd-process-buffer() {" >> zsd-detect
	@cat src/zsd-process-buffer >> zsd-detect
	@echo "}" >> zsd-detect
	@echo "" >> zsd-detect
	@cat src/token-types.mod >> zsd-detect
	@echo "" >> zsd-detect
	@cat src/zsd-detect.main >> zsd-detect
	@chmod +x zsd-detect

zsd-analyze: src/zsd-analyze.preamble src/analyze-args.mod src/analyze-options.mod src/analyze-return.mod src/zsd-analyze.main
	@cat src/zsd-analyze.preamble > zsd-analyze
	@echo "" >> zsd-analyze
	@cat src/analyze-args.mod >> zsd-analyze
	@echo "" >> zsd-analyze
	@cat src/analyze-options.mod >> zsd-analyze
	@echo "" >> zsd-analyze
	@cat src/analyze-return.mod >> zsd-analyze
	@echo "" >> zsd-analyze
	@cat src/zsd-analyze.main >> zsd-analyze
	@chmod +x zsd-analyze

zsd-to-adoc: src/zsd-to-adoc.preamble src/zsd-to-adoc.main src/noansi.mod
	@cat src/zsd-to-adoc.preamble > zsd-to-adoc
	@echo "" >> zsd-to-adoc
	@cat src/noansi.mod >> zsd-to-adoc
	@echo "" >> zsd-to-adoc
	@cat src/zsd-to-adoc.main >> zsd-to-adoc
	@chmod +x zsd-to-adoc

clean:
	rm -f $(bin_PROGRAMS)

test: all
	$(MAKE) -C test test

install:
	mkdir -p $(bindir) $(datadir)/zshelldoc
	cp $(bin_PROGRAMS) $(bindir)
# zsd --html and --pdf look for their files in datadir as well
	sed "s|@datadir@|$$(cd $(datadir) && pwd)|" zsd > $(bindir)/zsd
	cp zsd.config share/zsd-theme.yml share/docinfo.html $(datadir)/zshelldoc/

uninstall:
	@list='$(bin_PROGRAMS)'; test -n "$(bindir)" || list=; \
		files=`for p in $$list; do echo "$$p"; done`; \
		test -n "$$list" || exit 0; \
		echo " ( cd '$(bindir)' && rm -f" $$files ")"; \
		cd "$(bindir)" && rm -f $$files
	rm -rf $(datadir)/zshelldoc

.PHONY: all install uninstall test clean
.NOEXPORT:

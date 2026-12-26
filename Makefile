SHELL = /bin/sh
prefix = /usr/local
bindir = $(prefix)/bin
datadir = $(prefix)/share
srcdir = .

VERSION = 0.1.0
bin_PROGRAMS = zsd zsd-transform zsd-detect zsd-analyze zsd-to-adoc

all: $(bin_PROGRAMS)

# each program is its sources in this order; a source without a suffix is a function body
zsd: src/zsd.preamble src/noansi.mod src/pdf-dests.mod src/zsd.main
zsd-transform: src/zsd-transform.preamble src/noansi.mod src/zsd-process-buffer src/zsd-trim-indent src/token-types.mod src/zsd-transform.main
zsd-detect: src/zsd-detect.preamble src/noansi.mod src/zsd-process-buffer src/token-types.mod src/zsd-detect.main
zsd-analyze: src/zsd-analyze.preamble src/analyze-args.mod src/analyze-options.mod src/analyze-return.mod src/zsd-analyze.main
zsd-to-adoc: src/zsd-to-adoc.preamble src/noansi.mod src/zsd-to-adoc.main

$(bin_PROGRAMS):
	@for f in $^; do \
		case $$f in \
			*.*) cat $$f ;; \
			*) echo "$${f##*/}() {" && cat $$f && echo "}" ;; \
		esac || exit 1; \
		[ $$f = src/$@.main ] || echo; \
	done > $@
	@chmod +x $@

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
# a program cut off by a failed build would count as up to date
.DELETE_ON_ERROR:
.NOEXPORT:

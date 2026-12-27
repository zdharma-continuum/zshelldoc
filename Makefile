SHELL = /bin/sh
prefix = /usr/local
bindir = $(prefix)/bin
datadir = $(prefix)/share

bin_PROGRAMS = zsd zsd-transform zsd-detect zsd-analyze zsd-to-adoc

all: $(bin_PROGRAMS)

# each program is its sources in this order; a source without a suffix is a function body,
# VERSION becomes an assignment
zsd: src/zsd.preamble VERSION src/noansi.mod src/pdf-dests.mod src/zsd.main
zsd-transform: src/zsd-transform.preamble src/noansi.mod src/zsd-process-buffer src/zsd-trim-indent src/token-types.mod src/zsd-transform.main
zsd-detect: src/zsd-detect.preamble src/noansi.mod src/zsd-process-buffer src/token-types.mod src/zsd-detect.main
zsd-analyze: src/zsd-analyze.preamble src/analyze-args.mod src/analyze-options.mod src/analyze-return.mod src/zsd-analyze.main
zsd-to-adoc: src/zsd-to-adoc.preamble src/noansi.mod src/zsd-to-adoc.main

$(bin_PROGRAMS):
	@for f in $^; do \
		case $$f in \
			VERSION) echo "ZSD_VERSION=$$(cat $$f)" ;; \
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
	mkdir -p $(bindir) $(datadir)/zshelldoc $(datadir)/zsh/site-functions
	cp $(bin_PROGRAMS) $(bindir)
# zsd looks for its config, theme and styles in datadir as well
	sed "s|@datadir@|$$(cd $(datadir) && pwd)|" zsd > $(bindir)/zsd
	cp zsd.config share/zsd-theme.yml share/docinfo.html $(datadir)/zshelldoc/
	cp share/_zsd $(datadir)/zsh/site-functions/

uninstall:
	test -z "$(bindir)" || (cd "$(bindir)" && rm -f $(bin_PROGRAMS))
	rm -rf $(datadir)/zshelldoc $(datadir)/zsh/site-functions/_zsd

docker:
	docker build -t zsd .

.PHONY: all install uninstall test clean docker
# a program cut off by a failed build would count as up to date
.DELETE_ON_ERROR:
.NOEXPORT:

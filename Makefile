.POSIX:

# Install locations. Override on the command line, for example:
#   make install PREFIX="$HOME/.local"
#   make install DESTDIR="$pkgdir" PREFIX=/usr
PREFIX = /usr/local
BINDIR = $(PREFIX)/bin
MANDIR = $(PREFIX)/share/man

SHELLCHECK = shellcheck
SCRIPTS = src/snote
MANPAGE = man/snote.1
TEST_SCRIPTS = test/cli_tests test/watch_tests test/helpers/*.sh \
	test/test_cases/*.sh

all: lint test

help:
	@echo 'Targets:'
	@echo '  all         lint and test (default)'
	@echo '  install     install snote and its man page'
	@echo '  uninstall   remove snote and its man page'
	@echo '  check-deps  check for the runtime dependencies'
	@echo '  lint        run shellcheck, and mandoc on the man page if installed'
	@echo '  test        run the test suite (TAP output)'
	@echo '  watch       re-run the tests when tracked files change'
	@echo
	@echo 'Variables: PREFIX=$(PREFIX) BINDIR=$(BINDIR) MANDIR=$(MANDIR)'
	@echo '           DESTDIR=$(DESTDIR)'

install:
	mkdir -p "$(DESTDIR)$(BINDIR)" "$(DESTDIR)$(MANDIR)/man1"
	install -m 755 src/snote "$(DESTDIR)$(BINDIR)/snote"
	install -m 644 $(MANPAGE) "$(DESTDIR)$(MANDIR)/man1/snote.1"

uninstall:
	rm -f "$(DESTDIR)$(BINDIR)/snote" "$(DESTDIR)$(MANDIR)/man1/snote.1"

# Mirrors is_yq_supported in src/snote: mikefarah's yq v4 is required, and
# another program installed as `yq` (the Python jq wrapper) will not work.
check-deps:
	@command -v yq >/dev/null 2>&1 || \
		{ echo 'missing: yq v4 (https://github.com/mikefarah/yq)'; exit 1; }
	@yq --version 2>/dev/null | grep -Eq 'mikefarah/yq.* version v?4\.' || \
		{ echo "unsupported: $$(yq --version 2>&1);" \
			'need yq v4 from https://github.com/mikefarah/yq'; exit 1; }
	@echo "ok: $$(yq --version)"
	@if command -v uuidgen >/dev/null 2>&1; then \
		echo 'ok: uuidgen'; \
	else \
		echo 'optional: uuidgen not found; snote -n uses /dev/urandom'; \
	fi

lint:
	$(SHELLCHECK) $(SCRIPTS)
	$(SHELLCHECK) $(TEST_SCRIPTS)
	@if command -v mandoc >/dev/null 2>&1; then \
		echo 'mandoc -T lint -W warning $(MANPAGE)'; \
		mandoc -T lint -W warning $(MANPAGE); \
	else \
		echo 'skipped: mandoc not found; $(MANPAGE) not linted'; \
	fi

test:
	./test/cli_tests

watch:
	./test/watch_tests

.PHONY: all help install uninstall check-deps lint test watch

# clampshell build, install and shell completions.
# Override any directory on the command line, for example:
#   make install BINDIR=/usr/local/bin

PREFIX       ?= $(HOME)/.local
BINDIR       ?= $(PREFIX)/bin
BREW_PREFIX  := $(shell brew --prefix 2>/dev/null || echo /usr/local)
ZSH_COMPDIR  ?= $(BREW_PREFIX)/share/zsh/site-functions
BASH_COMPDIR ?= $(BREW_PREFIX)/etc/bash_completion.d
FISH_COMPDIR ?= $(BREW_PREFIX)/share/fish/vendor_completions.d
PWSH_COMPDIR ?= $(PREFIX)/share/clampshell
BIN          := .build/release/clampshell

.PHONY: build completions install uninstall dist clean

build:
	swift build -c release

completions: build
	mkdir -p completions
	$(BIN) --generate-completion-script zsh  > completions/_clampshell
	$(BIN) --generate-completion-script bash > completions/clampshell.bash
	$(BIN) --generate-completion-script fish > completions/clampshell.fish
	$(BIN) --experimental-dump-help | python3 scripts/gen-pwsh-completion.py > completions/clampshell.ps1

install: completions
	install -d $(BINDIR) $(ZSH_COMPDIR) $(BASH_COMPDIR) $(FISH_COMPDIR) $(PWSH_COMPDIR)
	install -m 755 $(BIN) $(BINDIR)/clampshell
	install -m 644 completions/_clampshell      $(ZSH_COMPDIR)/_clampshell
	install -m 644 completions/clampshell.bash  $(BASH_COMPDIR)/clampshell
	install -m 644 completions/clampshell.fish  $(FISH_COMPDIR)/clampshell.fish
	install -m 644 completions/clampshell.ps1   $(PWSH_COMPDIR)/clampshell.ps1
	@echo
	@echo "Installed clampshell to $(BINDIR)"
	@echo "zsh:  run 'rm -f ~/.zcompdump*; exec zsh' once to pick up completions"
	@echo "bash: add 'source $(BASH_COMPDIR)/clampshell' to ~/.bashrc"
	@echo "fish: works in new shells"
	@echo "pwsh: add '. $(PWSH_COMPDIR)/clampshell.ps1' to $$PROFILE"

uninstall:
	rm -f $(BINDIR)/clampshell $(ZSH_COMPDIR)/_clampshell $(BASH_COMPDIR)/clampshell \
	      $(FISH_COMPDIR)/clampshell.fish $(PWSH_COMPDIR)/clampshell.ps1

# Release tarball for the Homebrew formula: version-free asset name, so the
# tap's bump script can match it, plus a "sum  name" .sha256 file.
DIST_NAME := clampshell-macos-arm64
dist: completions
	rm -rf dist && mkdir -p dist/$(DIST_NAME)/completions
	cp $(BIN) LICENSE README.md dist/$(DIST_NAME)/
	cp completions/* dist/$(DIST_NAME)/completions/
	cp .build/checkouts/swift-argument-parser/LICENSE.txt dist/$(DIST_NAME)/THIRD-PARTY-LICENSE-swift-argument-parser.txt
	tar -C dist/$(DIST_NAME) -czf dist/$(DIST_NAME).tar.gz .
	cd dist && shasum -a 256 $(DIST_NAME).tar.gz > $(DIST_NAME).tar.gz.sha256
	@cat dist/$(DIST_NAME).tar.gz.sha256

clean:
	rm -rf .build dist

.DEFAULT_GOAL := help
.PHONY: help install dry-run zsh starship ssh warp git hushlogin deps update check test

PYTHON ?= python3

help:
	@printf '%s\n' \
		'make dry-run  Preview links without changing files' \
		'make install  Link all configs; refuse existing-file conflicts' \
		'make zsh      Link one component (also: starship ssh warp git hushlogin)' \
		'make deps     Install zsh and starship using your package manager' \
		'make update   Update packages using your package manager' \
		'make bootstrap  Install dependencies and link configs' \
		'make yubikey  Install macOS SSH and YubiKey tools' \
		'make backup   Copy current configuration files' \
		'make uninstall  Unlink this checkout' \
		'make doctor   Check links and tools' \
		'make lint     Run ShellCheck' \
		'make check    Run syntax checks and isolated regression tests'

install:
	bash scripts/install.sh all

dry-run:
	bash scripts/install.sh --dry-run all

zsh starship ssh warp git hushlogin:
	bash scripts/install.sh $@

deps:
	bash .zsh/package-manager.zsh install zsh starship

update:
	bash .zsh/package-manager.zsh update

check:
	@for file in scripts/install.sh .zsh/package-manager.zsh; do bash -n "$$file" || exit; done
	@for file in .zshenv .zshrc .zsh/*.zsh; do zsh -n "$$file" || exit; done
	$(MAKE) test

test:
	$(PYTHON) -m unittest discover -s tests -v

.PHONY: backup doctor uninstall lint bootstrap
backup doctor uninstall:
	@bash scripts/install.sh --$@

lint:
	shellcheck -s bash scripts/install.sh .zsh/package-manager.zsh

bootstrap:
	@bash scripts/install.sh --dry-run all
	@if [ "$$(uname -s)" = Darwin ]; then \
		command -v brew >/dev/null || { echo "Install Homebrew first"; exit 1; }; \
		brew bundle --file=Brewfile --no-upgrade && $(MAKE) ykman; \
	else $(MAKE) deps; fi
	$(MAKE) install
	$(MAKE) doctor

.PHONY: yubikey ykman
yubikey:
	brew install openssh pipx fzf
	$(MAKE) ykman
	$(MAKE) zsh

ykman:
	@PATH="$$HOME/.local/bin:$$PATH"; command -v ykman >/dev/null || pipx install yubikey-manager

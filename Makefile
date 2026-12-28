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

.PHONY: help dev setup setup-website build build-reactor site dist run check test test-editor test-bindings test-collections test-dist package-vscode docs-sync

help:
	@printf '%s\n' '  make setup-website Install the pinned website contributor Python dependency'
	@printf '%s\n' 'Contributor commands (website build runs Node verification):' '  make setup         Install the pinned local Goose toolchains' '  make build         Build native examples, server and browser Wasm' '  make build BOOTSTRAP_EXAMPLES=1  First local preview without browser receipt claims' '  make run           Run the native website/server' '  make dev           Prepare once, watch and refresh affected website pages' '  make site          Rebuild website pages' '  make dist          Build and package the native website into build/dist' '  make check         Run compiler CLI checks' '' 'Optional test tooling (Node required):' '  make test          Run the full regression suite' '  make test-editor   Check editor highlighting/formatting' '  make test-bindings Check generated browser bindings'

setup:
	bash scripts/install-toolchain.sh

# Explicit contributor dependency setup: install wheel data only, never hooks.
setup-website:
	python3 -m venv .tools/website-python
	.tools/website-python/bin/python -m pip install --only-binary=:all: --require-hashes --no-deps --no-compile -r website/requirements.txt

build:
	python3 scripts/build-reactor.py $(if $(filter 1,$(BOOTSTRAP_EXAMPLES)),--bootstrap-examples --sync-docs,)

build-reactor:
	python3 scripts/build-reactor.py $(if $(filter 1,$(BOOTSTRAP_EXAMPLES)),--bootstrap-examples --sync-docs,)

site:
	python3 scripts/build-site.py $(if $(filter 1,$(BOOTSTRAP_EXAMPLES)),--bootstrap-examples --sync-docs,)

dist: build
	python3 scripts/package-dist.py

run:
	./build/reactor $(ARGS)

check:
	python3 tests/goose_compiler.py

test:
	npm test

test-editor:
	npm test --prefix editors/vscode

test-bindings:
	npm run test:bindings

test-collections:
	npm run test:collections

test-dist:
	python3 tests/distribution.py --smoke

package-vscode:
	python3 scripts/package-vscode.py

docs-sync:
	python3 scripts/build-site.py --bootstrap-examples --sync-docs

# Website contributor watcher. Consumer applications use gandr dev.
dev:
	$(if $(wildcard .tools/website-python/bin/python),.tools/website-python/bin/python,python3) website/dev.py $(ARGS)

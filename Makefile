LUA_DIR := .lua
ACE3_SRC := tools/ace3-src
ACE3_LIBS := LibStub CallbackHandler-1.0 AceAddon-3.0 AceDB-3.0 AceEvent-3.0 AceConsole-3.0 AceGUI-3.0 AceConfig-3.0
ADDON_FILES := SupplyChain.toc embeds.xml Changelog.lua Main.lua Core Game UI Libs

.PHONY: setup test check changelog libs install package release

setup:
	curl -fsSL -o tools/hererocks.py https://raw.githubusercontent.com/luarocks/hererocks/master/hererocks.py
	python3 tools/hererocks.py $(LUA_DIR) -l5.1 -rlatest --no-readline
	$(LUA_DIR)/bin/luarocks install busted

# Ace3 into Libs/ (not committed; the packager uses the .pkgmeta externals instead).
libs:
	rm -rf $(ACE3_SRC)
	git clone --depth 1 https://github.com/WoWUIDev/Ace3.git $(ACE3_SRC)
	mkdir -p Libs
	for lib in $(ACE3_LIBS); do rm -rf Libs/$$lib && cp -R $(ACE3_SRC)/$$lib Libs/$$lib || exit 1; done

# Compile check of every addon Lua file (and the top-level tools, not tools/ace3-src).
check:
	@for f in $$(find Core Game UI -maxdepth 1 -name '*.lua' 2>/dev/null) Main.lua Changelog.lua $$(find tools -maxdepth 1 -name '*.lua'); do \
		$(LUA_DIR)/bin/luac -p $$f || exit 1; \
	done
	@echo "check: all Lua files compile"

test: check
	$(LUA_DIR)/bin/busted

changelog:
	$(LUA_DIR)/bin/lua tools/gen_changelog.lua CHANGELOG.md Changelog.lua RELEASE_NOTES.md

install:
	@test -n "$(WOW_ADDONS)" || (echo "usage: make install WOW_ADDONS=/path/to/Interface/AddOns" && exit 1)
	@test -d Libs/AceAddon-3.0 || (echo "Libs/ missing: run make libs first" && exit 1)
	rm -rf "$(WOW_ADDONS)/SupplyChain"
	mkdir -p "$(WOW_ADDONS)/SupplyChain"
	cp -R $(ADDON_FILES) "$(WOW_ADDONS)/SupplyChain/"

# Local builds of the addon exactly as a release ships it, kept side by side in .release/:
#   test build:     make package           -> .release/<version>/  (from HEAD, for in-game testing)
#   release mirror: make release TAG=v...  -> .release/<tag>/      (from the tag pushed to GitHub)
# Each holds SupplyChain/ (drop-in folder for Interface/AddOns/) and SupplyChain-<version>.zip.
# A folder that exists is never overwritten: each test build needs a new version (bump the
# TOC's ## Version and add its CHANGELOG entry). HEAD builds need a clean tree, so every
# build matches a commit. git archive keeps the same files as the packager (.gitattributes
# export-ignore matches .pkgmeta's ignore list); Libs/ comes from `make libs` in place of
# the .pkgmeta externals.
REF ?= HEAD
NAME ?=
package:
	@test -d Libs/AceAddon-3.0 || (echo "Libs/ missing: run make libs first" && exit 1)
	@git rev-parse --verify --quiet "$(REF)^{commit}" >/dev/null || (echo "unknown ref: $(REF)" && exit 1)
	@test "$(REF)" != HEAD || test -z "$$(git status --porcelain)" || (echo "working tree not clean: commit first, so the build matches a commit" && exit 1)
	@version=$$(git show "$(REF):SupplyChain.toc" | sed -n 's/^## Version: *//p' | tr -d '\r'); \
	test -n "$$version" || { echo "no ## Version in $(REF)'s TOC"; exit 1; }; \
	name="$(NAME)"; out=".release/$${name:-$$version}"; \
	test ! -e "$$out" || { echo "$$out already exists: bump the version for a new test build"; exit 1; }; \
	mkdir -p "$$out/SupplyChain/Libs" && \
	git archive "$(REF)" | tar -x -C "$$out/SupplyChain" && \
	for lib in $(ACE3_LIBS); do cp -R Libs/$$lib "$$out/SupplyChain/Libs/$$lib" || exit 1; done && \
	(cd "$$out" && python3 -m zipfile -c "SupplyChain-$$version.zip" SupplyChain) && \
	echo "package: $(REF) -> $$out/SupplyChain/ and $$out/SupplyChain-$$version.zip"

# Release: tag the current commit, push the tag (GitHub Actions and CurseForge build the
# release from it), then mirror it locally in .release/<tag>/.
# usage: make release TAG=v1.2.3 (or v1.2.3-beta1, v1.2.3-alpha1)
release:
	@test -n "$(TAG)" || (echo "usage: make release TAG=v1.2.3[-beta1|-alpha1]" && exit 1)
	@test -z "$$(git status --porcelain)" || (echo "working tree not clean: commit first" && exit 1)
	@test ! -e ".release/$(TAG)" || (echo ".release/$(TAG) already exists" && exit 1)
	@version=$$(sed -n 's/^## Version: *//p' SupplyChain.toc | tr -d '\r'); \
	case "$(TAG)" in v$$version|v$$version-*) ;; *) echo "TAG $(TAG) does not match TOC version $$version" && exit 1;; esac
	git tag "$(TAG)"
	git push origin "$(TAG)"
	$(MAKE) package REF="$(TAG)" NAME="$(TAG)"

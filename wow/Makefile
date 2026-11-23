# Honeycomb for World of Warcraft (Forever + Retail). Needs LuaJIT: brew install luajit
WOW ?= /Applications/World of Warcraft
FLAVORS ?= _forever_ _retail_

.PHONY: test bench install cards textures banners

# Shared capture + AI vectors (Mac is the source of truth), then the whole addon in a
# fake WoW, playing matches through its own click and drag handlers.
test:
	luajit tests/run_vectors.lua
	luajit tests/smoke_game.lua
	luajit tests/smoke_rules.lua
	luajit tests/smoke_decks.lua
	luajit tests/smoke_helpers.lua

# Rough offline AI timings (WoW's own Lua is about 3x slower than this).
bench:
	luajit -joff tests/bench.lua 6

# Regenerate the fixed card pool from the app's generator (needs Xcode's swiftc).
cards:
	sh tools/export_cards.sh

# Re-export the app's banner catalog.
banners:
	python3 tools/export_banners.py

# Redraw the card pictures (needs Pillow).
textures:
	python3 tools/make_textures.py

# Copies the addon into each game flavor's AddOns folder (replacing our own old copy).
install:
	@for flavor in $(FLAVORS); do \
		dest="$(WOW)/$$flavor/Interface/AddOns"; \
		if [ -d "$$dest" ]; then rm -rf "$$dest/Honeycomb" && cp -R Honeycomb "$$dest/" && echo "Installed to $$dest/Honeycomb"; \
		else echo "Skipped $$flavor (no $$dest)"; fi; \
	done

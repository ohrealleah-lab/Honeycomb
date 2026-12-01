# Honeycomb for World of Warcraft (Forever + Retail). Needs LuaJIT: brew install luajit
WOW ?= /Applications/World of Warcraft
FLAVORS ?= _forever_ _retail_

.PHONY: test bench install cards textures banners spanish package

# Shared capture + AI vectors (Mac is the source of truth), then the whole addon in a
# fake WoW, playing matches through its own click and drag handlers.
test:
	luajit tests/run_vectors.lua
	luajit tests/smoke_game.lua
	luajit tests/smoke_rules.lua
	luajit tests/smoke_decks.lua
	luajit tests/smoke_helpers.lua
	luajit tests/smoke_wowlife.lua
	luajit tests/smoke_spanish.lua
	luajit tests/smoke_review.lua
	luajit tests/smoke_solitaire.lua
	luajit tests/smoke_beecell.lua
	luajit tests/smoke_videopoker.lua
	luajit tests/smoke_blackjack.lua
	luajit tests/smoke_zoom.lua
	luajit tests/smoke_leftovers.lua
	luajit tests/smoke_options.lua
	luajit tests/smoke_cardcolors.lua
	luajit tests/smoke_banners.lua
	luajit tests/smoke_monkey.lua
	luajit tests/smoke_saves.lua

# A zip ready to upload to CurseForge/WowUp by hand: dist/Honeycomb-<version>.zip
# holding the Honeycomb folder (-FS keeps an existing zip in sync). Nothing is uploaded.
package: test
	@cp ../LICENSE Honeycomb/LICENSE.txt   # the repo's licence ships in the zip (Leah, 2026-11-27)
	@version=$$(sed -n 's/^## Version: //p' Honeycomb/Honeycomb_Mainline.toc); \
	mkdir -p dist; \
	zip -qrFS "dist/Honeycomb-$$version.zip" Honeycomb -x '*.DS_Store'; \
	echo "Packaged dist/Honeycomb-$$version.zip"

# Rough offline AI timings (WoW's own Lua is about 3x slower than this).
bench:
	luajit -joff tests/bench.lua 6

# Regenerate the fixed card pool from the app's generator (needs Xcode's swiftc).
cards:
	sh tools/export_cards.sh

# Re-export the app's banner catalog.
banners:
	python3 tools/export_banners.py

# Re-export the app's Spanish strings (WoW-only lines are in Locale/esES_wow.lua).
spanish:
	python3 tools/export_spanish.py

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

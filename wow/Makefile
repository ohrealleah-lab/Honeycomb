# Honeycomb for World of Warcraft (Forever + Retail). Needs LuaJIT: brew install luajit
WOW ?= /Applications/World of Warcraft
FLAVORS ?= _forever_ _retail_

.PHONY: test bench install

# Shared capture + AI vectors (Mac is the source of truth), then the fake-WoW smoke test.
test:
	luajit tests/run_vectors.lua
	luajit -joff tests/smoke_spike.lua > /dev/null && echo "Smoke test passed"

# Rough offline AI timings (WoW's own Lua is slower; real numbers come from /hc aitest).
bench:
	luajit -joff tests/bench.lua 6

# Copies the addon into each game flavor's AddOns folder (replacing our own old copy).
install:
	@for flavor in $(FLAVORS); do \
		dest="$(WOW)/$$flavor/Interface/AddOns"; \
		if [ -d "$$dest" ]; then rm -rf "$$dest/Honeycomb" && cp -R Honeycomb "$$dest/" && echo "Installed to $$dest/Honeycomb"; \
		else echo "Skipped $$flavor (no $$dest)"; fi; \
	done

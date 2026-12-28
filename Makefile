BUILD_DIR ?= build

all: build

build:
	cmake -S . -B $(BUILD_DIR) -DCMAKE_BUILD_TYPE=Release
	cmake --build $(BUILD_DIR) -j$$(nproc)

test: build
	@test -x $(BUILD_DIR)/nt-seamless-ui
	@echo "[PASS] nt-seamless-ui built cleanly"

clean:
	rm -rf $(BUILD_DIR)

.PHONY: all build test clean

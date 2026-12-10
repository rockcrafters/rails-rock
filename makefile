.SUFFIXES:

.DEFAULT_GOAL := help

.PHONY: help
help:  ## Show this help
	@awk 'BEGIN {FS = ":.*?## "} /^##@/ {printf "\n\033[1m%s\033[0m\n", substr($$0, 5)} /^[a-zA-Z_.\/-]+:.*?## / {printf "  \033[36m%-14s\033[0m %s\n", $$1, $$2}' $(MAKEFILE_LIST)

VERSION ?= 3.3-26.04

# macos reports arm64, linux reports aarch64
UNAME_M := $(shell uname -m)
ifeq ($(UNAME_M),x86_64)
  NATIVE_ARCH := amd64
else ifneq ($(filter $(UNAME_M),aarch64 arm64),)
  NATIVE_ARCH := arm64
else
  $(error unsupported host arch: $(UNAME_M))
endif

SPREAD_FILTER ?= craft-adhoc:ubuntu-26.04-$(NATIVE_ARCH)

RAILS_ROCK := rails/$(VERSION)/rails_$(VERSION)_$(NATIVE_ARCH).rock
BUILD_ROCK := rails-build/$(VERSION)/rails-build_$(VERSION)_$(NATIVE_ARCH).rock

RAILS_SRCS := $(shell find rails/$(VERSION) -type f -not -name '*.rock')
BUILD_SRCS := $(shell find rails-build/$(VERSION) -type f -not -name '*.rock')

##@ build

.PHONY: build
build: $(RAILS_ROCK) $(BUILD_ROCK)  ## Pack both rocks for the native arch (narrow via VERSION=..)

# rockcraft is linux-only. a mac can still `make test` against prebuilt rocks.
$(RAILS_ROCK): $(RAILS_SRCS) makefile
	@[ "$$(uname -s)" = Linux ] || { \
		echo "packing needs linux: rockcraft is linux-only" >&2 ; exit 1 ; }
	cd rails/$(VERSION) && rockcraft pack

$(BUILD_ROCK): $(BUILD_SRCS) makefile
	@[ "$$(uname -s)" = Linux ] || { \
		echo "packing needs linux: rockcraft is linux-only" >&2 ; exit 1 ; }
	cd rails-build/$(VERSION) && rockcraft pack

.PHONY: clean
clean:  ## Remove the packed rocks
	rm -f rails/*/*.rock rails-build/*/*.rock

##@ test

.PHONY: test
test: $(RAILS_ROCK) $(BUILD_ROCK)  ## Run the spread tests (narrow via SPREAD_FILTER=..)
	spread $(SPREAD_FILTER)

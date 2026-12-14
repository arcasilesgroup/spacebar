# A small Makefile, enough of the language to colour.
.PHONY: all build test clean

APP     := Spacebar
BUILD   := .build/release
SOURCES := $(wildcard Sources/**/*.swift)

all: build test

build: $(SOURCES)
	@echo "Building $(APP)"
	swift build -c release

test:
	swift test --parallel

clean:
	@rm -rf .build
	@echo "cleaned"

print-%:
	@echo '$($*)'

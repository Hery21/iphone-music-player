# Runs the core's tests on Linux. The core is plain Foundation code, so GNUstep can run it.
# GNUstep has no ARC here: the core sticks to functions returning autoreleased objects,
# which work with and without it.
# Uses Theos's clang if THEOS is set, so that no second clang is needed.
CLANG   := $(if $(THEOS),$(THEOS)/toolchain/linux/iphone/bin/clang,clang)
SOURCES := $(wildcard *.m ../Sources/Core/*.m)
HEADERS := $(wildcard *.h ../Sources/Core/*.h)
FLAGS   := -target x86_64-unknown-linux-gnu -fobjc-runtime=gcc \
           $(filter-out -MMD -MP,$(shell gnustep-config --objc-flags)) \
           -isystem $(shell gcc -print-file-name=include) \
           -I.. -I../../Sources/Core -Wall -Wextra -Werror -Wno-unused-parameter

.PHONY: test
test: build/tests
	$<

# gcc links, because Theos's clang would pick up Apple's linker.
build/tests: $(SOURCES) $(HEADERS) Makefile
	@rm -rf build && mkdir build
	cd build && $(CLANG) $(FLAGS) -c $(addprefix ../,$(SOURCES))
	gcc build/*.o $(shell gnustep-config --base-libs) -o $@

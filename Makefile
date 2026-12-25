TARGET := iphone:clang:12.4:12.0
ARCHS := arm64
PACKAGE_FORMAT := ipa
FINALPACKAGE := 1

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = Deck
Deck_FILES = $(wildcard Sources/Core/*.m Sources/App/*.m)
Deck_FRAMEWORKS = AVFoundation CFNetwork CoreGraphics CoreMedia MediaPlayer MediaToolbox QuartzCore UIKit
# As in OldTube: Theos's clang and the SDK's modules do not go together.
Deck_USE_MODULES = 0
Deck_CFLAGS = -fobjc-arc -ISources/Core -Wall -Wextra -Werror -Wno-unused-parameter

include $(THEOS_MAKE_PATH)/application.mk

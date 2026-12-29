TARGET := iphone:clang:16.5:15.0
ARCHS = arm64
THEOS_PACKAGE_SCHEME = rootless
FINALPACKAGE = 1
include $(THEOS)/makefiles/common.mk
KDV := $(shell sed -n 's/^Version: //p' control)

# The app itself. It ends up inside the app bundle; release.sh can also put a newer one in the home folder.
LIBRARY_NAME = Deck
Deck_FILES = $(wildcard src/*.m)
Deck_FRAMEWORKS = UIKit Foundation CoreGraphics QuartzCore WebKit PhotosUI UniformTypeIdentifiers UserNotifications JavaScriptCore
Deck_CFLAGS = -fobjc-arc -Wall -Wno-unused-function -DKD_VERSION='"$(KDV)"'
Deck_INSTALL_PATH = /Applications/ClaudeDeck.app
include $(THEOS_MAKE_PATH)/library.mk

# What iOS starts: picks the newest Deck.dylib and runs it.
APPLICATION_NAME = ClaudeDeck
ClaudeDeck_FILES = launcher/main.m
ClaudeDeck_FRAMEWORKS = Foundation UIKit
ClaudeDeck_CFLAGS = -fobjc-arc -Wall -DKD_VERSION='"$(KDV)"'
ClaudeDeck_CODESIGN_FLAGS = -Sentitlements.plist
include $(THEOS_MAKE_PATH)/application.mk

# Tells release.sh whether an update still fits the installed launcher.
after-stage::
	$(ECHO_NOTHING)sh ./base.sh > "$(THEOS_STAGING_DIR)/Applications/ClaudeDeck.app/base"$(ECHO_END)

TARGET := iphone:clang:10.3:9.0
ARCHS = armv7
INSTALL_TARGET_PROCESSES = Podfin
PACKAGE_FORMAT = ipa

include $(THEOS)/makefiles/common.mk

APPLICATION_NAME = Podfin

Podfin_FILES = $(wildcard Sources/*.m)
Podfin_FRAMEWORKS = UIKit Foundation AVFoundation MediaPlayer CoreMedia Security QuartzCore CoreGraphics
Podfin_LIBRARIES = gcc_s.1
Podfin_CFLAGS = -fobjc-arc -Wall -Werror -Wunguarded-availability
Podfin_CODESIGN_FLAGS = -Sentitlements.plist

include $(THEOS_MAKE_PATH)/application.mk

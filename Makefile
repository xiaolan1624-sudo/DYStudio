THEOS_PACKAGE_SCHEME = rootless
TARGET := iphone:clang:latest:14.0
ARCHS := arm64

include $(THEOS)/makefiles/common.mk

DYS_VERSION := 2.0.0
TWEAK_NAME := DYStudio

DYStudio_FILES := $(shell find src -name "*.m" ! -name "DYSLogger.m")
DYStudio_CFLAGS := -fobjc-arc -Isrc \
    -DDYS_VERSION=\"$(DYS_VERSION)\" \
    -Wno-deprecated-declarations \
    -Wno-error=misleading-indentation \
    -Wno-error=arc-retain-cycles \
    -Wno-error=unused-variable \
    -Wno-error=unused-function \
    -Wno-error=logical-op-parentheses \
    -Wno-error=incomplete-implementation \
    -Wno-error=arc-performSelector-leaks
DYStudio_FRAMEWORKS := UIKit Foundation CoreGraphics QuartzCore CoreText AVFoundation Photos ImageIO UniformTypeIdentifiers
DYStudio_LDFLAGS += -Wl,-install_name,@executable_path/Frameworks/DYStudio.dylib

include $(THEOS_MAKE_PATH)/tweak.mk

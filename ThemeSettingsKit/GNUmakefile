include $(GNUSTEP_MAKEFILES)/common.make
include ../gts-config.make

LIBRARY_NAME = libThemeSettingsKit
VERSION = 0.1.2
libThemeSettingsKit_OBJC_FILES = $(wildcard GTS*.m)
# Test hooks (*+Testing.h) and the internal GTSLocalization.h are not installed.
libThemeSettingsKit_HEADER_FILES = ThemeSettingsKit.h $(filter-out %+Testing.h GTSLocalization.h,$(wildcard GTS*.h))
# The editor's own strings (GTSLocalized), installed as the library's
# resource bundle: Libraries/ThemeSettingsKit/Versions/0/Resources.
libThemeSettingsKit_HAS_RESOURCE_BUNDLE = yes
libThemeSettingsKit_LANGUAGES = English
libThemeSettingsKit_LOCALIZED_RESOURCE_FILES = ThemeSettings.strings
libThemeSettingsKit_HEADER_FILES_INSTALL_DIR = ThemeSettingsKit
# Explicit dependencies: Foundation, runtime, GnuTLS (SHA-256; see gts-config.make).
libThemeSettingsKit_LIBRARIES_DEPEND_UPON += $(GTS_EXTRA_LIBS) $(FND_LIBS) $(OBJC_LIBS) $(SYSTEM_LIBS)
ADDITIONAL_OBJCFLAGS += -Wall -Wno-import -Wno-unknown-pragmas

include $(GNUSTEP_MAKEFILES)/library.make

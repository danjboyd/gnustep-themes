/* GTSLocalization.h - the editor's own display text. NOT installed and not
   interface (docs/api-stability.md): both libraries and the apps use it,
   hosts don't.

   GTSLocalized(@"English text") looks the text up in the "ThemeSettings"
   strings table, with the English text as the key (as theme .strings files
   already do), so a missing translation shows English and tests can keep
   comparing English. Where it looks, first hit wins:
   1. the libThemeSettingsKit resource bundle
      (GNUSTEP_LIBRARY/Libraries/ThemeSettingsKit/Versions/0/Resources);
   2. the main bundle (the standalone app and DemoNotes compile the sources
      in and carry the table themselves).
   Use whole-sentence format strings, so translators can reorder:
   [NSString stringWithFormat: GTSLocalized(@"Settings for: %@"), name]. */
#import <Foundation/Foundation.h>

NSString *GTSLocalized(NSString *english);

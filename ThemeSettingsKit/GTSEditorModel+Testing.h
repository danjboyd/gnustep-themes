/* GTSEditorModel+Testing.h - test hooks for GTSEditorModel. NOT installed (the GNUmakefile filters
   out *+Testing.h), not interface, and may change at any time
   (docs/api-stability.md). The library's own sources and the unit tests
   import it. */
#import "GTSEditorModel.h"
@class GTSGnomeSettings;

@interface GTSEditorModel (Testing)
/* Replaces the GNOME settings source (e.g. a GTSFixedGnomeSettings). */
- (void) setGnomeSettings: (GTSGnomeSettings*)gnome;
@end

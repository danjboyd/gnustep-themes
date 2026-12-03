/* GTSGnomeSettings+Testing.h - test hooks for GTSGnomeSettings. NOT installed (the GNUmakefile filters
   out *+Testing.h), not interface, and may change at any time
   (docs/api-stability.md). The library's own sources and the unit tests
   import it. */
#import "GTSGnomeSettings.h"

/* Fixed values instead of gsettings. */
@interface GTSFixedGnomeSettings : GTSGnomeSettings
{
  NSDictionary *_values;
}
- (id) initWithValues: (NSDictionary*)values;
@end

/* GTSDefaultsDomainStore+Testing.h - test hooks for GTSDefaultsDomainStore. NOT installed (the GNUmakefile filters
   out *+Testing.h), not interface, and may change at any time
   (docs/api-stability.md). The library's own sources and the unit tests
   import it. */
#import "GTSDefaultsDomainStore.h"

@interface GTSDefaultsDomainStore (Testing)
/* -1 restores the platform answer; 0 or 1 forces writability. */
+ (void) setBackendWritableOverrideForTesting: (int)value;
/* Override point: returns a new, retained NSUserDefaults. */
- (NSUserDefaults*) newDefaultsInstance;
/* Called with the domain name after the conflict check passed and before
   the write, to reproduce interleaving writers. */
- (void) setPreWriteHookTarget: (id)target selector: (SEL)selector;
@end

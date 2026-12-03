/* GTSSHA256+Testing.h - test hooks for the GTSSHA256 functions. NOT installed (the GNUmakefile filters
   out *+Testing.h), not interface, and may change at any time
   (docs/api-stability.md). The library's own sources and the unit tests
   import it. */
#import "GTSSHA256.h"

/* Behave as if no backend were built in. */
void GTSSHA256SetDisabledForTesting(BOOL disabled);

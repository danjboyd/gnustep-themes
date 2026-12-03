/* GTSLocalization+Testing.h - test hooks for GTSLocalized(). NOT installed
   (the GNUmakefile filters out *+Testing.h), not interface. */
#import "GTSLocalization.h"

/* Replaces the bundles searched (nil: back to the library and main
   bundles). */
void GTSLocalizationSetBundlesForTesting(NSArray *list);

#import "GTSLocalization.h"
#import "GTSLocalization+Testing.h"

static NSString *const kTable = @"ThemeSettings";
static NSArray *bundles = nil;      /* searched in order; set once */

static NSArray *
searchBundles(void)
{
  if (bundles == nil)
    {
      NSMutableArray *a = [NSMutableArray array];
      NSBundle *lib = [NSBundle bundleForLibrary: @"ThemeSettingsKit" version: @"0"];
      if (lib != nil) [a addObject: lib];
      if ([NSBundle mainBundle] != nil && [NSBundle mainBundle] != lib)
        [a addObject: [NSBundle mainBundle]];
      bundles = [a copy];
    }
  return bundles;
}

NSString *
GTSLocalized(NSString *english)
{
  NSEnumerator *e;
  NSBundle *b;
  /* A key no table has comes back unchanged; anything else is a
     translation. A sentinel default tells the two apart even when a
     translation happens to equal the English text. */
  static NSString *const missing = @"\x01gts-missing\x01";
  if (english == nil) return nil;
  e = [searchBundles() objectEnumerator];
  while ((b = [e nextObject]) != nil)
    {
      NSString *s = [b localizedStringForKey: english value: missing table: kTable];
      if (s != nil && ![s isEqual: missing]) return s;
    }
  return english;
}

void
GTSLocalizationSetBundlesForTesting(NSArray *list)
{
  [bundles release];
  bundles = [list copy];
}

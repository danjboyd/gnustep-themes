/* GTSLocalized(): English text as the key, translations from a
   "ThemeSettings" table, English when nothing translates it. */
#import "GTSTestSupport.h"
#import "GTSLocalization+Testing.h"

@interface GTSLocalizationTests : XCTestCase
@end

@implementation GTSLocalizationTests

- (void) tearDown
{
  GTSLocalizationSetBundlesForTesting(nil);
  [super tearDown];
}

/* A bundle directory holding English.lproj/ThemeSettings.strings. */
- (NSBundle*) bundleWithStrings: (NSString*)strings name: (NSString*)name
{
  NSString *dir = [GTSTestRoot() stringByAppendingPathComponent: name];
  NSString *lproj = [dir stringByAppendingPathComponent: @"Resources/English.lproj"];
  [[NSFileManager defaultManager] createDirectoryAtPath: lproj
                            withIntermediateDirectories: YES attributes: nil error: NULL];
  [strings writeToFile: [lproj stringByAppendingPathComponent: @"ThemeSettings.strings"]
            atomically: YES encoding: NSUTF8StringEncoding error: NULL];
  return [NSBundle bundleWithPath: dir];
}

- (void) testNoTableGivesEnglish
{
  GTSLocalizationSetBundlesForTesting([NSArray array]);
  XCTAssertEqualObjects(GTSLocalized(@"Apply"), @"Apply");
  XCTAssertNil(GTSLocalized(nil));
}

- (void) testTranslationAndFallback
{
  NSBundle *b = [self bundleWithStrings: @"\"Apply\" = \"Anwenden\";\n\"Settings for: %@\" = \"Einstellungen f\\U00fcr %@\";\n"
                                   name: @"l10n-one"];
  XCTAssertNotNil(b);
  GTSLocalizationSetBundlesForTesting([NSArray arrayWithObject: b]);
  XCTAssertEqualObjects(GTSLocalized(@"Apply"), @"Anwenden");
  XCTAssertEqualObjects(GTSLocalized(@"Cancel"), @"Cancel", @"missing key shows the English text");
  XCTAssertEqualObjects(([NSString stringWithFormat: GTSLocalized(@"Settings for: %@"), @"Writer"]),
                        @"Einstellungen für Writer");
}

- (void) testFirstBundleWinsAndLaterOnesFillGaps
{
  NSBundle *lib = [self bundleWithStrings: @"\"Apply\" = \"Anwenden\";\n" name: @"l10n-lib"];
  NSBundle *app = [self bundleWithStrings: @"\"Apply\" = \"Uebernehmen\";\n\"Reload\" = \"Neu laden\";\n" name: @"l10n-app"];
  GTSLocalizationSetBundlesForTesting([NSArray arrayWithObjects: lib, app, nil]);
  XCTAssertEqualObjects(GTSLocalized(@"Apply"), @"Anwenden");
  XCTAssertEqualObjects(GTSLocalized(@"Reload"), @"Neu laden");
}

- (void) testShippedEnglishTableIsValidAndEmpty
{
  NSString *path = [[[GTSExamplesDir() stringByDeletingLastPathComponent]
                      stringByAppendingPathComponent: @"ThemeSettingsKit/English.lproj/ThemeSettings.strings"]
                      stringByStandardizingPath];
  NSDictionary *d = [[NSString stringWithContentsOfFile: path] propertyListFromStringsFileFormat];
  XCTAssertNotNil(d, @"%@ parses as a strings file", path);
  XCTAssertEqual([d count], (NSUInteger)0, @"the English keys are the text itself");
}
@end

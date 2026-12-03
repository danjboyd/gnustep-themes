/* GTSGnomeSettings.h - read GNOME's desktop interface settings
   (org.gnome.desktop.interface) for the editor's "Follow GNOME" switch.
   Read only: never writes GNOME settings. */
#import <Foundation/Foundation.h>

/* PROVISIONAL: installed and usable, but not part of the 1.0 candidate
   interface; it may change in a minor release (docs/api-stability.md). */

@interface GTSGnomeSettings : NSObject
/* Reads with the `gsettings` tool found on PATH. Each call runs it afresh,
   so the answer is GNOME's current value. */
+ (GTSGnomeSettings*) systemSettings;
/* The value of `key` in org.gnome.desktop.interface, without GVariant
   quotes, or nil if it cannot be read (no gsettings, no such key). */
- (NSString*) interfaceStringForKey: (NSString*)key;
@end


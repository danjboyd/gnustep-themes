/* GTSThemeSettingsEditor.m */
#import "GTSThemeSettingsEditor.h"
#import "GTSEditorModel.h"
#import "GTSThemeCatalog.h"
#import "GTSThemeSettingsSchema.h"
#import "GTSLocalization.h"

/* Plain flipped container so rows lay out top-down. */
@interface GTSFlippedView : NSView
@end
@implementation GTSFlippedView
- (BOOL) isFlipped { return YES; }
@end

/* Control tags: the theme popup has its own tag; row i's controls carry
   kRowTagBase + i, so no row control can be mistaken for the theme popup
   (both used to be 0). */
enum { kThemePopupTag = 1, kFollowSwitchTag = 2, kRowTagBase = 1000 };

/* kScrollerW: room for the vertical scroller, so the content view (and the
   Reset column) is laid out inside the visible width, not under it. */
static const float kScrollerW = 20;
static const float kMargin = 16, kLabelW = 170, kControlW = 330, kResetW = 70, kGap = 8;

static NSTextField *
label(NSString *text, float size, BOOL bold, NSColor *color)
{
  NSTextField *t = [[[NSTextField alloc] initWithFrame: NSMakeRect(0, 0, 100, 20)] autorelease];
  [t setStringValue: text ? text : @""];
  [t setEditable: NO];
  [t setSelectable: NO];
  [t setBezeled: NO];
  [t setDrawsBackground: NO];
  [t setFont: bold ? [NSFont boldSystemFontOfSize: size] : [NSFont systemFontOfSize: size]];
  if (color) [t setTextColor: color];
  return t;
}

/* Text sizes follow the user's system font sizes (NSFontSize and
   NSSmallFontSize, or the theme's), not fixed points. With GNUstep's
   defaults (12 and 10) they are the sizes the editor always used. */
static float textSize(void) { return [NSFont systemFontSize]; }
static float smallSize(void) { return [NSFont smallSystemFontSize]; }
static float headingSize(void) { return textSize() + 1; }
static float messageSize(void) { return smallSize() + 1; }
/* Height of a one-line label at size, never less than the old fixed height. */
static float lineHeight(float size, float minimum)
{
  float h = size + 6;
  return h > minimum ? h : minimum;
}
/* Secondary text (state lines, notes, the message) uses the theme's colour
   for dimmed text, so it stays readable in a dark host theme. In the plain
   GNUstep look it is the dark grey used before. */
static NSColor *secondaryColor(void) { return [NSColor disabledControlTextColor]; }

/* Height a wrapping label needs at a given width. Simulates greedy word
   wrapping with the label's font, so that a long unbroken word (a path)
   that wraps mid-word still gets its lines, at any font size. */
static float
wrappedHeight(NSString *text, float width, float size)
{
  NSFont *f = [NSFont systemFontOfSize: size];
  /* The cell wraps a little before its full width (insets, padding), and
     a line that only just fits is better counted twice than clipped. */
  float room = (width - 12) * 0.95, space = [f widthOfString: @" "];
  float lineH = [f defaultLineHeightForFont];
  NSEnumerator *e = [[text componentsSeparatedByString: @"\n"] objectEnumerator];
  NSString *para;
  int lines = 0;
  if (lineH < size + 5) lineH = size + 5;
  while ((para = [e nextObject]) != nil)   /* each paragraph wraps on its own */
    {
      NSEnumerator *we = [[para componentsSeparatedByString: @" "] objectEnumerator];
      NSString *word;
      float x = 0;
      lines++;
      while ((word = [we nextObject]) != nil)
        {
          float w = [f widthOfString: word];
          if (x > 0 && x + space + w > room) { lines++; x = 0; }
          else if (x > 0) x += space;
          while (w > room) { lines++; w -= room; }   /* broken mid-word */
          x += w;
        }
    }
  return lines * lineH + 2;
}

@interface GTSThemeSettingsEditor (Private)
- (void) refreshButtons;
- (NSArray*) editableFields;
- (GTSSettingRow*) rowForControl: (id)control;
- (NSArray*) pendingTexts;
@end

@implementation GTSThemeSettingsEditor

- (id) initWithModel: (GTSEditorModel*)model
{
  NSRect frame = NSMakeRect(0, 0, kMargin * 2 + kLabelW + kControlW + kResetW + kGap * 2 + kScrollerW, 460);
  /* The editor only renders a GTSEditorModel. This class reference is also
     what records libThemeSettingsKit as a NEEDED dependency of the shared
     UI library (message sends alone would let --as-needed drop it). */
  if (![model isKindOfClass: [GTSEditorModel class]])
    {
      [self release];
      [NSException raise: NSInvalidArgumentException
                  format: @"GTSThemeSettingsEditor needs a GTSEditorModel"];
    }
  if ((self = [super init]) == nil) return nil;
  _model = [model retain];

  _view = [[NSView alloc] initWithFrame: frame];
  [_view setAutoresizingMask: NSViewWidthSizable | NSViewHeightSizable];

  _scroll = [[NSScrollView alloc] initWithFrame: NSMakeRect(0, 64, frame.size.width, frame.size.height - 64)];
  [_scroll setHasVerticalScroller: YES];
  [_scroll setBorderType: NSNoBorder];
  [_scroll setAutoresizingMask: NSViewWidthSizable | NSViewHeightSizable];
  _content = [[GTSFlippedView alloc] initWithFrame: NSMakeRect(0, 0, frame.size.width - kScrollerW, 400)];
  [_scroll setDocumentView: _content];
  [_view addSubview: _scroll];

  _message = [label(@"", messageSize(), NO, secondaryColor()) retain];
  [[_message cell] setWraps: YES];
  [_message setFrame: NSMakeRect(kMargin, 4, frame.size.width - 300, 56)];
  [_message setAutoresizingMask: NSViewWidthSizable | NSViewMaxYMargin];
  [_view addSubview: _message];

  _reload = [[NSButton alloc] initWithFrame: NSMakeRect(frame.size.width - 270, 12, 80, 26)];
  [_reload setTitle: GTSLocalized(@"Reload")];
  [_reload setTarget: self];
  [_reload setAction: @selector(reload:)];
  [_reload setAutoresizingMask: NSViewMinXMargin | NSViewMaxYMargin];
  [_view addSubview: _reload];

  _cancel = [[NSButton alloc] initWithFrame: NSMakeRect(frame.size.width - 182, 12, 80, 26)];
  [_cancel setTitle: GTSLocalized(@"Cancel")];
  [_cancel setTarget: self];
  [_cancel setAction: @selector(cancel:)];
  [_cancel setAutoresizingMask: NSViewMinXMargin | NSViewMaxYMargin];
  [_view addSubview: _cancel];

  _apply = [[NSButton alloc] initWithFrame: NSMakeRect(frame.size.width - 94, 12, 80, 26)];
  [_apply setTitle: GTSLocalized(@"Apply")];
  [_apply setTarget: self];
  [_apply setAction: @selector(apply:)];
  [_apply setKeyEquivalent: @"\r"];
  [_apply setAutoresizingMask: NSViewMinXMargin | NSViewMaxYMargin];
  [_view addSubview: _apply];

  [self reloadFromModel];
  return self;
}

- (void) dealloc
{
  [_model release]; [_view release]; [_content release]; [_scroll release];
  [_message release]; [_apply release]; [_cancel release]; [_reload release];
  [_rows release];
  [super dealloc];
}

- (GTSEditorModel*) model { return _model; }
- (NSView*) view { return _view; }
- (void) setDelegate: (id)delegate { _delegate = delegate; }

/* Escape as Cancel's key equivalent. NSApplication offers every key-down to
   the key window's key equivalents before the first responder sees it, so
   this works while a field is being edited too. Off by default: an
   embedded pane must not take Escape from its host's own panel. The key
   equivalent itself is the state, so no instance variable is added. */
- (void) setCancelsOnEscape: (BOOL)flag
{
  [_cancel setKeyEquivalent: flag ? @"\e" : @""];
  [_cancel setKeyEquivalentModifierMask: 0];
}
- (BOOL) cancelsOnEscape { return [[_cancel keyEquivalent] isEqual: @"\e"]; }

/* The editor's control that has keyboard focus, or nil if focus is
   elsewhere (a host's control, or nothing). A field being edited is
   represented by its field editor, whose delegate is the field. */
- (NSView*) focusedControl
{
  id r = [[_view window] firstResponder];
  if ([r isKindOfClass: [NSText class]] && [[r delegate] isKindOfClass: [NSView class]])
    r = [r delegate];
  if (![r isKindOfClass: [NSView class]] || ![r isDescendantOf: _view]) return nil;
  return r;
}

/* End an edit in one of this editor's fields, never one in the host's. */
- (void) endOwnEditing
{
  if ([[[_view window] firstResponder] isKindOfClass: [NSText class]] && [self focusedControl] != nil)
    [[_view window] makeFirstResponder: nil];
}

/* A stable name for one of the editor's controls: "theme", "follow",
   "apply", "cancel", "reload", a setting identifier for its row's control,
   or "reset:<identifier>". Used to keep focus across a rebuild, and by the
   "focus" test hook. */
- (NSString*) nameForControl: (NSView*)v
{
  NSInteger tag, i;
  if (v == _apply) return @"apply";
  if (v == _cancel) return @"cancel";
  if (v == _reload) return @"reload";
  if (![v isKindOfClass: [NSControl class]]) return nil;
  tag = [(NSControl*)v tag];
  if (tag == kThemePopupTag) return @"theme";
  if (tag == kFollowSwitchTag) return @"follow";
  i = tag - kRowTagBase;
  if (tag >= kRowTagBase && i < (NSInteger)[_rows count])
    {
      NSString *ident = [[[_rows objectAtIndex: i] setting] identifier];
      if ([v isKindOfClass: [NSButton class]] && ![v isKindOfClass: [NSPopUpButton class]])
        return [@"reset:" stringByAppendingString: ident];
      return ident;
    }
  return nil;
}

- (NSString*) focusName
{
  NSView *v = [self focusedControl];
  NSString *name;
  if (v == nil)
    {
      id r = [[_view window] firstResponder];
      return r == nil || r == [_view window] ? @"none" : [@"outside:" stringByAppendingString: NSStringFromClass([r class])];
    }
  name = [self nameForControl: v];
  return name ? name : @"other";
}

/* The window works out its key-view loop once, from the views it had then
   (top to bottom, then left to right). The rows are rebuilt on every
   reload, so link the new ones in, in the order they were laid out:
   from the content view through each control to where Tab went after the
   old last row. Views that can't take focus (labels) are skipped by Tab. */
- (void) linkKeyViews: (NSView*)tabExit
{
  NSEnumerator *e = [[_content subviews] objectEnumerator];
  NSView *v, *prev = _content;
  while ((v = [e nextObject]) != nil)
    {
      [prev setNextKeyView: v];
      prev = v;
    }
  [prev setNextKeyView: tabExit];
}

/* reloadFromModel rebuilds every row control, which would drop keyboard
   focus after each change made from the keyboard. Put it back on the
   control with the same name; a Reset button that is now disabled hands
   focus to its row's control. */
- (void) restoreFocus: (NSString*)name
{
  NSEnumerator *e;
  NSView *v, *found = nil;
  if (name == nil) return;
  e = [[_content subviews] objectEnumerator];
  while ((v = [e nextObject]) != nil && found == nil)
    if ([[self nameForControl: v] isEqual: name] && [(NSControl*)v isEnabled]) found = v;
  if (found == nil && [name hasPrefix: @"reset:"])
    {
      [self restoreFocus: [name substringFromIndex: 6]];
      return;
    }
  if (found != nil) [[_view window] makeFirstResponder: found];
}

static NSString *fittedTitle(NSString *title, NSFont *font, float room);

- (NSPopUpButton*) popupWithChoices: (NSArray*)choices selected: (NSInteger)sel frame: (NSRect)f
{
  NSPopUpButton *p = [[[NSPopUpButton alloc] initWithFrame: f pullsDown: NO] autorelease];
  NSEnumerator *e = [choices objectEnumerator];
  GTSChoice *c;
  /* Room for the title inside the button, left of the arrow. */
  float room = f.size.width - 36;
  while ((c = [e nextObject]) != nil)
    {
      /* A title too long for the button is shortened at a word with an
         ellipsis; items stay in choice order, so selection by index is
         unaffected. The full title is the button's tooltip. */
      NSString *full = [c title], *shown = fittedTitle(full, [p font], room);
      /* NSPopUpButton replaces an item with an equal title; never let
         shortening merge two choices. */
      if (![shown isEqual: full] && [p indexOfItemWithTitle: shown] >= 0)
        shown = full;
      [p addItemWithTitle: shown];
    }
  if (sel >= 0 && sel < [p numberOfItems] && sel < (NSInteger)[choices count])
    {
      [p selectItemAtIndex: sel];
      [p setToolTip: [[choices objectAtIndex: sel] title]];
    }
  return p;
}

- (void) reloadFromModel
{
  NSArray *subviews = [[[_content subviews] copy] autorelease];
  NSEnumerator *e = [subviews objectEnumerator];
  NSView *v;
  float width = [_content frame].size.width;
  float y = kMargin, x2 = kMargin + kLabelW + kGap, x3 = x2 + kControlW + kGap;
  NSTextField *t;
  NSPopUpButton *p;
  NSString *note;
  NSUInteger i;
  BOOL editable = [_model isEditable];
  NSView *focused = [self focusedControl];
  NSString *keepFocus = [focused isDescendantOf: _content] ? [self nameForControl: focused] : nil;
  /* Where Tab goes after the last row: kept, so the rebuilt rows can be
     linked back into the window's key-view loop (see linkKeyViews:). */
  NSView *tabExit = [[subviews lastObject] nextKeyView];

  if ([subviews indexOfObjectIdenticalTo: tabExit] != NSNotFound) tabExit = nil;

  while ((v = [e nextObject]) != nil)
    [v removeFromSuperview];

  /* Target */
  t = label([NSString stringWithFormat: GTSLocalized(@"Settings for: %@"), [_model targetTitle]], headingSize(), YES, nil);
  [t setFrame: NSMakeRect(kMargin, y, width - 2 * kMargin, lineHeight(headingSize(), 20))];
  [_content addSubview: t];
  y += lineHeight(headingSize(), 20) + 10;

  /* Theme selection (independent of every setting) */
  t = label(GTSLocalized(@"Theme"), textSize(), YES, nil);
  [t setFrame: NSMakeRect(kMargin, y + 3, kLabelW, lineHeight(textSize(), 20))];
  [_content addSubview: t];
  p = [self popupWithChoices: [_model themeChoices] selected: [_model selectedThemeIndex]
                       frame: NSMakeRect(x2, y, kControlW, 26)];
  [p setTag: kThemePopupTag];
  [p setTarget: self];
  [p setAction: @selector(themeChanged:)];
  [p setEnabled: editable];
  [_content addSubview: p];
  {
    /* Seeded-theme states can be a sentence or two: wrap, don't clip. */
    float h = wrappedHeight([_model themeStateText], kControlW + kResetW, smallSize());
    t = label([_model themeStateText], smallSize(), NO, secondaryColor());
    [[t cell] setWraps: YES];
    [t setFrame: NSMakeRect(x2, y + 27, kControlW + kResetW, h)];
    [_content addSubview: t];
    y += 30 + (h > lineHeight(smallSize(), 16) ? h : lineHeight(smallSize(), 16));
  }
  note = [_model themeNote];
  if ([note length] > 0)
    {
      float h = wrappedHeight(note, width - x2 - kMargin, smallSize());
      t = label(note, smallSize(), NO, secondaryColor());
      [[t cell] setWraps: YES];
      [t setFrame: NSMakeRect(x2, y, width - x2 - kMargin, h)];
      [_content addSubview: t];
      y += h + 4;
    }
  if ([_model offersFollowSystem])
    {
      NSButton *b = [[[NSButton alloc] initWithFrame: NSMakeRect(x2, y, kControlW + kResetW, 22)] autorelease];
      float h;
      [b setButtonType: NSSwitchButton];
      [b setTitle: [_model followSystemTitle]];
      [b setState: [_model followsSystem] ? NSOnState : NSOffState];
      [b setTag: kFollowSwitchTag];
      [b setTarget: self];
      [b setAction: @selector(followChanged:)];
      [b setEnabled: editable];
      [_content addSubview: b];
      y += 24;
      note = [_model followSystemNote];
      h = wrappedHeight(note, width - x2 - kMargin, smallSize());
      t = label(note, smallSize(), NO, secondaryColor());
      [[t cell] setWraps: YES];
      [t setFrame: NSMakeRect(x2, y, width - x2 - kMargin, h)];
      [_content addSubview: t];
      y += h + 4;
    }
  y += 8;

  /* Settings of the theme that applies to this target */
  ASSIGN(_rows, [_model rows]);
  if ([_rows count] > 0)
    {
      NSBox *sep = [[[NSBox alloc] initWithFrame: NSMakeRect(kMargin, y, width - 2 * kMargin, 1)] autorelease];
      [sep setBoxType: NSBoxSeparator];
      [_content addSubview: sep];
      y += 12;
    }
  for (i = 0; i < [_rows count]; i++)
    {
      GTSSettingRow *row = [_rows objectAtIndex: i];
      BOOL rowEditable = editable && ![row isReadOnly];
      NSButton *reset;

      t = label([row title], textSize(), NO, nil);
      [t setFrame: NSMakeRect(kMargin, y + 3, kLabelW, lineHeight(textSize(), 20))];
      [_content addSubview: t];

      if ([row isFreeForm])
        {
          NSTextField *f = [[[NSTextField alloc] initWithFrame: NSMakeRect(x2, y, kControlW, 24)] autorelease];
          [f setStringValue: [row text] ? [row text] : @""];
          [[f cell] setPlaceholderString: [[[row choices] objectAtIndex: 0] title]];
          [f setTag: kRowTagBase + i];
          [f setTarget: self];
          [f setAction: @selector(textChanged:)];
          [f setDelegate: self];          /* stage on every keystroke, see controlTextDidChange: */
          [f setEnabled: rowEditable];
          [_content addSubview: f];
        }
      else
        {
          p = [self popupWithChoices: [row choices] selected: [row selectedIndex]
                               frame: NSMakeRect(x2, y, kControlW, 26)];
          [p setTag: kRowTagBase + i];
          [p setTarget: self];
          [p setAction: @selector(choiceChanged:)];
          [p setEnabled: rowEditable];
          [_content addSubview: p];
        }

      reset = [[[NSButton alloc] initWithFrame: NSMakeRect(x3, y, kResetW, 26)] autorelease];
      [reset setTitle: GTSLocalized(@"Reset")];
      [reset setTag: kRowTagBase + i];
      [reset setTarget: self];
      [reset setAction: @selector(resetRow:)];
      [reset setEnabled: rowEditable && [row canReset]];
      [_content addSubview: reset];

      t = label([row stateText], smallSize(), NO, secondaryColor());
      [t setFrame: NSMakeRect(x2, y + 27, kControlW + kResetW, lineHeight(smallSize(), 16))];
      [_content addSubview: t];
      y += 28 + lineHeight(smallSize(), 16);
      if ([[row note] length] > 0)
        {
          float h = wrappedHeight([row note], width - x2 - kMargin, smallSize());
          t = label([row note], smallSize(), NO, secondaryColor());
          [[t cell] setWraps: YES];
          [t setFrame: NSMakeRect(x2, y, width - x2 - kMargin, h)];
          [_content addSubview: t];
          y += h;
        }
      y += 10;
    }

  [_content setFrameSize: NSMakeSize(width, y + kMargin)];
  [_content setNeedsDisplay: YES];
  [self linkKeyViews: tabExit];
  [self refreshButtons];
  [self restoreFocus: keepFocus];
}

/* Message + button state only; never rebuilds the rows, so an active
   field editor survives. */
- (void) refreshButtons
{
  [_message setStringValue: [_model message] ? [_model message] : @""];
  [_apply setEnabled: [_model isEditable] && [_model hasChanges]];
  [_cancel setEnabled: [_model hasChanges]];
}

/* Editable free-form fields (labels are NSTextFields too, but not editable). */
- (NSArray*) editableFields
{
  NSMutableArray *a = [NSMutableArray array];
  NSEnumerator *e = [[_content subviews] objectEnumerator];
  NSView *v;
  while ((v = [e nextObject]) != nil)
    if ([v isKindOfClass: [NSTextField class]] && [(NSTextField*)v isEditable])
      [a addObject: v];
  return a;
}

/* title, or its longest word-boundary prefix plus an ellipsis that fits
   in room points with font. */
static NSString *
fittedTitle(NSString *title, NSFont *font, float room)
{
  NSString *ell = [NSString stringWithFormat: @"%C", (unichar)0x2026];
  NSString *s = title;
  NSRange r;
  if (font == nil || [font widthOfString: title] <= room) return title;
  while ((r = [s rangeOfString: @" " options: NSBackwardsSearch]).location != NSNotFound && r.location > 0)
    {
      s = [s substringToIndex: r.location];
      if ([font widthOfString: [s stringByAppendingString: ell]] <= room)
        return [s stringByAppendingString: ell];
    }
  return title;
}

/* Text currently shown in a field, including uncommitted field-editor text. */
static NSString *
fieldText(NSTextField *f)
{
  /* Copy: the field editor's string is live storage and is emptied when
     editing ends (makeFirstResponder: nil), which would turn the typed text
     into "" -- i.e. a Reset -- before the model sees it. */
  NSText *ed = [f currentEditor];
  return [[(ed ? [ed string] : [f stringValue]) copy] autorelease];
}

/* Stage what every free-form field shows. NO if any value is invalid
   (the model's message says why); nothing is staged for that field. */
/* (row, visible text) for every editable field, including text still in
   the field editor. */
- (NSArray*) pendingTexts
{
  NSMutableArray *a = [NSMutableArray array];
  NSEnumerator *e = [[self editableFields] objectEnumerator];
  NSTextField *f;
  while ((f = [e nextObject]) != nil)
    {
      GTSSettingRow *row = [self rowForControl: f];
      if (row != nil)
        [a addObject: [NSArray arrayWithObjects: row, fieldText(f), nil]];
    }
  return a;
}

- (void) controlTextDidChange: (NSNotification*)n
{
  NSTextField *f = [n object];
  GTSSettingRow *row = [self rowForControl: f];
  if (row == nil) return;
  [_model setText: fieldText(f) forRow: row];
  [self refreshButtons];
}

/* Leaving a field (Tab, click elsewhere) with text the model refuses puts
   the stored value back; the model's message still says why. Return is
   handled by the field's action (textChanged:), which keeps the text. */
- (void) controlTextDidEndEditing: (NSNotification*)n
{
  NSTextField *f = [n object];
  GTSSettingRow *row = [self rowForControl: f];
  int movement = [[[n userInfo] objectForKey: @"NSTextMovement"] intValue];
  if (row == nil || movement == NSReturnTextMovement || _applying) return;
  if (![_model setText: fieldText(f) forRow: row])
    [self performSelector: @selector(reloadFromModel) withObject: nil afterDelay: 0];
}

- (NSControl*) controlOfClass: (Class)c tag: (NSInteger)tag title: (NSString*)title
{
  NSEnumerator *e = [[_content subviews] objectEnumerator];
  NSView *v;
  while ((v = [e nextObject]) != nil)
    if ([v isKindOfClass: c] && (tag < 0 || [(NSControl*)v tag] == tag)
      && (title == nil || [[(NSButton*)v title] isEqual: title]))
      return (NSControl*)v;
  return nil;
}

- (NSInteger) rowIndexForSetting: (NSString*)ident
{
  NSUInteger i;
  for (i = 0; i < [_rows count]; i++)
    if ([[[[_rows objectAtIndex: i] setting] identifier] isEqual: ident]) return i;
  return -1;
}

- (BOOL) performScriptedAction: (NSString*)action
{
  NSArray *w = [action componentsSeparatedByString: @" "];
  NSString *verb = [w count] ? [w objectAtIndex: 0] : @"";
  NSControl *c = nil;

  if ([verb isEqual: @"apply"]) c = _apply;
  else if ([verb isEqual: @"cancel"]) c = _cancel;
  else if ([verb isEqual: @"reload"]) c = _reload;
  if (c != nil)
    {
      if (![c isEnabled]) return NO;
      [(NSButton*)c performClick: self];
      return YES;
    }
  if ([verb isEqual: @"focus"])
    {
      fprintf(stderr, "script: focus: %s\n", [[self focusName] UTF8String]);
      return YES;
    }
  if ([verb isEqual: @"fonts"])
    {
      /* Test hook: the smallest and largest label sizes, and whether every
         label without the normal text colour uses the secondary colour. */
      NSMutableArray *labels = [NSMutableArray arrayWithObject: _message];
      NSEnumerator *e = [[_content subviews] objectEnumerator];
      NSView *v;
      float lo = 1000, hi = 0;
      BOOL themed = YES;
      while ((v = [e nextObject]) != nil)
        if ([v isKindOfClass: [NSTextField class]] && ![(NSTextField*)v isEditable])
          [labels addObject: v];
      e = [labels objectEnumerator];
      while ((v = [e nextObject]) != nil)
        {
          NSTextField *f = (NSTextField*)v;
          NSColor *c = [f textColor];
          float size = [[f font] pointSize];
          if (size < lo) lo = size;
          if (size > hi) hi = size;
          if (c != nil && ![c isEqual: [NSColor controlTextColor]]
              && ![c isEqual: [NSColor textColor]] && ![c isEqual: secondaryColor()])
            themed = NO;
        }
      fprintf(stderr, "script: fonts: smallest=%g largest=%g system=%g small=%g colours=%s\n",
              lo, hi, textSize(), smallSize(), themed ? "theme" : "fixed");
      return YES;
    }
  if ([verb isEqual: @"theme"] && [w count] == 2)
    {
      NSArray *vals = [[_model themeChoices] valueForKey: @"value"];
      NSUInteger i = [vals indexOfObject: [w objectAtIndex: 1]];
      NSPopUpButton *p = (NSPopUpButton*)[self controlOfClass: [NSPopUpButton class] tag: kThemePopupTag title: nil];
      if (i == NSNotFound || p == nil || ![p isEnabled]) return NO;
      [p selectItemAtIndex: i];
      [p sendAction: [p action] to: [p target]];
      return YES;
    }
  if ([verb isEqual: @"follow"] && [w count] == 2)
    {
      NSButton *b = (NSButton*)[self controlOfClass: [NSButton class] tag: kFollowSwitchTag title: nil];
      BOOL on = [[w objectAtIndex: 1] isEqual: @"on"];
      if (b == nil || ![b isEnabled] || ([b state] == NSOnState) == on) return NO;
      [b performClick: self];
      return [_model followsSystem] == on;
    }
  if ([verb isEqual: @"type"] && [w count] >= 3)
    {
      /* Click into the field and type, leaving the edit uncommitted. */
      NSInteger r = [self rowIndexForSetting: [w objectAtIndex: 1]];
      NSString *text = [[w subarrayWithRange: NSMakeRange(2, [w count] - 2)] componentsJoinedByString: @" "];
      NSEnumerator *e = [[self editableFields] objectEnumerator];
      NSTextField *f = nil, *x;
      NSText *ed;
      while ((x = [e nextObject]) != nil)
        if ([x tag] == kRowTagBase + r) f = x;
      if (r < 0 || f == nil || ![f isEnabled]) return NO;
      [[_view window] makeFirstResponder: f];
      ed = [f currentEditor];
      if (ed == nil) return NO;
      [ed selectAll: nil];
      [ed insertText: text];
      return YES;
    }
  if (([verb isEqual: @"choose"] && [w count] >= 3) || ([verb isEqual: @"reset"] && [w count] == 2))
    {
      NSInteger r = [self rowIndexForSetting: [w objectAtIndex: 1]];
      GTSSettingRow *row;
      if (r < 0) return NO;
      row = [_rows objectAtIndex: r];
      if ([verb isEqual: @"reset"])
        c = [self controlOfClass: [NSButton class] tag: kRowTagBase + r title: GTSLocalized(@"Reset")];
      else
        {
          NSString *val = [[w subarrayWithRange: NSMakeRange(2, [w count] - 2)] componentsJoinedByString: @" "];
          NSUInteger i, n = [[row choices] count];
          NSEnumerator *e = [[_content subviews] objectEnumerator];
          NSView *v;
          NSPopUpButton *p = nil;
          while ((v = [e nextObject]) != nil)
            if ([v isKindOfClass: [NSPopUpButton class]] && [(NSControl*)v tag] == kRowTagBase + r)
              p = (NSPopUpButton*)v;
          for (i = 0; i < n; i++)
            if ([[[[row choices] objectAtIndex: i] value] isEqual: val]) break;
          if (p == nil || i == n || ![p isEnabled]) return NO;
          [p selectItemAtIndex: i];
          [p sendAction: [p action] to: [p target]];
          return YES;
        }
      if (c == nil || ![c isEnabled]) return NO;
      [(NSButton*)c performClick: self];
      return YES;
    }
  return NO;
}

/* The row a control belongs to, or nil for any control that is not a row
   control (the theme popup, the buttons, labels). */
- (GTSSettingRow*) rowForControl: (id)control
{
  NSInteger i = [control tag] - kRowTagBase;
  if ([control tag] < kRowTagBase || i >= (NSInteger)[_rows count]) return nil;
  return [_rows objectAtIndex: i];
}

- (void) themeChanged: (id)sender
{
  [_model selectThemeChoiceAtIndex: [sender indexOfSelectedItem]];
  [self reloadFromModel];
}

- (void) choiceChanged: (id)sender
{
  GTSSettingRow *row = [self rowForControl: sender];
  if (row == nil) return;
  [_model selectChoiceAtIndex: [sender indexOfSelectedItem] forRow: row];
  [self reloadFromModel];
}

- (void) textChanged: (id)sender
{
  GTSSettingRow *row = [self rowForControl: sender];
  if (row == nil) return;
  if (![_model setText: [sender stringValue] forRow: row])
    {
      /* Refused (Return with invalid text): keep what the user typed,
         selected so it can be retyped, and show why. Nothing is staged and
         the stored value is untouched. Leaving the field or Revert restores
         the stored value (controlTextDidEndEditing:, cancel:). */
      [self refreshButtons];
      [sender selectText: self];
      return;
    }
  [self reloadFromModel];
}

- (void) followChanged: (id)sender
{
  if (![_model setFollowsSystem: [sender state] == NSOnState])
    [self refreshButtons];     /* refused: the message says why */
  [self reloadFromModel];
}

- (void) resetRow: (id)sender
{
  GTSSettingRow *row = [self rowForControl: sender];
  if (row == nil) return;
  [_model resetRow: row];
  [self reloadFromModel];
}

- (void) apply: (id)sender
{
  GTSApplyOutcome *o;
  NSArray *pending;

  /* A host calling back into Apply from a callback is ignored: one attempt
     at a time, each with its own outcome. */
  if (_applying) return;
  _applying = YES;
  /* Reset the guard however we leave: an exception from the model, the view
     or a host callback must not disable Apply for good. Not swallowed. */
  @try
    {
      /* End editing, then hand every field's visible text to the model, which
         stages it or records a fresh Refused outcome (invalid text) and stops. */
      pending = [self pendingTexts];
      [[_view window] makeFirstResponder: nil];
      [_model applyWithPendingTexts: pending];
      /* Capture THIS attempt's outcome before any callback runs: a host that
         edits or switches target inside one callback must not change what the
         other receives. */
      o = [[[_model lastApplyOutcome] retain] autorelease];
      [self reloadFromModel];
      if (_delegate != nil)
        {
          /* Legacy: "something was written" (Saved or SavedRefreshFailed). It is
             NOT proof that reload or live application succeeded; the outcome is
             the authority. */
          if ([o didWrite] && [_delegate respondsToSelector: @selector(themeSettingsEditorDidApply:)])
            [_delegate themeSettingsEditorDidApply: self];
          if (o != nil && [_delegate respondsToSelector: @selector(themeSettingsEditor:didFinishApplyWithOutcome:)])
            [_delegate themeSettingsEditor: self didFinishApplyWithOutcome: o];
        }
    }
  @finally
    {
      _applying = NO;
    }
}

- (void) cancel: (id)sender
{
  /* Escape can arrive mid-edit: end the edit first, so the field editor
     isn't left attached to a field that reload removes. */
  NSString *keep = [self nameForControl: [self focusedControl]];
  [self endOwnEditing];
  [_model cancel];
  [self reloadFromModel];
  [self restoreFocus: keep];     /* back in the field, if one was edited */
}

- (void) reload: (id)sender
{
  [_model reload];
  [self reloadFromModel];
}
@end

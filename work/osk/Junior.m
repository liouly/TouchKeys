#import "BaldurKeys.h"
#import "BaldurLift.h"
#import "BaldurLock.h"
#import "Auto.h"
#import "Launcher.h"
#import <Carbon/Carbon.h>
// Standalone desktop mode. No login window or driver integration.
bool baldurLocked(void){return false;}
bool baldurLockRaise(NSWindow *w,bool up){return false;}
bool baldurLockKey(uint16_t c,unsigned m){return false;}
bool baldurLiftReady(struct BaldurLiftReady *r){return false;}
void baldurLiftPrepare(void (*l)(const char *,...),void (*f)(const uint8_t *,long)){}
bool baldurLiftOpen(void){return false;}
bool baldurLiftGive(struct BaldurLiftMessage m,const void *p){return false;}
void baldurLiftDown(void){}
void baldurLiftClose(void){}
static NSWindow *trial;
static NSTextView *pad;
static NSStatusItem *item;
static NSTextField *hint;
static BOOL automatic,enabled;
static pid_t shownFor;
static NSUInteger generation;
static id tapMonitor;
static id lastField;
static BOOL polling, suppressed, paused, secureSession;
static uint32_t dismissedClicks;
static uint32_t clickCount(void){
    return CGEventSourceCounterForEventType(kCGEventSourceStateCombinedSessionState,kCGEventLeftMouseUp);
}
static void suppressField(void){
    suppressed=YES;
    dismissedClicks=clickCount();
}
static NSUInteger misses;
static dispatch_queue_t probeQueue;
static BOOL ballEnabled, asleep, locked, switched;
static void syncBall(void){
    jkDisplayLauncher(ballEnabled && !paused && !baldurKeysShown());
}
static void prepareBall(dispatch_block_t launch){
    jkCreateLauncher(launch);
    // The global click counter also includes releases on our own panel.
    ((JKLauncher *)jkPanel.contentView).didRelease=^{
        generation++;
        if(suppressed)dismissedClicks=clickCount();
    };
}
static void presentKeys(CGPoint point,BOOL positioned){
    jkDisplayLauncher(NO);
    baldurKeysShow(point,positioned);
}
static void watch(void);
static BOOL inputReady;
static NSTimeInterval firstTrusted;
static BOOL waitingForGrant;
bool juniorCanPost(void){
    return inputReady && AXIsProcessTrusted() && CGPreflightPostEventAccess();
}
static BOOL permissions(void) {
    // Do not prime CoreGraphics with a negative preflight while the user
    // is still granting accessibility access in System Settings.
    BOOL trusted=AXIsProcessTrusted();
    NSTimeInterval now=NSProcessInfo.processInfo.systemUptime;
    if(!trusted){
        waitingForGrant=YES;
        firstTrusted=0;
    }else if(waitingForGrant){
        if(!firstTrusted)firstTrusted=now;
        if(now-firstTrusted>=0.8)waitingForGrant=NO;
    }
    BOOL ready=trusted && !waitingForGrant && CGPreflightPostEventAccess();
    NSString *status=ready?@"已允许跨应用输入":!trusted?@"仅限试打":
        waitingForGrant?@"正在确认授权…":@"发送按键需授权";
    if(![hint.stringValue isEqual:status])hint.stringValue=status;
    NSString *title=ready?@"":@"需授权";
    if(![item.button.title isEqual:title])item.button.title=title;
    if(ready!=inputReady){
        inputReady=ready;
        watch();
    }
    return ready;
}
static void dismiss(void) {
    generation++;
    automatic=NO;
    shownFor=0;
    baldurKeysHide();
    syncBall();
}
// Secure prompts may expose no AX field. React to the mode transition only,
// so closing the keyboard still works while the prompt stays open.
static BOOL handleSecureInput(pid_t pid){
    BOOL secure=IsSecureEventInputEnabled();
    if(secure==secureSession)return secure;
    secureSession=secure;
    generation++;
    lastField=nil;
    misses=0;
    suppressed=NO;
    if(secure){
        BOOL manual=baldurKeysShown() && !automatic;
        if(baldurKeysShown())baldurKeysHide();
        automatic=!manual;
        shownFor=pid;
        presentKeys(CGPointZero,false);
    }else if(automatic){
        dismiss();
    }else if(baldurKeysShown()){
        baldurKeysHide();
        presentKeys(CGPointZero,false);
    }
    return secure;
}
static void pollFocus(void){
    if(paused || !permissions() || !enabled)return;
    NSRunningApplication *front=NSWorkspace.sharedWorkspace.frontmostApplication;
    pid_t pid=front.processIdentifier;
    if(pid<=0 || pid==getpid() || [front.bundleIdentifier isEqual:@"com.apple.loginwindow"])return;
    if(handleSecureInput(pid))return;
    if(polling)return;
    uint32_t clicks=suppressed?clickCount():dismissedClicks;
    BOOL retap=clicks!=dismissedClicks;
    CGPoint cursor=NSEvent.mouseLocation;
    cursor.y=NSMaxY(NSScreen.screens.firstObject.frame)-cursor.y;
    NSUInteger ticket=generation;
    polling=YES;
    dispatch_async(probeQueue,^{
        id field=nil;
        JKHit hit=jkSystemFocus(pid,&field);
        BOOL reopen=retap && hit==JKField && jkInside((__bridge AXUIElementRef)field,cursor);
        dispatch_async(dispatch_get_main_queue(),^{
            polling=NO;
            if(ticket!=generation || !enabled || paused || IsSecureEventInputEnabled() || NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier!=pid)return;
            if(hit!=JKField){
                if(++misses>=2){
                    lastField=nil; suppressed=NO;
                    if(automatic && baldurKeysShown())dismiss();
                }
                return;
            }
            misses=0;
            if(retap)dismissedClicks=clicks;
            if(reopen || ![lastField isEqual:field]){
                lastField=field;
                suppressed=NO;
            }
            if(!suppressed && !baldurKeysShown()){
                automatic=YES;
                shownFor=pid;
                presentKeys(CGPointZero,false);
            }
        });
    });
}
static void probe(CGPoint point,NSUInteger ticket,int pass){
    if(ticket!=generation || !enabled || paused || secureSession || IsSecureEventInputEnabled())return;
    NSRunningApplication *front=NSWorkspace.sharedWorkspace.frontmostApplication;
    pid_t pid=front.processIdentifier;
    if(pid<=0 || pid==NSProcessInfo.processInfo.processIdentifier || [front.bundleIdentifier isEqual:@"com.apple.loginwindow"])return;
    if(!permissions() || ticket!=generation)return;
    dispatch_async(probeQueue,^{
        JKHit hit=jkProbe(pid,point);
        dispatch_async(dispatch_get_main_queue(),^{
            if(ticket!=generation || IsSecureEventInputEnabled() || NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier!=pid)return;
            OskAnswer answer=jkDecide(hit,pass==2,baldurKeysShown(),automatic);
            if(hit==JKField && automatic && shownFor!=pid){
                baldurKeysHide();
                answer=OskShow;
            }
            if(answer==OskShow){
                suppressed=NO;
                automatic=YES;
                shownFor=pid;
                presentKeys(point,true);
            }else if(answer==OskHide)dismiss();
            else if(hit!=JKField && pass<2)
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW,(pass?210:90)*NSEC_PER_MSEC),dispatch_get_main_queue(),^{probe(point,ticket,pass+1);});
        });
    });
}
static void watch(void){
    generation++;
    lastField=nil; suppressed=NO; misses=0;
    if(tapMonitor){[NSEvent removeMonitor:tapMonitor];tapMonitor=nil;}
    if(!enabled || !inputReady){secureSession=NO;if(automatic)dismiss();return;}
    tapMonitor=[NSEvent addGlobalMonitorForEventsMatchingMask:NSEventMaskLeftMouseUp handler:^(NSEvent *event){
        CGPoint point=event.CGEvent?CGEventGetLocation(event.CGEvent):NSEvent.mouseLocation;
        if(!event.CGEvent)point.y=NSMaxY(NSScreen.screens.firstObject.frame)-point.y;
        if(baldurKeysAt(point))return;
        NSUInteger ticket=++generation;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,55*NSEC_PER_MSEC),dispatch_get_main_queue(),^{probe(point,ticket,0);});
    }];
}
BOOL juniorInsertTrialVoice(NSString *text){
    if(!trial.isVisible || trial.isMiniaturized || !pad || pad.window!=trial || !pad.editable || !text.length)return NO;
    if(![trial makeFirstResponder:pad] || trial.firstResponder!=pad)return NO;
    [pad insertText:text replacementRange:NSMakeRange(NSNotFound,0)];
    [pad scrollRangeToVisible:pad.selectedRange];
    return YES;
}
bool juniorTrialFocused(void){
    return trial.isKeyWindow && trial.firstResponder==pad;
}
void juniorTrialKey(uint16_t code, CGEventFlags flags){
    if (!juniorTrialFocused()) return;
    CGEventRef ev=CGEventCreateKeyboardEvent(NULL,code,true);
    if (!ev) return;
    CGEventSetFlags(ev,flags);
    NSEvent *key=[NSEvent eventWithCGEvent:ev];
    if (key && !([key modifierFlags]&NSEventModifierFlagCommand && [pad performKeyEquivalent:key]))
        [pad keyDown:key];
    CFRelease(ev);
}
void juniorPost(CGEventRef ev){
    CFRetain(ev);
    dispatch_async(dispatch_get_main_queue(),^{
        if (juniorSettingsKey(ev)) { CFRelease(ev);return; }
        if (juniorTrialFocused()) {
            if(CGEventGetType(ev)==kCGEventKeyDown){
                NSEvent *key=[NSEvent eventWithCGEvent:ev];
                if(key.modifierFlags & NSEventModifierFlagCommand) [pad performKeyEquivalent:key];
                else {
                    UniChar buf[32]; UniCharCount n=0;
                    CGEventKeyboardGetUnicodeString(ev,32,&n,buf);
                    if(n && buf[0]>=32 && buf[0]!=127 && !(buf[0]>=0xf700 && buf[0]<=0xf8ff))
                        [pad insertText:[NSString stringWithCharacters:buf length:n] replacementRange:NSMakeRange(NSNotFound,0)];
                    else [pad interpretKeyEvents:@[key]];
                }
            }
        } else if (!NSApp.active && juniorCanPost()) CGEventPost(kCGHIDEventTap,ev);
        else if(!NSApp.active) item.button.title=@"需授权";
        CFRelease(ev);
    });
}
static void syncKeyboardMenu(void){
    for(NSMenu *m in @[item.menu,NSApp.mainMenu.itemArray.firstObject.submenu]){
        [m itemWithTitle:@"语音输入"].state=juniorVoiceEnabled()?NSControlStateValueOn:NSControlStateValueOff;
        [m itemWithTitle:@"单键语音"].state=juniorVoiceOnly()?NSControlStateValueOn:NSControlStateValueOff;
        [m itemWithTitle:@"跟随系统输入法"].state=juniorFollowsInput()?NSControlStateValueOn:NSControlStateValueOff;
    }
}
bool juniorAutoPopupEnabled(void){return enabled;}
void juniorToggleAutoPopup(void){
    enabled=!enabled;
    [NSUserDefaults.standardUserDefaults setBool:enabled forKey:@"TapToShow"];
    for(NSMenu *m in @[item.menu,NSApp.mainMenu.itemArray.firstObject.submenu])
        [m itemWithTitle:@"点输入框自动弹出"].state=enabled?NSControlStateValueOn:NSControlStateValueOff;
    watch();
    permissions();
}
@interface Junior : NSObject<NSApplicationDelegate,NSWindowDelegate>
@end
@implementation Junior
- (void)show:(id)sender {
    if(paused)return;
    generation++;automatic=NO;shownFor=0;
    presentKeys(CGPointZero,false);
}
- (void)toggleBall:(id)sender {
    ballEnabled=!ballEnabled;
    [NSUserDefaults.standardUserDefaults setBool:ballEnabled forKey:@"ShowBall"];
    for(NSMenu *m in @[item.menu,NSApp.mainMenu.itemArray.firstObject.submenu])
        [m itemWithTitle:@"显示悬浮球"].state=ballEnabled?NSControlStateValueOn:NSControlStateValueOff;
    syncBall();
}
- (void)hide:(id)sender {suppressField();dismiss();}
- (void)toggleVoice:(id)sender {juniorToggleVoice();}
- (void)voiceOnly:(id)sender {juniorSetVoiceOnly(!juniorVoiceOnly());[self show:nil];}
- (void)modelSettings:(id)sender {juniorShowModelSettings();}
- (void)toggleFollow:(id)sender {juniorToggleFollow();}
- (void)toggleAuto:(NSMenuItem *)sender {juniorToggleAutoPopup();}
- (void)nine:(id)sender {baldurKeysLayout(true,true);[self show:nil];}
- (void)full:(id)sender {baldurKeysFloat(true);baldurKeysLayout(true,false);[self show:nil];}
- (void)test:(id)sender {
    generation++;
    [trial makeKeyAndOrderFront:nil];
    [trial makeFirstResponder:pad];
    [NSApp activateIgnoringOtherApps:YES];
}
- (void)access:(id)sender {
    if(!AXIsProcessTrusted()){
        NSDictionary *options=@{(__bridge NSString *)kAXTrustedCheckOptionPrompt:@YES};
        AXIsProcessTrustedWithOptions((__bridge CFDictionaryRef)options);
    }else if(sender && !permissions() && !waitingForGrant)CGRequestPostEventAccess();
    if(sender) [NSWorkspace.sharedWorkspace openURL:[NSURL URLWithString:@"x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"]];
}
- (void)windowDidBecomeKey:(NSNotification *)note{
    permissions();
}
- (void)windowWillClose:(NSNotification *)note{
    if(note.object==trial && trial.isKeyWindow)juniorCancelVoice();
}
- (BOOL)applicationShouldHandleReopen:(NSApplication *)app hasVisibleWindows:(BOOL)flag{
    // Only the explicit menu action should open the typing test.
    return NO;
}
- (void)applicationWillTerminate:(NSNotification *)n {baldurKeysHide();}
- (void)applicationDidFinishLaunching:(NSNotification *)n {
    [NSUserDefaults.standardUserDefaults registerDefaults:@{@"TapToShow":@YES,@"ShowBall":@YES,@"BallHeight":@0.55}];
    ballEnabled=[NSUserDefaults.standardUserDefaults boolForKey:@"ShowBall"];
    enabled=[NSUserDefaults.standardUserDefaults boolForKey:@"TapToShow"];
    probeQueue=dispatch_queue_create("local.y700.JuniorKeys.focus",DISPATCH_QUEUE_SERIAL);
    NSMenu *menu=[NSMenu new];
    NSMenuItem *toggle=[menu addItemWithTitle:@"点输入框自动弹出" action:@selector(toggleAuto:) keyEquivalent:@""];
    toggle.target=self;
    toggle.state=enabled?NSControlStateValueOn:NSControlStateValueOff;
    NSMenuItem *ball=[menu addItemWithTitle:@"显示悬浮球" action:@selector(toggleBall:) keyEquivalent:@""];
    ball.target=self;
    ball.state=ballEnabled?NSControlStateValueOn:NSControlStateValueOff;
    NSMenuItem *follow=[menu addItemWithTitle:@"跟随系统输入法" action:@selector(toggleFollow:) keyEquivalent:@""];
    follow.target=self;
    follow.toolTip=@"开启后，26 键全键盘跟随系统输入法，并在功能键下方显示数字行。九宫格仍使用内置拼音。";
    NSMenuItem *voice=[menu addItemWithTitle:@"语音输入" action:@selector(toggleVoice:) keyEquivalent:@""];
    voice.target=self;
    [menu addItemWithTitle:@"大模型设置…" action:@selector(modelSettings:) keyEquivalent:@""].target=self;
    [menu addItem:NSMenuItem.separatorItem];
    for(NSArray *spec in @[@[@"显示键盘",@"show:"],@[@"隐藏键盘",@"hide:"],@[],@[@"单键语音",@"voiceOnly:"],@[@"九宫格拼音",@"nine:"],@[@"半屏全键盘",@"full:"],@[],@[@"试打窗口",@"test:"],@[@"跨应用输入权限…",@"access:"],@[],@[@"退出指间键盘",@"terminate:"]]){
        if(!spec.count){[menu addItem:NSMenuItem.separatorItem];continue;}
        NSMenuItem *entry=[menu addItemWithTitle:spec[0] action:NSSelectorFromString(spec[1]) keyEquivalent:spec==nil?@"":@""];
        entry.target=[spec[1] isEqual:@"terminate:"]? (id)NSApp:self;
    }
    item=[NSStatusBar.systemStatusBar statusItemWithLength:NSVariableStatusItemLength];
    item.button.image=jkKeyboardMark();
    item.button.toolTip=@"指间键盘";
    item.menu=menu;
    NSMenu *bar=[NSMenu new];
    NSMenuItem *root=[bar addItemWithTitle:@"指间键盘" action:nil keyEquivalent:@""];
    root.submenu=[menu copy];
    root.submenu.itemArray.lastObject.keyEquivalent=@"q";
    NSApp.mainMenu=bar;
    NSRect screen=NSScreen.screens.firstObject.visibleFrame;
    CGFloat w=MIN(574,screen.size.width-32);
    trial=[[NSWindow alloc] initWithContentRect:NSMakeRect(NSMidX(screen)-w/2,NSMaxY(screen)-195,w,148) styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable|NSWindowStyleMaskMiniaturizable backing:NSBackingStoreBuffered defer:NO];
    trial.title=@"指间键盘 · 拼音试打";
    trial.restorable=NO;
    trial.releasedWhenClosed=NO; trial.delegate=self;
    NSScrollView *scroll=[[NSScrollView alloc]initWithFrame:NSMakeRect(14,54,w-28,82)];
    scroll.borderType=NSBezelBorder;scroll.hasVerticalScroller=YES;
    pad=[[NSTextView alloc]initWithFrame:NSMakeRect(0,0,w-32,78)];
    pad.richText=NO; pad.font=[NSFont systemFontOfSize:23];pad.textContainerInset=NSMakeSize(6,6);
    pad.autoresizingMask=NSViewWidthSizable;pad.textContainer.widthTracksTextView=YES;
    scroll.documentView=pad; [trial.contentView addSubview:scroll];
    NSSegmentedControl *switcher=[NSSegmentedControl segmentedControlWithLabels:@[@"九宫格",@"半屏 26 键"] trackingMode:NSSegmentSwitchTrackingMomentary target:self action:@selector(pick:)];
    switcher.frame=NSMakeRect(12,10,188,32);[trial.contentView addSubview:switcher];
    hint=[NSTextField labelWithString:@"仅限试打"];hint.frame=NSMakeRect(208,18,w-353,18); hint.textColor=NSColor.secondaryLabelColor;[trial.contentView addSubview:hint];
    NSButton *perm=[NSButton buttonWithTitle:@"跨应用输入权限…" target:self action:@selector(access:)];
    perm.frame=NSMakeRect(w-148,10,140,32);[trial.contentView addSubview:perm];
    baldurKeysPrepare(^{generation++;automatic=NO;suppressField();syncBall();}, ^{syncKeyboardMenu();});
    syncKeyboardMenu();
    prepareBall(^{[self show:nil];});
    syncBall();
    permissions();
    NSNotificationCenter *wc=NSWorkspace.sharedWorkspace.notificationCenter;
    [wc addObserverForName:NSWorkspaceDidActivateApplicationNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n){
        NSRunningApplication *next=n.userInfo[NSWorkspaceApplicationKey];
        juniorCancelVoice();
        // The trial window borrows focus without changing the keyboard's visibility.
        if(next.processIdentifier==getpid() && trial.isVisible)return;
        if(automatic && next && next.processIdentifier!=shownFor && !secureSession){
            dismiss();
        }
    }];
    void (^updateSession)(void)=^{
        paused=asleep || locked || switched;
        if(paused){secureSession=NO;dismiss();}
        else syncBall();
    };
    void (^pause)(NSNotification *)=^(NSNotification *n){asleep=YES;updateSession();};
    void (^resume)(NSNotification *)=^(NSNotification *n){asleep=NO;updateSession();};
    [wc addObserverForName:NSWorkspaceScreensDidSleepNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:pause];
    [wc addObserverForName:NSWorkspaceScreensDidWakeNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:resume];
    NSDistributedNotificationCenter *dc=NSDistributedNotificationCenter.defaultCenter;
    [wc addObserverForName:NSWorkspaceSessionDidResignActiveNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n){switched=YES;updateSession();}];
    [wc addObserverForName:NSWorkspaceSessionDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n){switched=NO;updateSession();}];
    [dc addObserverForName:@"com.apple.screenIsLocked" object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n){locked=YES;updateSession();}];
    [dc addObserverForName:@"com.apple.screenIsUnlocked" object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *n){locked=NO;updateSession();}];
    [NSTimer scheduledTimerWithTimeInterval:0.4 repeats:YES block:^(NSTimer *t){pollFocus();}];
    if(!AXIsProcessTrusted()) [self access:nil];
}
- (void)pick:(NSSegmentedControl *)s {if(s.selectedSegment==0)[self nine:nil];else [self full:nil];[trial makeFirstResponder:pad];}
@end
int main(void){@autoreleasepool{[NSApplication sharedApplication]; Junior *app=[Junior new];NSApp.delegate=app;[NSApp run];(void)app;}return 0;}

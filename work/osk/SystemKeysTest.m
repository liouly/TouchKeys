#import "BaldurKeys.m"
#define main appMain
#import "Junior.m"
#undef main
#include <assert.h>

@interface SystemTestPinyin : BaldurPinyin
@end
@implementation SystemTestPinyin
- (BOOL)usable { return YES; }
- (BOOL)busy { return NO; }
@end

static void waitForInput(double seconds) {
    NSDate *end=[NSDate dateWithTimeIntervalSinceNow:seconds];
    while(end.timeIntervalSinceNow>0) {
        NSEvent *e=[NSApp nextEventMatchingMask:NSEventMaskAny untilDate:end inMode:NSDefaultRunLoopMode dequeue:YES];
        if(e) [NSApp sendEvent:e];
    }
}
static BOOL focused(void) {
    return NSApp.active && juniorTrialFocused() && NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier==getpid();
}
static BOOL typeSample(NSString *s) {
    for (NSUInteger i=0;i<s.length;i++) {
        if (!focused()) return NO;
        character([s substringWithRange:NSMakeRange(i,1)],YES);
        waitForInput(0.08);
    }
    return YES;
}
static BOOL checkInput(void) {
    id abc = CFBridgingRelease(TISCopyCurrentASCIICapableKeyboardLayoutInputSource());
    if (!abc || TISSelectInputSource((__bridge TISInputSourceRef)abc)!=noErr) return NO;
    waitForInput(0.3);
    if (!typeSample(@"aB12?!")) return NO;
    NSLog(@"ABC=%@ HID=%d",pad.string,systemDevice!=NULL);
    if (![pad.string isEqual:@"aB12?!"] || !focused()) return NO;
    pad.string=@"";
    typed(NULL,0,(int)(keyOf(OskGlobe)-gBoard.key),OskTyped);
    waitForInput(0.55);
    NSLog(@"Globe switched to %@",sourceName());
    id selected=currentSource();
    if (![sourceProperty((__bridge TISInputSourceRef)selected,kTISPropertyInputSourceID) isEqual:@"com.apple.inputmethod.SCIM.ITABC"]) return NO;
    if (!typeSample(@"nihao") || !focused()) return NO;
    waitForInput(0.3);
    if (!focused() || !pad.hasMarkedText) return NO;
    typed(NULL,0,(int)(keyOf(OskSpace)-gBoard.key),OskTyped);
    waitForInput(0.35);
    NSLog(@"Pinyin=%@",pad.string);
    if (![pad.string isEqual:@"你好"] || pad.hasMarkedText || !focused()) return NO;
    language(true,true);
    waitForInput(0.25);
    BOOL nineOK=gMode.nine && !gSystemTyping && [currentSource() isEqual:abc];
    language(true,false);
    waitForInput(0.25);
    NSLog(@"nine=%d restored=%@",nineOK,sourceName());
    if (!nineOK || !gSystemTyping || ![currentSource() isEqual:selected] || !focused()) return NO;
    pad.string=@"";
    for (const char *c="nihao"; *c; ++c) {
        uint16_t code; bool shift;
        if (!focused() || !osk_ascii(*c,&code,&shift)) return NO;
        juniorTrialKey(code,flags(0));
        waitForInput(0.08);
    }
    if (!focused() || !pad.hasMarkedText) return NO;
    juniorTrialKey(0x31,flags(0));
    waitForInput(0.25);
    NSLog(@"Local fallback=%@",pad.string);
    return [pad.string isEqual:@"你好"] && !pad.hasMarkedText;
}
int main(int argc,char **argv) { @autoreleasepool {
    for (int c=32;c<=126;c++) {
        uint16_t code; bool shift;
        assert(osk_ascii(c,&code,&shift) && systemUsage(code));
        if (c>='a' && c<='z') assert(systemUsage(code)==4+c-'a');
    }
    assert(systemModifiers(1<<OskControl)==1 && systemModifiers(1<<OskShift)==2);
    assert(systemUsage(0x31)==44 && systemUsage(0x33)==42 && systemUsage(0x24)==40);
    [NSApplication sharedApplication];
    NSString *suite=NSUUID.UUID.UUIDString;
    gStore=[[NSUserDefaults alloc] initWithSuiteName:suite];
    gPinyin=[SystemTestPinyin new];
    gFollowInput=false;
    gChinese=gFloating=true;
    gNine=false;
    makePanel();
    refresh();
    assert(!gBoard.digits && gMode.chinese && !gMode.nine);
    juniorToggleFollow();
    assert([gStore boolForKey:@"FollowSystemInput"] && gSystemTyping && !gMode.nine && !gMode.chinese);
    assert(gBoard.digits==10 && osk_keys_top(&gBoard)==OskBar+OskNumberHeight);
    assert(keyOf(OskLayout)->r.y+keyOf(OskLayout)->r.h<=OskBar);
    assert(gBoard.key[gBoard.digits].r.y==OskBar+OskNumberHeight);
    for (int i=0;i<10;i++) {
        OskKey key=gBoard.key[i];
        assert(key.r.y==OskBar && key.r.y+key.r.h<=osk_keys_top(&gBoard));
        assert(key.kind==OskText && key.label[0]=="1234567890"[i]);
        assert(osk_key_at(&gBoard,key.r.x+key.r.w/2,key.r.y+key.r.h/2)==i);
        uint16_t code; bool shift;
        assert(osk_ascii(key.label[0],&code,&shift) && !shift && systemUsage(code)==30+i);
    }
    speechSet(JKReview,@"测试");
    assert(!gSystemTyping && gMode.chinese);
    juniorCancelVoice();
    assert(gSystemTyping);
    juniorToggleFollow();
    assert(!gSystemTyping && gMode.chinese && ![gStore boolForKey:@"FollowSystemInput"]);
    assert(!gBoard.digits && osk_key_at(&gBoard,10,-20)<0);
    language(true,true);
    juniorToggleFollow();
    assert(gMode.nine && !gMode.numberRow && !gBoard.digits && !gSystemTyping);
    assert(osk_keys_top(&gBoard)==OskBar && osk_voice_top(&gBoard)==OskVoiceTop);
    language(true,false);
    assert(gSystemTyping && gBoard.digits==10);
    [gStore removePersistentDomainForName:suite];
    if (argc!=2 || strcmp(argv[1],"--live")) return 0;
    [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
    [NSApp finishLaunching];
    id original=currentSource();
    trial=[[NSWindow alloc]initWithContentRect:NSMakeRect(50,500,380,120) styleMask:NSWindowStyleMaskTitled backing:NSBackingStoreBuffered defer:NO];
    trial.title=@"TouchKeys 输入法测试";
    pad=[[NSTextView alloc]initWithFrame:trial.contentView.bounds];
    [trial.contentView addSubview:pad];
    [trial makeKeyAndOrderFront:nil];
    [trial makeFirstResponder:pad];
    [NSApp activateIgnoringOtherApps:YES];
    for(int i=0;i<20 && !focused();i++)waitForInput(0.1);
    NSLog(@"active=%d trial=%d focus=%d",NSApp.active,juniorTrialFocused(),focused());
    gShown=true;
    BOOL ok=focused() && checkInput();
    releaseSystemKey();
    if (original) TISSelectInputSource((__bridge TISInputSourceRef)original);
    [trial orderOut:nil];
    return ok ? 0 : 1;
}}

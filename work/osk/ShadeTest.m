#import "BaldurKeys.m"
#define main appMain
#import "Junior.m"
#undef main
#include <assert.h>
int main(void) { @autoreleasepool {
    [NSApplication sharedApplication];
    [NSApp setActivationPolicy:NSApplicationActivationPolicyProhibited];
    gView = [[KeysView alloc] initWithFrame:NSMakeRect(0,0,800,400)];
    gView.wantsLayer = YES;
    makeShades();
    gUnit = 0.84;
    osk_layout(&gBoard, (OskMode){.floating=true}, 800);
    int globe = keyOf(OskGlobe) - gBoard.key;
    typed(NULL,0,globe,OskPressed);
    assert(!gShade[0].hidden);
    NSLog(@"globe %d, frame %@",globe,NSStringFromRect(gShade[0].frame));
    typed(NULL,0,globe,OskReleased);
    osk_layout(&gBoard, (OskMode){.chinese=true,.nine=true}, 508);
    NSLog(@"nine keys count %d",gBoard.count);
    assert(globe >= gBoard.count);
    [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.15]];
    if (!gShade[0].hidden) { NSLog(@"stale highlight"); return 1; }
    darken(0,true);
    assert(!gShade[0].hidden);
    lighten();
    assert(gShade[0].hidden);
    puts("OK");
    return 0;
}}

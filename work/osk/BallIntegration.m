#define main juniorMain
#import "Junior.m"
#undef main
#include <assert.h>
static void tapBall(void){
    NSRect bounds=jkPanel.contentView.bounds;
    NSPoint point=NSMakePoint(NSMidX(bounds),NSMidY(bounds));
    for(NSNumber *kind in @[@(NSEventTypeLeftMouseDown),@(NSEventTypeLeftMouseUp)]){
        NSEvent *ev=[NSEvent mouseEventWithType:kind.unsignedIntegerValue location:point modifierFlags:0
            timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:jkPanel.windowNumber context:nil eventNumber:1 clickCount:1 pressure:1];
        [jkPanel sendEvent:ev];
    }
}
int main(void){@autoreleasepool{
    [NSApplication sharedApplication];
    [NSApp setActivationPolicy:NSApplicationActivationPolicyProhibited];
    pid_t target=NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier;
    Junior *delegate=[Junior new];
    ballEnabled=YES;
    [NSUserDefaults.standardUserDefaults registerDefaults:@{@"BallHeight":@0.55}];
    baldurKeysPrepare(^{syncBall();},^{});
    prepareBall(^{[delegate show:nil];});
    syncBall();
    assert(jkPanel.visible);
    [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:3.45]];
    assert(MIN(NSWidth(jkPanel.frame),NSHeight(jkPanel.frame))==jkPeek);
    suppressed=YES;
    dismissedClicks=clickCount()-1;
    tapBall();
    assert(suppressed && dismissedClicks==clickCount());
    [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.35]];
    assert(jkPanel.visible && !baldurKeysShown() && NSEqualSizes(jkPanel.frame.size,NSMakeSize(jkSide,jkSide)));
    tapBall();
    assert(!jkPanel.visible && baldurKeysShown() && !automatic);
    assert(target==NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier);
    [delegate hide:nil];
    assert(jkPanel.visible && !baldurKeysShown() && NSEqualSizes(jkPanel.frame.size,NSMakeSize(jkSide,jkSide)));
    paused=YES;
    syncBall();
    assert(!jkPanel.visible);
    puts("First tap expanded, second opened keyboard without AX, kept focus, returned to ball, hidden on pause");
}}

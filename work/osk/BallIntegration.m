#define main juniorMain
#import "Junior.m"
#undef main
#include <assert.h>
int main(void){@autoreleasepool{
    [NSApplication sharedApplication];
    [NSApp setActivationPolicy:NSApplicationActivationPolicyProhibited];
    pid_t target=NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier;
    Junior *delegate=[Junior new];
    ballEnabled=YES;
    [NSUserDefaults.standardUserDefaults registerDefaults:@{@"BallHeight":@0.55}];
    baldurKeysPrepare(^{syncBall();},^{});
    jkCreateLauncher(^{[delegate show:nil];});
    syncBall();
    assert(jkPanel.visible);
    for(NSNumber *kind in @[@(NSEventTypeLeftMouseDown),@(NSEventTypeLeftMouseUp)]){
        NSEvent *ev=[NSEvent mouseEventWithType:kind.unsignedIntegerValue location:NSMakePoint(26,26) modifierFlags:0
            timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:jkPanel.windowNumber context:nil eventNumber:1 clickCount:1 pressure:1];
        [jkPanel sendEvent:ev];
    }
    assert(!jkPanel.visible && baldurKeysShown() && !automatic);
    assert(target==NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier);
    [delegate hide:nil];
    assert(jkPanel.visible && !baldurKeysShown());
    paused=YES;
    syncBall();
    assert(!jkPanel.visible);
    puts("Manual keyboard opened without AX, kept focus, returned to ball, hidden on pause");
}}

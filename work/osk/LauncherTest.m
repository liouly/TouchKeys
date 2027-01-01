#import "Launcher.h"
#include <assert.h>
static NSBitmapImageRep *checkOpacity(JKLauncher *ball, CGFloat expected){
    NSBitmapImageRep *bitmap=[ball bitmapImageRepForCachingDisplayInRect:ball.bounds];
    [ball cacheDisplayInRect:ball.bounds toBitmapImageRep:bitmap];
    NSColor *center=[bitmap colorAtX:bitmap.pixelsWide/2 y:bitmap.pixelsHigh/2];
    assert(center && fabs(center.alphaComponent-expected)<0.01);
    return bitmap;
}
static void event(NSEventType type, NSPoint point){
    NSEvent *ev=[NSEvent mouseEventWithType:type location:[jkPanel convertPointFromScreen:point]
        modifierFlags:0 timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:jkPanel.windowNumber
        context:nil eventNumber:1 clickCount:1 pressure:1];
    [jkPanel sendEvent:ev];
}
int main(void){@autoreleasepool{
    [NSApplication sharedApplication];
    [NSApp setActivationPolicy:NSApplicationActivationPolicyProhibited];
    [NSUserDefaults.standardUserDefaults registerDefaults:@{@"BallHeight":@0.55}];
    __block int presses=0;
    jkCreateLauncher(^{presses++;jkDisplayLauncher(NO);});
    JKLauncher *ball=(JKLauncher *)jkPanel.contentView;
    pid_t front=NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier;
    jkDisplayLauncher(YES);
    assert(jkPanel.visible && !jkPanel.canBecomeKeyWindow && !jkPanel.canBecomeMainWindow);
    assert(jkPanel.collectionBehavior & NSWindowCollectionBehaviorCanJoinAllSpaces);
    NSBitmapImageRep *bitmap=checkOpacity(ball,0.45);
    [[bitmap representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:@"work/ball.png" atomically:YES];
    NSPoint p=NSMakePoint(NSMidX(jkPanel.frame),NSMidY(jkPanel.frame));
    NSPoint q=NSMakePoint(p.x,p.y+86);
    event(NSEventTypeLeftMouseDown,p);
    checkOpacity(ball,0.85);
    event(NSEventTypeLeftMouseDragged,q);
    checkOpacity(ball,0.85);
    event(NSEventTypeLeftMouseUp,q);
    checkOpacity(ball,0.45);
    assert(jkPanel.visible && !presses && fabs(NSMidY(jkPanel.frame)-q.y)<1);
    assert(ball.fraction==[NSUserDefaults.standardUserDefaults doubleForKey:@"BallHeight"]);
    event(NSEventTypeLeftMouseDown,q);
    event(NSEventTypeLeftMouseUp,q);
    assert(presses==1 && !jkPanel.visible);
    assert(front==NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier);
    for(NSValue *v in @[[NSValue valueWithRect:NSMakeRect(0,0,1216,684)],[NSValue valueWithRect:NSMakeRect(0,35,684,1150)]]){
        NSRect r=v.rectValue;
        for(NSNumber *f in @[@-1,@0.55,@2]){
            NSPoint pos=jkOrigin(r,f.doubleValue);
            assert(pos.y>=NSMinY(r)+58 && pos.y+jkSide<NSMaxY(r));
            assert(pos.x+jkSide==NSMaxX(r)-jkInset);
        }
    }
    [NSUserDefaults.standardUserDefaults removeObjectForKey:@"BallHeight"];
    puts("launcher drag, tap, focus, landscape and portrait layout passed");
}}

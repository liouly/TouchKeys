#import "Launcher.h"
#include <assert.h>
static NSBitmapImageRep *checkOpacity(JKLauncher *ball, CGFloat expected){
    NSBitmapImageRep *bitmap=[ball bitmapImageRepForCachingDisplayInRect:ball.bounds];
    [ball cacheDisplayInRect:ball.bounds toBitmapImageRep:bitmap];
    NSColor *center=[bitmap colorAtX:bitmap.pixelsWide/2 y:bitmap.pixelsHigh/2];
    assert(center && fabs(center.alphaComponent*ball.window.alphaValue-expected)<0.01);
    return bitmap;
}
static void event(NSEventType type, NSPoint point){
    NSEvent *ev=[NSEvent mouseEventWithType:type location:[jkPanel convertPointFromScreen:point]
        modifierFlags:0 timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:jkPanel.windowNumber
        context:nil eventNumber:1 clickCount:1 pressure:1];
    [jkPanel sendEvent:ev];
}
static void waitForBall(double seconds){
    [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:seconds]];
}
static NSPoint center(void){
    return NSMakePoint(NSMidX(jkPanel.frame),NSMidY(jkPanel.frame));
}
static void tap(void){
    NSPoint point=center();
    event(NSEventTypeLeftMouseDown,point);
    event(NSEventTypeLeftMouseUp,point);
}
int main(void){@autoreleasepool{
    [NSApplication sharedApplication];
    [NSApp setActivationPolicy:NSApplicationActivationPolicyProhibited];
    NSUserDefaults *defaults=NSUserDefaults.standardUserDefaults;
    for(NSString *key in @[@"BallPosition",@"BallEdge"])[defaults removeObjectForKey:key];
    [defaults registerDefaults:@{@"BallHeight":@0.55}];
    __block int presses=0;
    jkCreateLauncher(^{presses++;jkDisplayLauncher(NO);});
    JKLauncher *ball=(JKLauncher *)jkPanel.contentView;
    pid_t front=NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier;
    jkDisplayLauncher(YES);
    assert(jkPanel.visible && !jkPanel.canBecomeKeyWindow && !jkPanel.canBecomeMainWindow);
    assert(jkPanel.collectionBehavior & NSWindowCollectionBehaviorCanJoinAllSpaces);
    NSBitmapImageRep *bitmap=checkOpacity(ball,1);
    NSColor *gray=[bitmap colorAtX:bitmap.pixelsWide/2 y:bitmap.pixelsHigh/8];
    assert(fabs(gray.redComponent-0.5)<0.03 && fabs(gray.redComponent-gray.greenComponent)<0.01 &&
           fabs(gray.redComponent-gray.blueComponent)<0.01);
    [[bitmap representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:@"work/ball.png" atomically:YES];
    NSRect screen=NSScreen.screens.firstObject.visibleFrame;
    assert(fabs(NSMaxY(screen)-jkSide-jkInset-0.55*(NSHeight(screen)-jkSide-2*jkInset-58)-NSMinY(jkPanel.frame))<1);
    NSPoint p=center();
    NSPoint q=NSMakePoint(p.x,p.y+86);
    event(NSEventTypeLeftMouseDown,p);
    checkOpacity(ball,0.85);
    event(NSEventTypeLeftMouseDragged,q);
    checkOpacity(ball,0.85);
    event(NSEventTypeLeftMouseUp,q);
    checkOpacity(ball,1);
    assert(jkPanel.visible && !presses && fabs(NSMidY(jkPanel.frame)-q.y)<1);
    assert(ball.fraction==[defaults doubleForKey:@"BallPosition"]);
    NSRect travel=jkTravel(screen);
    for(JKBallEdge e=JKRight;e<=JKBottom;e++){
        NSPoint end=jkOrigin(screen,e,0.4,NO);
        NSPoint point=NSMakePoint(end.x+26,end.y+26);
        if(e<=JKLeft)point.x+=e==JKLeft?30:-30;
        else point.y+=e==JKBottom?30:-30;
        event(NSEventTypeLeftMouseDown,center());
        event(NSEventTypeLeftMouseDragged,point);
        assert(hypot(center().x-point.x,center().y-point.y)<1);
        if(e==JKLeft){waitForBall(3.35);assert(NSWidth(jkPanel.frame)==jkSide);}
        event(NSEventTypeLeftMouseUp,point);
        waitForBall(0.35);
        assert(ball.edge==e && NSEqualPoints(jkPanel.frame.origin,end));
        assert(fabs(ball.fraction-jkFraction(travel,e,end))<0.001);
        JKLauncher *restored=[[JKLauncher alloc]initWithFrame:ball.bounds];
        assert(restored.edge==e && restored.fraction==ball.fraction);
        waitForBall(2.35);
        assert(NSEqualSizes(jkPanel.frame.size,NSMakeSize(jkSide,jkSide)));
        waitForBall(0.75);
        NSPoint hidden=jkOrigin(screen,e,ball.fraction,YES);
        assert(NSEqualRects(jkPanel.frame,NSIntersectionRect(screen,NSMakeRect(hidden.x,hidden.y,jkSide,jkSide))));
        assert(MIN(NSWidth(jkPanel.frame),NSHeight(jkPanel.frame))==jkPeek);
        checkOpacity(ball,0.5);
        [NSNotificationCenter.defaultCenter postNotificationName:NSApplicationDidChangeScreenParametersNotification object:NSApp];
        assert(MIN(NSWidth(jkPanel.frame),NSHeight(jkPanel.frame))==jkPeek);
        checkOpacity(ball,0.5);
        NSPoint sliver=center();
        event(NSEventTypeLeftMouseDown,sliver);
        waitForBall(0.35);
        event(NSEventTypeLeftMouseUp,sliver);
        assert(!presses && NSEqualPoints(jkPanel.frame.origin,end) && NSWidth(jkPanel.frame)==jkSide);
        checkOpacity(ball,1);
        printf("Edge %ld passed\n",(long)e);
    }
    waitForBall(3.45);
    assert(NSHeight(jkPanel.frame)==jkPeek);
    NSPoint sliver=center();
    NSPoint drag=NSMakePoint(sliver.x+60,sliver.y+20);
    event(NSEventTypeLeftMouseDown,sliver);
    event(NSEventTypeLeftMouseDragged,drag);
    event(NSEventTypeLeftMouseUp,drag);
    waitForBall(0.35);
    assert(!presses && ball.edge==JKBottom && fabs(center().x-drag.x)<1);
    tap();
    assert(presses==1 && !jkPanel.visible);
    assert(front==NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier);
    for(NSValue *v in @[[NSValue valueWithRect:NSMakeRect(0,0,1216,684)],[NSValue valueWithRect:NSMakeRect(0,35,684,1150)]]){
        NSRect r=v.rectValue;
        for(NSNumber *f in @[@-1,@0.55,@2]){
            for(JKBallEdge e=JKRight;e<=JKBottom;e++){
                NSPoint pos=jkOrigin(r,e,f.doubleValue,NO);
                assert(NSContainsRect(r,NSMakeRect(pos.x,pos.y,jkSide,jkSide)));
                NSPoint hidden=jkOrigin(r,e,f.doubleValue,YES);
                NSRect hit=NSIntersectionRect(r,NSMakeRect(hidden.x,hidden.y,jkSide,jkSide));
                assert(MIN(NSWidth(hit),NSHeight(hit))==jkPeek);
            }
        }
    }
    for(NSString *key in @[@"BallPosition",@"BallEdge"])[defaults removeObjectForKey:key];
    puts("launcher drag, tap, focus, landscape and portrait layout passed");
}}

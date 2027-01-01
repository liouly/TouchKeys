#pragma once
#import <AppKit/AppKit.h>

static const CGFloat jkSide=52, jkInset=10;

// A small-size version of the speech bubble in packaging/TouchKeys.svg.
// The key cutouts let the menu bar tint the entire mark as a template.
static NSBezierPath *jkKeyboardShape(void){
    NSBezierPath *shape=[NSBezierPath bezierPath];
    [shape moveToPoint:NSMakePoint(6,17)];
    [shape lineToPoint:NSMakePoint(14,17)];
    [shape curveToPoint:NSMakePoint(20,11.5) controlPoint1:NSMakePoint(18,17) controlPoint2:NSMakePoint(20,15.5)];
    [shape lineToPoint:NSMakePoint(20,9)];
    [shape curveToPoint:NSMakePoint(14,3.5) controlPoint1:NSMakePoint(20,5) controlPoint2:NSMakePoint(18,3.5)];
    [shape lineToPoint:NSMakePoint(10,3.5)];
    [shape lineToPoint:NSMakePoint(5.7,0.45)];
    [shape curveToPoint:NSMakePoint(4.65,1.2) controlPoint1:NSMakePoint(4.9,-0.1) controlPoint2:NSMakePoint(4.3,0.15)];
    [shape lineToPoint:NSMakePoint(5.5,3.5)];
    [shape curveToPoint:NSMakePoint(0,9) controlPoint1:NSMakePoint(1.8,3.5) controlPoint2:NSMakePoint(0,5)];
    [shape lineToPoint:NSMakePoint(0,11.5)];
    [shape curveToPoint:NSMakePoint(6,17) controlPoint1:NSMakePoint(0,15.5) controlPoint2:NSMakePoint(2,17)];
    [shape closePath];
    for(int row=0;row<2;row++)for(int col=0;col<5;col++)
        [shape appendBezierPathWithRoundedRect:NSMakeRect(3+3*col,12-3*row,2,2) xRadius:0.5 yRadius:0.5];
    [shape appendBezierPathWithRoundedRect:NSMakeRect(6,6,8,2) xRadius:0.6 yRadius:0.6];
    shape.windingRule=NSWindingRuleEvenOdd;
    return shape;
}

static NSImage *jkKeyboardMark(void){
    NSImage *mark=[NSImage imageWithSize:NSMakeSize(20,18) flipped:NO drawingHandler:^BOOL(NSRect bounds){
        [NSColor.blackColor setFill];
        [jkKeyboardShape() fill];
        return YES;
    }];
    mark.template=YES;
    mark.accessibilityDescription=@"TouchKeys";
    return mark;
}

static NSImage *jkLauncherImage(void){
    return [NSImage imageWithSize:NSMakeSize(jkSide,jkSide) flipped:NO drawingHandler:^BOOL(NSRect bounds){
        NSBezierPath *circle=[NSBezierPath bezierPathWithOvalInRect:NSInsetRect(bounds,1,1)];
        NSGradient *sea=[[NSGradient alloc] initWithColors:@[
            [NSColor colorWithSRGBRed:0.35 green:0.97 blue:0.84 alpha:1],
            [NSColor colorWithSRGBRed:0.024 green:0.77 blue:0.74 alpha:1],
            [NSColor colorWithSRGBRed:0 green:0.525 blue:0.68 alpha:1]]];
        [sea drawInBezierPath:circle angle:-76];
        [[NSColor colorWithWhite:1 alpha:0.58] setStroke];
        circle.lineWidth=0.8;
        [circle stroke];
        NSBezierPath *bubble=jkKeyboardShape();
        NSAffineTransform *position=[NSAffineTransform transform];
        [position translateXBy:8 yBy:8];
        [position scaleBy:1.8];
        [bubble transformUsingAffineTransform:position];
        [[NSColor colorWithSRGBRed:0 green:0.36 blue:0.52 alpha:0.38] setFill];
        [bubble fill];
        NSAffineTransform *lift=[NSAffineTransform transform];
        [lift translateXBy:0 yBy:1];
        [bubble transformUsingAffineTransform:lift];
        [NSColor.whiteColor setFill];
        [bubble fill];
        return YES;
    }];
}
static CGFloat jkTravel(NSRect screen){
    // Leave the bottom corner to the original keyboard.
    return MAX(0,NSHeight(screen)-jkSide-2*jkInset-58);
}
static NSPoint jkOrigin(NSRect screen,CGFloat fraction){
    return NSMakePoint(round(NSMaxX(screen)-jkSide-jkInset),
        round(NSMaxY(screen)-jkSide-jkInset-jkTravel(screen)*MIN(1,MAX(0,fraction))));
}

@interface JKLauncherPanel : NSPanel
@end
@implementation JKLauncherPanel
- (BOOL)canBecomeKeyWindow {return NO;}
- (BOOL)canBecomeMainWindow {return NO;}
@end

@interface JKLauncher : NSView
@property(copy) dispatch_block_t launch;
@property CGFloat fraction;
- (void)place;
@end
@implementation JKLauncher {
    NSPoint start;
    CGFloat initialY;
    BOOL down, dragged;
    NSImage *symbol;
}
- (instancetype)initWithFrame:(NSRect)frame {
    if((self=[super initWithFrame:frame])){
        symbol=jkLauncherImage();
        self.toolTip=@"轻点显示 TouchKeys，拖动调整高度";
        self.accessibilityElement=YES;
        self.accessibilityRole=NSAccessibilityButtonRole;
        self.accessibilityLabel=@"显示 TouchKeys 键盘";
        _fraction=[NSUserDefaults.standardUserDefaults doubleForKey:@"BallHeight"];
    }
    return self;
}
- (void)place {
    NSScreen *screen=NSScreen.screens.firstObject;
    if(screen)[self.window setFrameOrigin:jkOrigin(screen.visibleFrame,_fraction)];
}
- (BOOL)acceptsFirstMouse:(NSEvent *)event {return YES;}
- (BOOL)needsPanelToBecomeKey {return NO;}
- (BOOL)mouseDownCanMoveWindow {return NO;}
- (BOOL)accessibilityPerformPress {
    if(!self.window.visible || !self.launch)return NO;
    self.launch();
    return YES;
}
- (void)drawRect:(NSRect)dirty {
    [symbol drawInRect:down?NSInsetRect(self.bounds,2,2):self.bounds
              fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:down?0.85:0.45];
}
- (void)mouseDown:(NSEvent *)event {
    start=[self.window convertPointToScreen:event.locationInWindow];
    initialY=NSMinY(self.window.frame);
    down=YES;dragged=NO;self.needsDisplay=YES;
}
- (void)mouseDragged:(NSEvent *)event {
    if(!down)return;
    NSPoint p=[self.window convertPointToScreen:event.locationInWindow];
    if(!dragged && hypot(p.x-start.x,p.y-start.y)<7)return;
    dragged=YES;
    NSRect screen=NSScreen.screens.firstObject.visibleFrame;
    CGFloat y=initialY+p.y-start.y;
    _fraction=MIN(1,MAX(0,(NSMaxY(screen)-jkInset-jkSide-y)/MAX(1,jkTravel(screen))));
    [self place];
}
- (void)mouseUp:(NSEvent *)event {
    if(!down)return;
    [self mouseDragged:event];
    down=NO;self.needsDisplay=YES;
    if(dragged)[NSUserDefaults.standardUserDefaults setDouble:_fraction forKey:@"BallHeight"];
    else [self accessibilityPerformPress];
}
@end

static JKLauncherPanel *jkPanel;
static void jkDisplayLauncher(BOOL show){
    if(!show){
        if(jkPanel.visible)[jkPanel orderOut:nil];
        return;
    }
    if(jkPanel.visible)return;
    [(JKLauncher *)jkPanel.contentView place];
    [jkPanel orderFrontRegardless];
}
static void jkCreateLauncher(dispatch_block_t launch){
    NSRect rect=NSMakeRect(0,0,jkSide,jkSide);
    jkPanel=[[JKLauncherPanel alloc] initWithContentRect:rect
        styleMask:NSWindowStyleMaskBorderless|NSWindowStyleMaskNonactivatingPanel
        backing:NSBackingStoreBuffered defer:NO];
    jkPanel.level=CGWindowLevelForKey(kCGAssistiveTechHighWindowLevelKey)-1;
    jkPanel.collectionBehavior=NSWindowCollectionBehaviorCanJoinAllSpaces|NSWindowCollectionBehaviorStationary|
        NSWindowCollectionBehaviorFullScreenAuxiliary|NSWindowCollectionBehaviorIgnoresCycle;
    jkPanel.opaque=NO;
    jkPanel.backgroundColor=NSColor.clearColor;
    jkPanel.hasShadow=YES;
    jkPanel.hidesOnDeactivate=NO;
    jkPanel.releasedWhenClosed=NO;
    jkPanel.ignoresMouseEvents=NO;
    jkPanel.animationBehavior=NSWindowAnimationBehaviorNone;
    JKLauncher *view=[[JKLauncher alloc]initWithFrame:rect];
    view.launch=launch;
    jkPanel.contentView=view;
    [NSNotificationCenter.defaultCenter addObserverForName:NSApplicationDidChangeScreenParametersNotification
        object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note){[view place];}];
}

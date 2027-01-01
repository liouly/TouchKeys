#pragma once
#import <AppKit/AppKit.h>

static const CGFloat jkSide=52, jkInset=10;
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
        symbol=[NSImage imageWithSystemSymbolName:@"keyboard" accessibilityDescription:nil];
        NSImageSymbolConfiguration *size=[NSImageSymbolConfiguration configurationWithPointSize:21 weight:NSFontWeightMedium];
        symbol=[symbol imageWithSymbolConfiguration:[size configurationByApplyingConfiguration:
            [NSImageSymbolConfiguration configurationWithHierarchicalColor:NSColor.whiteColor]]];
        self.toolTip=@"轻点显示 JuniorKeys，拖动调整高度";
        self.accessibilityElement=YES;
        self.accessibilityRole=NSAccessibilityButtonRole;
        self.accessibilityLabel=@"显示 JuniorKeys 键盘";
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
    NSBezierPath *circle=[NSBezierPath bezierPathWithOvalInRect:NSInsetRect(self.bounds,down?3:1,down?3:1)];
    [(down?NSColor.systemBlueColor:[NSColor colorWithWhite:0.12 alpha:0.79]) setFill];
    [circle fill];
    [[NSColor colorWithWhite:1 alpha:0.48] setStroke];
    circle.lineWidth=1;
    [circle stroke];
    NSSize s=symbol.size;
    [symbol drawAtPoint:NSMakePoint(round((jkSide-s.width)/2),round((jkSide-s.height)/2))
               fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:1];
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

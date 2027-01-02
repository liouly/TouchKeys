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
    mark.accessibilityDescription=@"指间键盘";
    return mark;
}

static NSImage *jkLauncherImage(void){
    return [NSImage imageWithSize:NSMakeSize(jkSide,jkSide) flipped:NO drawingHandler:^BOOL(NSRect bounds){
        NSBezierPath *circle=[NSBezierPath bezierPathWithOvalInRect:NSInsetRect(bounds,1,1)];
        [[NSColor colorWithSRGBRed:0.5 green:0.5 blue:0.5 alpha:1] setFill];
        [circle fill];
        [[NSColor colorWithWhite:1 alpha:0.24] setStroke];
        circle.lineWidth=1;
        [circle stroke];
        NSBezierPath *bubble=jkKeyboardShape();
        NSAffineTransform *position=[NSAffineTransform transform];
        [position translateXBy:8 yBy:9];
        [position scaleBy:1.8];
        [bubble transformUsingAffineTransform:position];
        [[NSColor colorWithWhite:1 alpha:0.86] setFill];
        [bubble fill];
        return YES;
    }];
}
typedef NS_ENUM(NSInteger, JKBallEdge){ JKRight, JKLeft, JKTop, JKBottom };
static const CGFloat jkPeek=11, jkPeekOpacity=0.5;
static NSRect jkTravel(NSRect screen){
    NSRect r=NSInsetRect(screen,jkInset,jkInset);
    r.size.width=MAX(0,r.size.width-jkSide);
    r.size.height=MAX(0,r.size.height-jkSide);
    return r;
}
static NSPoint jkClampOrigin(NSRect r,NSPoint p){
    return NSMakePoint(round(MIN(NSMaxX(r),MAX(NSMinX(r),p.x))),
                       round(MIN(NSMaxY(r),MAX(NSMinY(r),p.y))));
}
static JKBallEdge jkNearestEdge(NSRect r,NSPoint p,JKBallEdge previous){
    CGFloat distance[]={NSMaxX(r)-p.x,p.x-NSMinX(r),NSMaxY(r)-p.y,p.y-NSMinY(r)};
    JKBallEdge best=previous;
    for(JKBallEdge edge=JKRight;edge<=JKBottom;edge++)
        if(distance[edge]<distance[best])best=edge;
    return best;
}
static CGFloat jkFraction(NSRect r,JKBallEdge edge,NSPoint p){
    CGFloat t=edge<=JKLeft ? (NSMaxY(r)-p.y)/MAX(1,r.size.height) : (p.x-NSMinX(r))/MAX(1,r.size.width);
    return MIN(1,MAX(0,t));
}
static NSPoint jkOrigin(NSRect screen,JKBallEdge edge,CGFloat fraction,BOOL tucked){
    NSRect r=jkTravel(screen);
    CGFloat t=MIN(1,MAX(0,fraction)), shift=tucked ? jkInset+jkSide-jkPeek : 0;
    CGFloat x=NSMinX(r)+t*r.size.width, y=NSMaxY(r)-t*r.size.height;
    switch(edge){
        case JKRight:x=NSMaxX(r)+shift;break;
        case JKLeft:x=NSMinX(r)-shift;break;
        case JKTop:y=NSMaxY(r)+shift;break;
        case JKBottom:y=NSMinY(r)-shift;break;
    }
    return NSMakePoint(round(x),round(y));
}

@interface JKLauncherPanel : NSPanel
@end
@implementation JKLauncherPanel
- (BOOL)canBecomeKeyWindow {return NO;}
- (BOOL)canBecomeMainWindow {return NO;}
@end

@interface JKLauncher : NSView
@property(copy) dispatch_block_t launch;
@property(copy) dispatch_block_t didRelease;
@property CGFloat fraction;
@property JKBallEdge edge;
- (void)place;
- (void)stop;
@end
@implementation JKLauncher {
    NSPoint start,initial,origin;
    NSRect screen,iconRect;
    BOOL down,dragged,tucked,waking;
    NSTimer *idle,*slide;
    NSImage *symbol;
}
- (void)setTucked:(BOOL)hide {
    tucked=hide;
    self.accessibilityLabel=hide?@"展开指间键盘悬浮球":@"显示指间键盘";
    self.toolTip=hide?@"轻点展开悬浮球":@"轻点显示键盘，拖动吸附到屏幕边缘";
}
- (instancetype)initWithFrame:(NSRect)frame {
    if((self=[super initWithFrame:frame])){
        symbol=jkLauncherImage();
        self.accessibilityElement=YES;
        self.accessibilityRole=NSAccessibilityButtonRole;
        [self setTucked:NO];
        NSUserDefaults *store=NSUserDefaults.standardUserDefaults;
        NSInteger edge=[store integerForKey:@"BallEdge"];
        _edge=edge>=JKRight && edge<=JKBottom ? edge : JKRight;
        _fraction=[store doubleForKey:@"BallPosition"];
        if(![store objectForKey:@"BallPosition"]){
            // Legacy right-edge positioning left an extra 58 points free at the bottom.
            CGFloat height=jkTravel(NSScreen.screens.firstObject.visibleFrame).size.height;
            _fraction=[store doubleForKey:@"BallHeight"]*MAX(0,height-58)/MAX(1,height);
        }
    }
    return self;
}
- (void)stop {
    [idle invalidate];idle=nil;
    [slide invalidate];slide=nil;
    down=dragged=waking=NO;
}
- (void)moveTo:(NSPoint)p {
    // Clip the panel itself so the hidden part cannot intercept touches on another display or the Dock.
    origin=p;
    NSRect full=NSMakeRect(p.x,p.y,jkSide,jkSide);
    NSRect visible=NSIntersectionRect(screen,full);
    // Fade with the clipped distance, including when a tap reverses the slide.
    CGFloat clipped=jkSide-MIN(NSWidth(visible),NSHeight(visible));
    self.window.alphaValue=1-(1-jkPeekOpacity)*MIN(1,clipped/(jkSide-jkPeek));
    iconRect=NSOffsetRect(full,-NSMinX(visible),-NSMinY(visible));
    [self.window setFrame:visible display:NO];
    self.needsDisplay=YES;
}
- (void)slideToEdge:(BOOL)hide {
    [slide invalidate];slide=nil;
    [self setTucked:hide];
    NSPoint from=origin,to=jkOrigin(screen,_edge,_fraction,hide);
    if(NSEqualPoints(from,to) || NSWorkspace.sharedWorkspace.accessibilityDisplayShouldReduceMotion){
        [self moveTo:to];
        return;
    }
    NSTimeInterval began=NSProcessInfo.processInfo.systemUptime;
    slide=[NSTimer timerWithTimeInterval:1.0/60 repeats:YES block:^(NSTimer *timer){
        CGFloat t=MIN(1,(NSProcessInfo.processInfo.systemUptime-began)/0.22);
        CGFloat progress=1-(1-t)*(1-t)*(1-t);
        [self moveTo:NSMakePoint(round(from.x+progress*(to.x-from.x)),round(from.y+progress*(to.y-from.y)))];
        if(t>=1){[timer invalidate];self->slide=nil;}
    }];
    [NSRunLoop.mainRunLoop addTimer:slide forMode:NSRunLoopCommonModes];
}
- (void)scheduleHide {
    [idle invalidate];
    idle=[NSTimer timerWithTimeInterval:3 repeats:NO block:^(NSTimer *timer){
        self->idle=nil;
        if(self.window.visible && !self->down)[self slideToEdge:YES];
    }];
    [NSRunLoop.mainRunLoop addTimer:idle forMode:NSRunLoopCommonModes];
}
- (void)place {
    NSScreen *display=NSScreen.screens.firstObject;
    if(!display)return;
    [self stop];
    screen=display.visibleFrame;
    [self moveTo:jkOrigin(screen,_edge,_fraction,tucked)];
    if(!tucked)[self scheduleHide];
}
- (void)showBall {
    [self setTucked:NO];
    [self place];
}
- (BOOL)acceptsFirstMouse:(NSEvent *)event {return YES;}
- (BOOL)needsPanelToBecomeKey {return NO;}
- (BOOL)mouseDownCanMoveWindow {return NO;}
- (BOOL)accessibilityPerformPress {
    if(!self.window.visible || !self.launch)return NO;
    if(tucked){[self slideToEdge:NO];[self scheduleHide];return YES;}
    self.launch();
    return YES;
}
- (void)drawRect:(NSRect)dirty {
    [symbol drawInRect:down?NSInsetRect(iconRect,2,2):iconRect
              fromRect:NSZeroRect operation:NSCompositingOperationSourceOver fraction:down?0.85:1];
}
- (void)mouseDown:(NSEvent *)event {
    start=[self.window convertPointToScreen:event.locationInWindow];
    [self stop];
    down=YES;waking=tucked;
    initial=waking?jkOrigin(screen,_edge,_fraction,NO):origin;
    if(waking)[self slideToEdge:NO];
    self.needsDisplay=YES;
}
- (void)mouseDragged:(NSEvent *)event {
    if(!down)return;
    NSPoint p=[self.window convertPointToScreen:event.locationInWindow];
    if(!dragged && hypot(p.x-start.x,p.y-start.y)<7)return;
    if(!dragged){[slide invalidate];slide=nil;dragged=YES;}
    NSPoint next=NSMakePoint(initial.x+p.x-start.x,initial.y+p.y-start.y);
    [self moveTo:jkClampOrigin(jkTravel(screen),next)];
}
- (void)mouseUp:(NSEvent *)event {
    if(!down)return;
    if(self.didRelease)self.didRelease();
    [self mouseDragged:event];
    down=NO;self.needsDisplay=YES;
    if(dragged){
        NSRect r=jkTravel(screen);
        _edge=jkNearestEdge(r,origin,_edge);
        _fraction=jkFraction(r,_edge,origin);
        NSUserDefaults *store=NSUserDefaults.standardUserDefaults;
        [store setInteger:_edge forKey:@"BallEdge"];
        [store setDouble:_fraction forKey:@"BallPosition"];
        [self slideToEdge:NO];
    }else if(!waking){[self accessibilityPerformPress];return;}
    [self scheduleHide];
}
@end

static JKLauncherPanel *jkPanel;
static void jkDisplayLauncher(BOOL show){
    if(!show){
        [(JKLauncher *)jkPanel.contentView stop];
        if(jkPanel.visible)[jkPanel orderOut:nil];
        return;
    }
    if(jkPanel.visible)return;
    [(JKLauncher *)jkPanel.contentView showBall];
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
        object:nil queue:NSOperationQueue.mainQueue usingBlock:^(NSNotification *note){if(jkPanel.visible)[view place];}];
}

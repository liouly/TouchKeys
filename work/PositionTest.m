#import "osk/BaldurKeys.m"
#define main juniorMain
#import "osk/Junior.m"
#undef main
#include <assert.h>

@interface LayoutPinyin : BaldurPinyin
@end
@implementation LayoutPinyin
- (BOOL)usable { return YES; }
- (BOOL)busy { return NO; }
@end

static bool unlocked(void){return false;}
static NSRect display(bool all){return NSMakeRect(0,0,1366,all?900:870);}

int main(void){@autoreleasepool{
    [NSApplication sharedApplication];
    [NSApp setActivationPolicy:NSApplicationActivationPolicyProhibited];
    NSString *suite=NSUUID.UUID.UUIDString;
    gStore=[[NSUserDefaults alloc] initWithSuiteName:suite];
    gSystem.locked=unlocked;
    gSystem.screen=display;
    gSystem.secret=unlocked;
    gPinyin=[LayoutPinyin new];
    gFloating=gChinese=gNine=true;
    gScale[Nine]=0.786415;
    gScale[Floating]=0.84;
    [gStore setObject:@[@0.969586,@0.325754] forKey:@"NinePlace"];
    [gStore setObject:@[@0.5,@0.11] forKey:@"FloatPlace"];
    makePanel();
    gShown=true;
    gWay=InWindow;
    place();
    NSRect original=gPanel.frame;
    assert(NSMidX(original)>1000);
    gHasField=true;
    gField=CGPointMake(NSMidX(original),fromTop(NSMidY(original)));
    for(int i=0;i<10;i++){
        baldurKeysLayout(i%2==0,false);
        NSRect wide=gPanel.frame;
        assert(wide.size.width>original.size.width && NSMinY(wide)==NSMinY(original));
        assert(NSMaxX(wide)==NSMaxX(display(true)));
        baldurKeysLayout(true,true);
        assert(NSEqualRects(gPanel.frame,original));
    }
    gHasField=false;
    for(int x=0;x<850;x+=67){
        [gPanel setFrameOrigin:NSMakePoint(x,150)];
        keep();
        NSRect from=gPanel.frame;
        baldurKeysLayout(true,false);
        NSRect to=gPanel.frame;
        double left=MAX(0,MIN(NSMidX(from)-NSWidth(to)/2,1366-NSWidth(to)));
        assert(fabs(NSMinX(to)-left)<=0.5 && NSMinY(to)==150);
        baldurKeysLayout(true,true);
        assert(NSEqualRects(from,gPanel.frame));
    }
    baldurKeysLayout(true,false);
    [gPanel setFrameOrigin:NSMakePoint(255,201)];
    keep();
    NSRect moved=gPanel.frame;
    baldurKeysLayout(true,true);
    assert(fabs(NSMidX(gPanel.frame)-NSMidX(moved))<=0.5 && NSMinY(gPanel.frame)==201);
    baldurKeysLayout(true,false);
    assert(NSEqualRects(moved,gPanel.frame));
    baldurKeysFloat(false);
    assert(!gBoard.block && NSMinY(gPanel.frame)==0);
    [gStore removePersistentDomainForName:suite];
    puts("Position tests passed");
}}

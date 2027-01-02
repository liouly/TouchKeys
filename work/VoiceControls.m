#import "osk/BaldurKeys.m"
#define main juniorMain
#import "osk/Junior.m"
#undef main
#include <assert.h>
@interface TestWindow : NSWindow
@end
static void testTouch(void){
    OskContact points[OskSlots];
    unsigned mask=0;
    uint8_t report[61]={1};
    report[43]=5;report[45]=255;report[46]=127;
    assert(!voiceContacts(points,report,48));
    assert(voiceContacts(points,report,49));
    assert(points[7].x==1 && !points[8].down && !points[9].down);
    assert(voiceLanding(points,&mask)==7);
    report[45]=report[46]=0;
    assert(voiceContacts(points,report,49) && voiceLanding(points,&mask)<0);
    report[1]=5;
    assert(voiceContacts(points,report,49) && voiceLanding(points,&mask)<0);
    report[1]=report[43]=0;
    assert(voiceContacts(points,report,49) && voiceLanding(points,&mask)<0 && !mask);
    report[55]=5;
    assert(voiceContacts(points,report,61) && voiceLanding(points,&mask)==9);
    report[55]=8;
    assert(voiceContacts(points,report,61) && points[9].taken && voiceLanding(points,&mask)<0);
    report[0]=2;
    assert(!voiceContacts(points,report,49));
    report[0]=1;
    for(int i=0;i<3;i++){
        voiceSlot=7;voiceDown=1<<7;
        gContact[7].role=RoleVoice;
        speechSet(JKPermission,@"");
        report[43]=i==1?8:0;
        if(i==2)voiceDisconnected(NULL,0,NULL,NULL);
        else voiceReport(NULL,0,NULL,kIOHIDReportTypeInput,1,report,49);
        assert(voiceSlot<0 && !speech && gContact[7].role==RoleNone);
        assert(voiceMouseUntil>NSProcessInfo.processInfo.systemUptime);
    }
}
@implementation TestWindow
- (BOOL)isVisible{return YES;}
- (void)makeKeyAndOrderFront:(id)sender{}
@end
static void testVoiceFrames(void){
    JKInput *q=calloc(1,sizeof *q);
    q->written=q->read=UINT32_MAX-30;
    NSMutableData *captured=[NSMutableData data],*source=[NSMutableData data];
    for(int i=0;i<1300;i++){
        float chunk[512];
        for(int j=0;j<512;j++)chunk[j]=i*512+j;
        unsigned frames=i==1299 ? 7:512;
        [source appendBytes:chunk length:frames*sizeof(float)];
        receiveFrames(q,chunk,frames);
        if(i%5==0)assert(drainFrames(q,captured));
    }
    assert(drainFrames(q,captured));
    assert(!drainFrames(q,captured) && !q->overflow);
    assert([captured isEqual:source]);
    receiveFrames(q,source.bytes,JKCapacity);
    receiveFrames(q,source.bytes,1);
    assert(q->overflow);
    free(q);
    gShown=true;gSecret=true;prepareInput();
    assert(!preparedInput && !recorder);
    gShown=false;gSecret=false;
}
static void testPanelTouch(void){
    gSystem.click=NULL;
    gMods[0].on=true; // beginVoice must return before accessing the microphone.
    gWay=InWindow;gShown=true;
    gUnit=0.85;
    NSRect frame=NSMakeRect(120,105,ceil(gUnit*gBoard.width),ceil(gUnit*gBoard.height));
    gPanel=[[KeysPanel alloc] initWithContentRect:frame styleMask:NSWindowStyleMaskBorderless|NSWindowStyleMaskNonactivatingPanel backing:NSBackingStoreBuffered defer:NO];
    gView=[[KeysView alloc] initWithFrame:NSMakeRect(0,0,frame.size.width,frame.size.height)];
    gPanel.contentView=gView;
    gPanel.level=CGWindowLevelForKey(kCGAssistiveTechHighWindowLevelKey)-1;
    [gPanel orderFrontRegardless];
    [gPanel display];
    [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.1]];
    NSRect mic=rect(osk_voice(&gBoard));
    NSPoint s=NSMakePoint(frame.origin.x+NSMidX(mic)*gUnit,NSMaxY(frame)-NSMidY(mic)*gUnit);
    NSRect screen=CGDisplayBounds(CGMainDisplayID());
    double x,y;
    osk_to_desktop(360-(int)CGDisplayRotation(CGMainDisplayID()),s.x/screen.size.width,fromTop(s.y)/screen.size.height,&x,&y);
    uint16_t u=round(x*OskScale),v=round(y*OskScale);
    uint8_t report[49]={1,5,0,u&255,u>>8,v&255,v>>8};
    voiceReport(NULL,0,NULL,kIOHIDReportTypeInput,1,report,49);
    assert(voiceSlot==0 && !recorder);
    NSEvent *e=[NSEvent mouseEventWithType:NSEventTypeRightMouseDown location:[gPanel convertPointFromScreen:s] modifierFlags:0 timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:gPanel.windowNumber context:nil eventNumber:0 clickCount:1 pressure:1];
    assert([gView voicePointer:e phase:0] && gContact[kMouse].role==RoleNone);
    report[1]=0;
    voiceReport(NULL,0,NULL,kIOHIDReportTypeInput,1,report,49);
    assert(voiceSlot<0 && [gView voicePointer:e phase:0] && gContact[kMouse].role==RoleNone);
    gMods[0].on=false;
    NSRect back=rect(keyOf(OskDelete)->r);
    NSPoint d=NSMakePoint(frame.origin.x+NSMidX(back)*gUnit,NSMaxY(frame)-NSMidY(back)*gUnit);
    osk_to_desktop(360-(int)CGDisplayRotation(CGMainDisplayID()),d.x/screen.size.width,fromTop(d.y)/screen.size.height,&x,&y);
    u=round(x*OskScale);v=round(y*OskScale);
    uint8_t del[49]={1,5,0,u&255,u>>8,v&255,v>>8};
    speechSet(JKReview,@"长按退格测试");
    voiceReport(NULL,0,NULL,kIOHIDReportTypeInput,1,del,49);
    assert(voiceSlot==0 && directDelete && gContact[0].timer);
    NSEvent *click=[NSEvent mouseEventWithType:NSEventTypeLeftMouseDown location:[gPanel convertPointFromScreen:d] modifierFlags:0 timestamp:NSProcessInfo.processInfo.systemUptime windowNumber:gPanel.windowNumber context:nil eventNumber:0 clickCount:1 pressure:1];
    assert([gView voicePointer:click phase:0] && gContact[kMouse].role==RoleNone);
    [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.55]];
    assert(speech==JKReview && speechText.length<=4);
    del[1]=0;
    voiceReport(NULL,0,NULL,kIOHIDReportTypeInput,1,del,49);
    assert(voiceSlot<0 && !gContact[0].timer && !directDelete);
    assert([gView voicePointer:click phase:0] && gContact[kMouse].role==RoleNone);
    NSString *remaining=speechText;
    [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.15]];
    assert([remaining isEqual:speechText]);
    del[1]=5;
    voiceReport(NULL,0,NULL,kIOHIDReportTypeInput,1,del,49);
    assert(gContact[0].timer);
    voiceDisconnected(NULL,0,NULL,NULL);
    assert(!gContact[0].timer && voiceSlot<0 && !directDelete);
    juniorCancelVoice();
    puts("Direct backspace, synthetic click suppression and disconnect passed");
    NSPanel *cover=[[NSPanel alloc] initWithContentRect:frame styleMask:NSWindowStyleMaskBorderless|NSWindowStyleMaskNonactivatingPanel backing:NSBackingStoreBuffered defer:NO];
    cover.level=gPanel.level+1;
    [cover orderFrontRegardless];
    [cover display];
    [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.1]];
    report[1]=5;
    voiceReport(NULL,0,NULL,kIOHIDReportTypeInput,1,report,49);
    assert(voiceSlot<0);
    [cover orderOut:nil];
    [gPanel orderOut:nil];
    gMods[0].on=false;
}
static void testVoiceMenu(void){
    assert(juniorVoiceEnabled());
    NSString *suite=NSUUID.UUID.UUIDString;
    gStore=[[NSUserDefaults alloc] initWithSuiteName:suite];
    gShown=false;
    gSecret=false;
    gMode=(OskMode){.chinese=true,.nine=true};
    osk_layout(&gBoard,gMode,520);
    gUnit=1;
    gView=[[KeysView alloc] initWithFrame:NSMakeRect(0,0,gBoard.width,gBoard.height)];
    gMenu=true;
    NSBitmapImageRep *img=[gView bitmapImageRepForCachingDisplayInRect:gView.bounds];
    [gView cacheDisplayInRect:gView.bounds toBitmapImageRep:img];
    [[img representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:@"work/voice-menu.png" atomically:YES];
    OskRect m=menuRect();
    assert(m.y>=0 && m.y+m.h<OskVoiceTop);
    for(int i=0;i<MenuRows;i++)assert(menuRowAt(m.x+15,m.y+(i+0.5)*MenuRowHeight)==i);
    landed(1,m.x+m.w-35,m.y+(MenuVoice+0.5)*MenuRowHeight,CGPointZero);
    assert(gContact[1].role==RoleMenu && gMenuRow==3);
    speechSet(JKReview,@"删除旧预览");
    preparedInput=[AVAudioEngine new];
    lifted(1,0,0,false);
    assert(!juniorVoiceEnabled() && !speech && !preparedInput && !gMenu);
    assert([gStore objectForKey:@"VoiceInputEnabled"] && ![gStore boolForKey:@"VoiceInputEnabled"]);
    gShown=true;
    prepareInput();beginVoice();
    assert(!voiceManager && !recorder && !preparedInput && !speech);
    for(int i=0;i<4;i++){
        OskMode mode={.chinese=i!=0,.nine=i==1,.floating=i<3,.hideVoice=true};
        osk_layout(&gBoard,mode,760);
        assert(gBoard.height==OskVoiceTop+(gBoard.block?OskGripRoom:0));
        if(gBoard.block)assert(osk_handle(&gBoard,gBoard.width/2,OskVoiceTop+10)==OskMoves);
        for(int j=0;j<gBoard.count;j++)assert(gBoard.key[j].r.y+gBoard.key[j].r.h<=OskVoiceTop);
    }
    gShown=false;
    Junior *delegate=[Junior new];
    [delegate toggleVoice:nil];
    assert(juniorVoiceEnabled() && [gStore boolForKey:@"VoiceInputEnabled"]);
    [gStore removePersistentDomainForName:suite];
    gStore=nil;
}
int main(void){@autoreleasepool{
    [NSApplication sharedApplication];
    [NSApp setActivationPolicy:NSApplicationActivationPolicyProhibited];
    testTouch();
    testVoiceFrames();
    for(int i=0;i<4;i++){
        osk_layout(&gBoard,(OskMode){.chinese=i!=0,.nine=i==1,.floating=i<=2},i==1?520:760);
        OskRect mic=osk_voice(&gBoard);
        assert(gBoard.count<=64 && mic.x+mic.w<=gBoard.width && mic.y+mic.h<=gBoard.height);
        assert(osk_key_at(&gBoard,mic.x+5,mic.y+5)<0);
        for(int j=gBoard.keys;j<gBoard.count;j++){
            OskRect r=gBoard.key[j].r;
            assert(osk_key_at(&gBoard,r.x+r.w/2,r.y+r.h/2)==j);
            if(j>gBoard.keys)assert(gBoard.key[j-1].r.x+gBoard.key[j-1].r.w<=r.x+0.001);
        }
        NSString *longLine=[@"长句预览与分页测试。" stringByPaddingToLength:130 withString:@"你好" startingAtIndex:0];
        speechSet(JKReview,longLine);
        assert([speechText isEqual:longLine]);
        revealDraft(0);
        selectDraft(draftLeft()+1,YES);
        selectDraft(draftLeft()+39,NO);
        assert(selection.length==2);
        replaceDraft(@"短");
        assert([speechText hasPrefix:@"短预览"]);
        if(i==1){
            gView=[[KeysView alloc] initWithFrame:NSMakeRect(0,0,gBoard.width,gBoard.height)];
            NSBitmapImageRep *img=[gView bitmapImageRepForCachingDisplayInRect:gView.bounds];
            [gView cacheDisplayInRect:gView.bounds toBitmapImageRep:img];
            [[img representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:@"work/jk-review.png" atomically:YES];
            speechSet(JKListening,@"录音中  0:03");
            [gView cacheDisplayInRect:gView.bounds toBitmapImageRep:img];
            [[img representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:@"work/jk-listening.png" atomically:YES];
            speechSet(JKReview,longLine);
        }
        revealDraft(speechText.length);
        assert(scrollX>0);
        juniorCancelVoice();
        assert(!speech && !speechText);
    }
    testPanelTouch();
    testVoiceMenu();
    trial=[[TestWindow alloc]initWithContentRect:NSMakeRect(0,0,400,100) styleMask:NSWindowStyleMaskTitled backing:NSBackingStoreBuffered defer:YES];
    pad=[[NSTextView alloc]initWithFrame:NSMakeRect(0,0,400,100)];
    [trial.contentView addSubview:pad];
    pad.string=@"前后";
    pad.selectedRange=NSMakeRange(1,0);
    assert(juniorInsertTrialVoice(@"今天天气不错。"));
    assert([pad.string isEqual:@"前今天天气不错。后"]);
    pad.editable=NO;
    assert(!juniorInsertTrialVoice(@"test"));
    gShown=true;gSecret=true;beginVoice();assert(!speech && !recorder);
    speechSet(JKListening,@"");
    target=-1;assert(!sameTarget());
    juniorCancelVoice();assert(!speech && !recorder && !samples);
    puts("Voice controls OK");
}}

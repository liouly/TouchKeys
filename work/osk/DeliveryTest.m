#import <AppKit/AppKit.h>
@interface NSPasteboard (VoiceTest)
+ (NSPasteboard *)testClipboard;
@end
@implementation NSPasteboard (VoiceTest)
+ (NSPasteboard *)testClipboard {
    static NSPasteboard *board;
    if(!board)board=[NSPasteboard pasteboardWithUniqueName];
    return board;
}
@end
#define generalPasteboard testClipboard
#import "BaldurKeys.m"
#undef generalPasteboard
// Stand in for a receiving app. Never send the test to the user's active window.
static NSTextView *receiver;
static BOOL allowed;
static int count, ups;
static int keyDowns[128];
static CGEventFlags lastFlags[128];
static void receive(CGEventTapLocation location,CGEventRef event) {
    count++;
    if(CGEventGetType(event)==kCGEventKeyUp){ups++;return;}
    if(CGEventGetType(event)!=kCGEventKeyDown)return;
    int code=(int)CGEventGetIntegerValueField(event,kCGKeyboardEventKeycode);
    if(code>=0 && code<128){keyDowns[code]++;lastFlags[code]=CGEventGetFlags(event);}
    UniChar buffer[64]; UniCharCount n=0;
    CGEventKeyboardGetUnicodeString(event,64,&n,buffer);
    if(n)[receiver insertText:[NSString stringWithCharacters:buffer length:n] replacementRange:NSMakeRange(NSNotFound,0)];
}
static bool mockTrusted;
static bool mockSecure;
static bool testSecureInput(void){return mockSecure;}
static int preflights;
static bool permission(void){preflights++;return allowed;}
#define AXIsProcessTrusted() mockTrusted
#define CGEventPost receive
#define CGPreflightPostEventAccess permission
#define main app_main
#import "Junior.m"
#undef main
static void pump(void){
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.25]];
}
static CGPoint panelPoint(double x,double y){
    return CGPointMake(x*gUnit,fromTop(0)+y*gUnit);
}
static void tapRect(NSRect r){
    CGPoint p=panelPoint(NSMidX(r),NSMidY(r));
    contact(0,p,true,false);
    contact(0,p,false,false);
}
static void snapshot(NSString *path){
    gView.frame=NSMakeRect(0,0,ceil(gBoard.width*gUnit),ceil(gBoard.height*gUnit));
    NSBitmapImageRep *img=[gView bitmapImageRepForCachingDisplayInRect:gView.bounds];
    [gView cacheDisplayInRect:gView.bounds toBitmapImageRep:img];
    [[img representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:path atomically:YES];
}
static void testBubbleKeys(void){
    int before=count;
    assert(NSMaxY(bubbleControl(BubbleClose))<NSMinY(bubbleRect()));
    assert(NSMaxY(bubbleControl(BubbleSwitch))<NSMinY(bubbleRect()));
    assert(!NSIntersectsRect(bubbleControl(BubbleReturn),speechButton()));
    for(int i=BubbleCopy;i<=BubbleReturn;i++){
        if(i==BubbleClose)continue;
        NSRect r=bubbleControl(i);
        assert(bubbleAt(NSMidX(r),NSMidY(r))==i && !hitsSpeechButton(NSMidX(r),NSMidY(r)));
    }
    speechSet(JKListening,@"录音中");
    tapRect(bubbleControl(BubbleDelete));
    tapRect(bubbleControl(BubbleReturn));
    speechSet(JKDecoding,@"识别中");
    tapRect(bubbleControl(BubblePaste));
    assert(speech==JKDecoding);
    speechSet(JKReview,@"甲👩‍💻乙");
    NSPasteboard *board=NSPasteboard.testClipboard;
    tapRect(bubbleControl(BubbleCopy));
    assert([[board stringForType:NSPasteboardTypeString] isEqual:speechText]);
    tapRect(bubbleControl(BubbleLeft));
    assert(selection.location==speechText.length-1 && bubbleCursor);
    tapRect(bubbleControl(BubbleDelete));
    assert([speechText isEqual:@"甲乙"]);
    tapRect(bubbleControl(BubbleRight));
    assert(selection.location==2);
    selection=NSMakeRange(0,1);
    tapRect(bubbleControl(BubbleCopy));
    assert([[board stringForType:NSPasteboardTypeString] isEqual:@"甲"]);
    selection=NSMakeRange(1,1);
    tapRect(bubbleControl(BubblePaste));
    assert([speechText isEqual:@"甲甲"]);
    [board releaseGlobally];
    speechSet(JKReview,[@"字" stringByPaddingToLength:90 withString:@"字" startingAtIndex:0]);
    selection=NSMakeRange(3,0);
    tapRect(bubbleControl(BubbleDown));
    assert(selection.location>20 && selection.location<30);
    tapRect(bubbleControl(BubbleUp));
    assert(selection.location==3);
    speechSet(JKReview,@"删");
    tapRect(bubbleControl(BubbleDelete));
    pump();
    assert(!speech && count==before);
    NSRect back=bubbleControl(BubbleDelete);
    CGPoint held=panelPoint(NSMidX(back),NSMidY(back));
    speechSet(JKReview,@"甲👩‍💻乙");
    contact(0,held,true,false);
    assert([speechText isEqual:@"甲👩‍💻"]);
    pump();
    assert([speechText isEqual:@"甲👩‍💻"]);
    pump();pump();
    assert(!speech && !gContact[0].timer && count==before);
    contact(0,held,false,false);
    speechSet(JKReview,@"甲乙丙");
    contact(0,held,true,false);
    contact(0,panelPoint(NSMinX(back)-5,NSMidY(back)),true,false);
    contact(0,held,true,false);
    pump();pump();
    contact(0,held,false,false);
    assert([speechText isEqual:@"甲乙"] && count==before);
    juniorCancelVoice();
    int sent=keyDowns[0x33];
    contact(0,held,true,false);
    pump();pump();pump();
    contact(0,held,false,false);
    int stopped=keyDowns[0x33];
    pump();
    assert(stopped>=sent+3 && stopped==keyDowns[0x33] && !gContact[0].timer);
    puts("Held toolbar delete, slide cancellation, release and draft boundary passed");
    receiver.string=@"";
    speechSet(JKReview,@"测试");
    memset(keyDowns,0,sizeof keyDowns);
    tapRect(bubbleControl(BubbleReturn));
    pump();
    assert(!speech && [receiver.string isEqual:@"测试"] && !keyDowns[0x24]);
    for(int i=BubbleCopy;i<=BubbleReturn;i++)if(i!=BubbleClose)tapRect(bubbleControl(i));
    pump();
    for(NSNumber *n in @[@8,@9,@0x7b,@0x7c,@0x7d,@0x7e,@0x33,@0x24]){
        int code=n.intValue;
        assert(keyDowns[code]==1);
        assert(!!(lastFlags[code]&kCGEventFlagMaskCommand)==(code==8 || code==9));
    }
    puts("Voice toolbar, clipboard, navigation, backspace and Return passed");
}
static void openLayoutMenu(void){
    const OskKey *key=keyOf(OskLayout);
    assert(key);
    tapRect(NSOffsetRect(rect(key->r),0,gMode.voiceEditing?OskEditorTop:0));
    assert(choosingKeyboard);
    assert(NSContainsRect(NSMakeRect(0,0,gBoard.width,gBoard.height),bubbleControl(BubbleSolo)));
}
static void testConfirmedLearning(void){
    NSUserDefaults *store=NSUserDefaults.standardUserDefaults;
    [store setVolatileDomain:@{modelPreference:@{@"enabled":@YES},memoryPreference:@{@"context":@YES,@"terms":@YES,@"learn":@YES}} forName:NSArgumentDomain];
    [store removeObjectForKey:vocabularyPreference];
    for(int i=0;i<2;i++){
        memoryField=@"testField";
        speechSet(JKReview,@"打开 Touch Kiss");
        selection=NSMakeRange(3,10);
        replaceDraft(@"TouchKeys");
        assert(!recentSpeech.count && ![store arrayForKey:vocabularyPreference].count);
        if(!i)juniorCancelVoice();else commitVoice();
    }
    pump();
    NSDictionary *refs=voiceReferences(target,@"testField",@"Touch Kiss");
    assert([refs[@"history"] isEqual:@[@"打开 TouchKeys"]]);
    assert([refs[@"terms"][0][@"to"] isEqual:@"TouchKeys"]);
    clearRecentSpeech();
    [store removeObjectForKey:vocabularyPreference];
    [store removeVolatileDomainForName:NSArgumentDomain];
    puts("Cancelled vs confirmed speech learning passed");
}
static void testVoiceOnly(void){
    gView=[[KeysView alloc] initWithFrame:NSMakeRect(0,0,OskSpeechWidth,OskSpeechHeight)];
    juniorSetVoiceOnly(true);
    assert(gMode.voiceOnly && !gBoard.count && gBoard.block);
    assert(kSize[SpeechPanel].usual==kSize[SpeechPanel].least);
    assert(gScale[SpeechPanel]==kSize[SpeechPanel].least);
    gUnit=1;
    testConfirmedLearning();
    testBubbleKeys();
    NSString *original=@"嗯明天下午三点我们在那个办公室见面，然后一起过一下项目进度。";
    NSString *answer=@"明天下午三点，我们在办公室见面，一起核对项目进度。";
    speechSet(JKReview,original);
    alternateDraft=original;
    speechText=answer;
    correctionLabel=@"看原文";
    selection=NSMakeRange(answer.length,0);
    snapshot(@"work/single-voice.png");
    tapRect(speechButton());
    assert(!gContact[0].timer && speech==JKReview && !recorder);
    tapRect(bubbleControl(BubbleVersion));
    assert([speechText isEqual:original]);
    tapRect(bubbleControl(BubbleVersion));
    assert([speechText isEqual:answer]);
    receiver.string=@"";
    tapRect(NSMakeRect(NSMinX(bubbleBody())+100,NSMinY(bubbleBody())+10,2,2));
    assert(gMode.voiceEditing && gBoard.count && selection.location==5 && !receiver.string.length);
    snapshot(@"work/single-edit.png");
    NSRect del=NSOffsetRect(rect(keyOf(OskDelete)->r),0,OskEditorTop);
    tapRect(del);
    pump();
    assert([speechText hasPrefix:@"明天下午点"] && !receiver.string.length);
    sendText(@"四");
    pump();
    assert([speechText hasPrefix:@"明天下午四点"]);
    NSString *changed=speechText;
    tapRect(bubbleControl(BubbleCommit));
    assert(!gMode.voiceEditing && gMode.voiceOnly && speech==JKReview && !receiver.string.length);
    tapRect(bubbleControl(BubbleVersion));
    assert([speechText isEqual:original]);
    tapRect(bubbleControl(BubbleVersion));
    assert([speechText isEqual:changed]);
    tapRect(bubbleControl(BubbleCommit));
    pump();
    assert(!speech && [receiver.string isEqual:changed]);
    NSString *longText=[original stringByPaddingToLength:750 withString:original startingAtIndex:0];
    speechSet(JKReview,longText);
    CGPoint p=panelPoint(200,NSMidY(bubbleBody()));
    contact(0,p,true,false);
    p.y-=38*gUnit;
    contact(0,p,true,false);
    contact(0,p,false,false);
    assert(fabs(bubbleOffset-38)<0.001 && !gMode.voiceEditing);
    scrollBubble(10000);
    assert(bubbleOffset>500);
    tapRect(bubbleBody());
    assert(gMode.voiceEditing && selection.location>600);
    tapRect(NSOffsetRect(rect(keyOf(OskReturn)->r),0,OskEditorTop));
    assert(!gMode.voiceEditing && speech==JKReview);
    tapRect(bubbleControl(BubbleSwitch));
    assert(choosingKeyboard);
    tapRect(bubbleControl(BubbleFull));
    assert(!gMode.voiceOnly && gBoard.count && speech==JKReview && [speechText isEqual:longText]);
    int before=count;
    alternateDraft=original;
    correctionLabel=@"看原文";
    openLayoutMenu();
    tapRect(NSMakeRect(30,110,5,5));
    assert(!choosingKeyboard && !gMode.voiceOnly && [speechText isEqual:longText]);
    openLayoutMenu();
    tapRect(bubbleControl(BubbleSolo));
    assert(gMode.voiceOnly && !choosingKeyboard && speech==JKReview && [speechText isEqual:longText]);
    assert([alternateDraft isEqual:original] && count==before);
    tapRect(bubbleControl(BubbleSwitch));
    tapRect(bubbleControl(BubbleFull));
    juniorCancelVoice();
    openLayoutMenu();
    snapshot(@"work/keyboard-chooser.png");
    tapRect(bubbleControl(BubbleSolo));
    assert(gMode.voiceOnly && !choosingKeyboard && speech==JKIdle && !recorder);
    tapRect(bubbleControl(BubbleSwitch));
    tapRect(bubbleControl(BubbleFull));
    receiver.string=@"abc";ups=3;
    puts("Voice bubble edit, comparison and layout passed");
}
int main(int argc,char **argv){
    @autoreleasepool{
        [NSApplication sharedApplication];
        gSystem.secret=testSecureInput;
        receiver=[[NSTextView alloc]initWithFrame:NSMakeRect(0,0,300,60)];
        if(NSApp.active)return 9;
        sendText(@"test");
        pump();
        if(count || receiver.string.length)return 1;
        assert(!permissions() && !preflights);
        mockTrusted=YES;
        assert(!permissions() && !preflights);
        firstTrusted-=1;
        assert(!permissions() && preflights==1);
        allowed=YES;
        assert(permissions() && juniorCanPost());
        NSUInteger initial=generation;
        assert(permissions() && generation==initial);
        mockTrusted=NO;
        assert(!juniorCanPost() && !permissions() && generation>initial);
        mockTrusted=YES;
        assert(!permissions());
        firstTrusted-=1;
        assert(permissions());
        sendText(@"abc");
        pump();
        if(![receiver.string isEqual:@"abc"] || ups!=3)return 2;
        for(int i=0;i<4;i++){
            osk_layout(&gBoard,(OskMode){.chinese=i!=0,.nine=i==1,.floating=i<=2},i==1?520:760);
            gShown=true;
            target=NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier;
            assert(target>0 && target!=getpid());
            mockSecure=true;
            assert(!sameTarget());
            mockSecure=false;
            int before=count;
            speechSet(JKReview,@"你好");
            NSRect back=rect(keyOf(OskDelete)->r);
            CGPoint held=panelPoint(NSMidX(back),NSMidY(back));
            contact(0,held,true,false);
            pump();
            assert(speech==JKReview && [speechText isEqual:@"你"]);
            pump();pump();
            assert(!speech && !speechText && !editTicket && count==before);
            contact(0,held,false,false);
            assert(!gContact[0].timer);
            speechSet(JKReview,@"三个字");
            contact(0,held,true,false);
            contact(0,panelPoint(0,0),true,false);
            assert(!gContact[0].timer);
            contact(0,held,false,false);
            pump();pump();
            assert([speechText isEqual:@"三个"] && count==before);
            speechSet(JKReview,@"全选后删除");
            selection=NSMakeRange(0,speechText.length);
            stroke(0x33,0,NULL,0);
            pump();
            assert(!speech && !speechText && count==before);
            speechSet(JKReview,@"今天天气不错。");
            const OskRect r=keyOf(OskReturn)->r;
            CGPoint p=CGPointMake(r.x+r.w/2,fromTop(0)+r.y+r.h/2);
            contact(0,p,true,false);
            contact(0,p,false,false);
            assert(!speech);
            speechSet(JKReview,@"蓝勾");
            selectDraft(draftLeft()+1,YES);
            selectDraft(draftLeft()+21,NO);
            stroke(0x33,0,NULL,0);
            sendText(@"蓝");
            pump();
            assert([speechText isEqual:@"蓝勾"] && [receiver.string isEqual:@"abc今天天气不错。"]);
            p=CGPointMake(gBoard.width-60,fromTop(0)+OskVoiceTop+25);
            contact(0,p,true,false);
            contact(0,p,false,false);
            pump();
            assert(!speech && [receiver.string isEqual:@"abc今天天气不错。蓝勾"]);
            receiver.string=@"abc";
            ups=3;
            gShown=false;
        }
        puts("Voice Return and checkmark passed for four layouts");
        gShown=true;
        testVoiceOnly();
        rate=16000;
        transcript=[NSMutableString string];
        samples=[NSMutableData dataWithLength:20*rate*sizeof(float)];
        speechSet(JKListening,@"");
        decodeChunk(NO);
        [samples increaseLengthBy:15*rate*sizeof(float)];
        gContact[0].role=RoleVoice;
        contact(0,CGPointZero,false,false);
        assert(speech==JKDecoding && !samples);
        pump();
        assert(speech==JKFailure && !transcript);
        for(int i=0;i<9;i++)pump();
        assert(speech==JKFailure);
        for(int i=0;i<4;i++)pump();
        assert(speech==JKIdle && !speechText);
        transcript=[NSMutableString string];
        samples=[NSMutableData data];
        speechSet(JKListening,@"");
        finishAudio();
        pump();
        assert(speech==JKFailure);
        juniorCancelVoice();
        ++turn;
        speechSet(JKListening,@"录音中");
        for(int i=0;i<13;i++)pump();
        assert(speech==JKListening);
        juniorCancelVoice();
        if(argc==2){
            const SherpaOnnxWave *wave=SherpaOnnxReadWave(argv[1]);
            assert(wave && wave->sample_rate==rate);
            transcript=[NSMutableString string];
            samples=[NSMutableData dataWithBytes:wave->samples length:wave->num_samples*sizeof(float)];
            juniorSetVoiceOnly(true);
            speechSet(JKListening,@"");
            previewAudio();
            for(int i=0;i<80 && previewPending;i++)pump();
            assert([partialText containsString:@"开放"] && !transcript.length && samples.length==wave->num_samples*sizeof(float));
            samples.length=20*rate*sizeof(float);
            speechSet(JKListening,@"");
            decodeChunk(NO);
            [samples increaseLengthBy:11*rate*sizeof(float)];
            [samples appendBytes:wave->samples length:wave->num_samples*sizeof(float)];
            SherpaOnnxFreeWave(wave);
            finishAudio();
            for(int i=0;i<100 && speech==JKDecoding;i++)pump();
            NSLog(@"sample transcript %@",speechText);
            assert(speech==JKReview && [speechText componentsSeparatedByString:@"开放"].count==3);
            assert([originalSpeech isEqual:speechText] && !partialText);
            assert(jkRecognizer);
            juniorToggleVoice();
            dispatch_sync(speechQueue,^{assert(!jkRecognizer);});
            assert(!speech && !preparedInput && !voiceManager && !juniorVoiceEnabled());
            gShown=false;
            juniorToggleVoice();
        }
        assert(!speech && !samples);
        gShown=false;
        gPinyin=[[BaldurPinyin alloc]initWithFolder:[NSURL fileURLWithPath:@"work/testdictionary" isDirectory:YES] learning:NO send:^(NSString *text){sendText(text);} changed:^(BaldurReading *r){
            if(gMode.voiceEditing){reading(r);return;}
            if(!r)return;
            NSUInteger i=[r.candidates indexOfObject:@"你好"];
            if(i!=NSNotFound)[gPinyin take:i version:r.version];
        }];
        [gPinyin start:^(BOOL ok,double ms){
            if(!ok)exit(3);
            for(NSNumber *n in @[@6,@4,@4,@2,@6])[gPinyin type:baldurNine(n.intValue)];
        }];
        for(int i=0;i<10 && receiver.string.length<5;i++)pump();
        NSLog(@"mocked target: %@, key ups: %d",receiver.string,ups);
        pump();
        gShown=true;
        gChinese=true;gNine=true;
        gFollowInput=true;
        juniorSetVoiceOnly(true);
        assert(!gBoard.digits && gBoard.height==OskSpeechHeight);
        speechSet(JKReview,@"早上");
        tapRect(bubbleBody());
        assert(gMode.voiceEditing && gMode.nine && !gBoard.digits && selection.location==2);
        for(NSNumber *digit in @[@6,@4,@4,@2,@6]){
            const OskKey *key=NULL;
            for(int i=0;i<gBoard.count;i++)
                if(gBoard.key[i].kind==OskNine && gBoard.key[i].code==digit.intValue)key=&gBoard.key[i];
            assert(key);
            tapRect(NSOffsetRect(rect(key->r),0,OskEditorTop));
            pump();
        }
        NSUInteger idx=[gReading.candidates indexOfObject:@"你好"];
        assert(gReading && idx!=NSNotFound);
        const OskKey *strip=keyOf(OskCandidates);
        tapRect(NSMakeRect(strip->r.x+gStripX[idx]+3,OskEditorTop+25,2,2));
        pump();
        assert([speechText isEqual:@"早上你好"] && [receiver.string isEqual:@"abc你好"]);
        openLayoutMenu();
        tapRect(bubbleControl(BubbleSolo));
        assert(!editingBubble && gMode.voiceOnly && [speechText isEqual:@"早上你好"]);
        tapRect(bubbleControl(BubbleSwitch));
        tapRect(bubbleControl(BubbleNine));
        assert(gMode.nine && !gMode.voiceOnly && !gBoard.digits);
        snapshot(@"work/numbers-nine.png");
        assert(keyOf(OskNine)->r.y==OskBar && gScroll[Grid].area.y==OskBar);
        assert(scrollAt(22,OskBar+24)==List);
        openLayoutMenu();
        tapRect(bubbleControl(BubbleFull));
        assert(!gMode.nine && !gMode.voiceOnly && gBoard.digits==10);
        snapshot(@"work/numbers-full.png");
        assert(scrollAt(22,OskBar+24)==-1);
        assert(gScroll[Grid].area.y==OskBar+OskNumberHeight);
        for(int i=0;i<10;i++)tapRect(rect(gBoard.key[i].r));
        pump();
        assert([speechText isEqual:@"早上你好1234567890"] && [receiver.string isEqual:@"abc你好"]);
        for(int i=0;i<10;i++)tapRect(rect(keyOf(OskDelete)->r));
        pump();
        assert([speechText isEqual:@"早上你好"]);
        openLayoutMenu();
        tapRect(bubbleControl(BubbleNine));
        assert(gMode.nine && !gMode.voiceOnly && !gBoard.digits);
        openLayoutMenu();
        tapRect(bubbleControl(BubbleSolo));
        assert(gMode.voiceOnly && !gBoard.digits && !editingBubble && [speechText isEqual:@"早上你好"]);
        gFollowInput=false;
        puts("Top keyboard chooser round trips passed");
        tapRect(bubbleControl(BubbleClose));
        assert(!gShown && !speech);
        juniorSetVoiceOnly(false);
        puts("Voice bubble Pinyin and close passed");
        gMode=(OskMode){.chinese=true,.nine=true};
        osk_layout(&gBoard,gMode,520);
        gShown=true;
        speechSet(JKReview,@"删");
        int before=count;
        strike(0,keyOf(OskDelete)-gBoard.key,false,__atomic_load_n(&editTicket,__ATOMIC_ACQUIRE));
        pump();pump();pump();
        stopTimer(0);
        assert(!speech && !speechText && count==before);
        return [receiver.string isEqual:@"abc你好"] && ups==4 ? 0:4;
    }
}

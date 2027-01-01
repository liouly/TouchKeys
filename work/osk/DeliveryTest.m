#import <AppKit/AppKit.h>
#import "BaldurKeys.m"
// Stand in for a receiving app. Never send the test to the user's active window.
static NSTextView *receiver;
static BOOL allowed;
static int count, ups;
static void receive(CGEventTapLocation location,CGEventRef event) {
    count++;
    if(CGEventGetType(event)==kCGEventKeyUp){ups++;return;}
    if(CGEventGetType(event)!=kCGEventKeyDown)return;
    UniChar buffer[64]; UniCharCount n=0;
    CGEventKeyboardGetUnicodeString(event,64,&n,buffer);
    if(n)[receiver insertText:[NSString stringWithCharacters:buffer length:n] replacementRange:NSMakeRange(NSNotFound,0)];
}
static bool mockTrusted;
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
int main(int argc,char **argv){
    @autoreleasepool{
        [NSApplication sharedApplication];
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
            int before=count;
            speechSet(JKReview,@"你好");
            int del=keyOf(OskDelete)-gBoard.key;
            strike(0,del,false,__atomic_load_n(&editTicket,__ATOMIC_ACQUIRE));
            pump();
            assert(speech==JKReview && [speechText isEqual:@"你"]);
            pump();pump();
            assert(!speech && !speechText && !editTicket && count==before);
            stopTimer(0);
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

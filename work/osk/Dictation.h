#pragma once
#import <AVFoundation/AVFoundation.h>
#import "Recognize.h"
typedef enum {JKIdle,JKPermission,JKStarting,JKListening,JKDecoding,JKReview,JKFailure,JKDenied} JKSpeech;
static JKSpeech speech;
static NSString *speechText;
static AVAudioEngine *recorder;
#import "VoiceInput.h"
static NSMutableData *samples;
static NSTimer *tick;
static int rate,seconds;
static NSUInteger turn;
static pid_t target;
static id speechField;
static NSRange selection;
static CGFloat scrollX;
static NSUInteger editTicket;
static NSMutableString *transcript;
static dispatch_queue_t speechQueue;
static NSUInteger voiceGeneration;
static void disableSpeech(void){
    juniorCancelVoice();
    preparedInput=nil;
    __atomic_add_fetch(&voiceGeneration,1,__ATOMIC_RELEASE);
    if(speechQueue)dispatch_async(speechQueue,^{jkUnloadRecognizer();});
}
extern BOOL juniorInsertTrialVoice(NSString *text);
#import "Draft.h"
static BOOL sameTarget(void){
    if(gSecret || gSystem.secret() || !gShown || NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier!=target)return NO;
    if(!speechField)return YES;
    AXUIElementRef app=AXUIElementCreateApplication(target);
    AXUIElementSetMessagingTimeout(app,0.10);
    CFTypeRef current=NULL;
    AXUIElementCopyAttributeValue(app,kAXFocusedUIElementAttribute,&current);
    CFRelease(app);
    return [speechField isEqual:CFBridgingRelease(current)];
}
static void speechSet(JKSpeech next,NSString *text){
    speech=next;
    speechText=text;
    selection=NSMakeRange(text.length,0);
    scrollX=0;
    __atomic_store_n(&editTicket,next==JKReview ? ++turn : 0,__ATOMIC_RELEASE);
    if(next==JKReview)revealDraft(selection.location);
    gView.needsDisplay=YES;
}
static void commitVoice(void){
    if(speech!=JKReview || !speechText.length || gReading || gPinyin.busy || !sameTarget()){NSBeep();return;}
    if(target==getpid()){
        if(!juniorInsertTrialVoice(speechText)){NSBeep();return;}
    }else{
        if(NSApp.active || !CGPreflightPostEventAccess()){NSBeep();return;}
        NSString *result=speechText;
        juniorCancelVoice();
        sendText(result);
        return;
    }
    juniorCancelVoice();
}
static void stopAudio(void){
    [tick invalidate];tick=nil;
    if(recorder){
        [recorder stop];
        drainFrames(&jkInput,samples);
        memset_s(&jkInput,sizeof jkInput,0,sizeof jkInput);
        recorder=nil;
        warmInput();
    }
}
void juniorCancelVoice(void){
    if(!speech)return;
    turn++;
    if(speech==JKReview && (gReading || gPinyin.busy))[gPinyin forget];
    stopAudio();
    samples=nil;
    transcript=nil;
    speechField=nil;
    speechSet(JKIdle,nil);
}
static void decodeChunk(BOOL last){
    NSData *audio;
    @synchronized(samples){
        NSUInteger n=samples.length;
        if(!last){
            // Split at a quiet 40 ms interval near the end of each chunk.
            const float *pcm=samples.bytes;
            int step=rate/25, end=(int)(n/sizeof(float)), split=end;
            double best=INFINITY;
            for(int i=MAX(0,end-3*rate);i+step<end;i+=step){
                double power=0;
                for(int j=i;j<i+step;j++)power+=pcm[j]*pcm[j];
                if(power<best){best=power;split=i+step/2;}
            }
            n=split*sizeof(float);
        }
        audio=[samples subdataWithRange:NSMakeRange(0,n)];
        [samples replaceBytesInRange:NSMakeRange(0,n) withBytes:NULL length:0];
    }
    if(last){samples=nil;speechSet(JKDecoding,@"正在识别…");}
    const int hz=rate;
    const NSUInteger ticket=turn;
    const NSUInteger generation=__atomic_load_n(&voiceGeneration,__ATOMIC_ACQUIRE);
    if(!speechQueue)speechQueue=dispatch_queue_create("local.y700.JuniorKeys.speech",DISPATCH_QUEUE_SERIAL);
    dispatch_async(speechQueue,^{@autoreleasepool{
        if(generation!=__atomic_load_n(&voiceGeneration,__ATOMIC_ACQUIRE))return;
        NSString *s=jkTranscribe(NSBundle.mainBundle.resourcePath,audio.bytes,(int)(audio.length/sizeof(float)),hz);
        dispatch_async(dispatch_get_main_queue(),^{
            if(turn!=ticket)return;
            if(!sameTarget()){juniorCancelVoice();return;}
            if(!s){stopAudio();samples=nil;turn++;speechSet(JKFailure,@"语音模型加载失败");return;}
            [transcript appendString:s];
            if(!last)return;
            if(transcript.length)speechSet(JKReview,[transcript copy]);
            else {
                speechSet(JKFailure,@"没听清，请重试");
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW,3*NSEC_PER_SEC),dispatch_get_main_queue(),^{
                    if(turn==ticket && speech==JKFailure)juniorCancelVoice();
                });
            }
            transcript=nil;
        });
    }});
}
static void finishAudio(void){
    if(speech!=JKListening && !(speech==JKStarting && recorder))return;
    BOOL lost=__atomic_load_n(&jkInput.overflow,__ATOMIC_ACQUIRE);
    stopAudio();
    if(!sameTarget()){juniorCancelVoice();return;}
    if(lost){juniorCancelVoice();speechSet(JKFailure,@"录音中断，请重试");return;}
    decodeChunk(YES);
}
static BOOL launchInput(void){
    prepareInput();
    if(!preparedInput)return NO;
    recorder=preparedInput;
    preparedInput=nil;
    rate=preparedRate;
    @try {
        if([recorder startAndReturnError:NULL])return YES;
    } @catch(NSException *exception){}
    stopAudio();
    return NO;
}
static void startAudio(void){
    if(!gVoiceEnabled || gSecret || gSystem.secret() || !gShown ||
       NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier!=target){juniorCancelVoice();return;}
    BOOL cached=preparedInput!=nil;
    if(!launchInput() && !(cached && launchInput())){
        speechSet(JKFailure,@"麦克风启动失败");return;
    }
    transcript=[NSMutableString string];
    samples=[NSMutableData dataWithCapacity:21*rate*sizeof(float)];
    seconds=0;
    speechSet(JKStarting,@"正在启动麦克风…");
    NSTimeInterval start=NSProcessInfo.processInfo.systemUptime;
    __block NSTimeInterval nextCheck=start+0.25;
    tick=[NSTimer timerWithTimeInterval:0.01 repeats:YES block:^(NSTimer *timer){
        NSTimeInterval now=NSProcessInfo.processInfo.systemUptime;
        if(drainFrames(&jkInput,samples) && speech==JKStarting){
            speechSet(JKListening,@"录音中  0:00");
        }
        if(now<nextCheck)return;
        nextCheck=now+0.25;
        if(speech==JKStarting && now-start>2.0){
            juniorCancelVoice();speechSet(JKFailure,@"没有收到音频，请重试");return;
        }
        if(!sameTarget()){juniorCancelVoice();return;}
        int elapsed=(int)(now-start);
        if(gContact[kMouse].role==RoleVoice && !(NSEvent.pressedMouseButtons&3)){
            gContact[kMouse].role=RoleNone;
            finishAudio();
            return;
        }
        if(!recorder.running || __atomic_load_n(&jkInput.overflow,__ATOMIC_ACQUIRE)){finishAudio();return;}
        if(samples.length>=20*rate*sizeof(float))decodeChunk(NO);
        if(speech==JKListening && elapsed!=seconds){
            seconds=elapsed;
            speechSet(JKListening,[NSString stringWithFormat:@"录音中  %d:%02d",seconds/60,seconds%60]);
        }
    }];
    [NSRunLoop.mainRunLoop addTimer:tick forMode:NSRunLoopCommonModes];
}
static void beginVoice(void){
    if(!gVoiceEnabled || gSecret || gSystem.secret() || !gShown || speech || gReading || gPinyin.busy || osk_mods(gMods))return;
    NSRunningApplication *front=NSWorkspace.sharedWorkspace.frontmostApplication;
    target=front.processIdentifier;
    if(target<=0 || [front.bundleIdentifier isEqual:@"com.apple.loginwindow"])return;
    speechSet(JKStarting,@"正在启动麦克风…");
    if(AXIsProcessTrusted() && target!=getpid()){
        AXUIElementRef app=AXUIElementCreateApplication(target);
        AXUIElementSetMessagingTimeout(app,0.10);
        CFTypeRef current=NULL,sub=NULL;
        AXUIElementCopyAttributeValue(app,kAXFocusedUIElementAttribute,&current);
        CFRelease(app);
        if(current)AXUIElementCopyAttributeValue((AXUIElementRef)current,kAXSubroleAttribute,&sub);
        NSString *role=CFBridgingRelease(sub);
        speechField=CFBridgingRelease(current);
        if([role isEqual:@"AXSecureTextField"] || [role isEqual:@"AXPasscodeBox"]){juniorCancelVoice();return;}
    }
    NSUInteger ticket=++turn;
    AVAuthorizationStatus auth=[AVCaptureDevice authorizationStatusForMediaType:AVMediaTypeAudio];
    if(auth==AVAuthorizationStatusAuthorized){startAudio();return;}
    if(auth!=AVAuthorizationStatusNotDetermined){speechSet(JKDenied,@"请在系统设置中允许麦克风");return;}
    speechSet(JKPermission,@"等待麦克风授权");
    [AVCaptureDevice requestAccessForMediaType:AVMediaTypeAudio completionHandler:^(BOOL allowed){
        dispatch_async(dispatch_get_main_queue(),^{
            if(turn!=ticket)return;
            if(allowed && sameTarget())startAudio();
            else if(allowed)juniorCancelVoice();
            else speechSet(JKDenied,@"请在系统设置中允许麦克风");
        });
    }];
}

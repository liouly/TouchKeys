#define JK_MODEL_TEST 1
#import "BaldurKeys.m"
#define main appMain
#import "Junior.m"
#undef main
#include <assert.h>

static bool noSecureInput(void){return false;}
static void waitForCorrection(void){
    NSDate *limit=[NSDate dateWithTimeIntervalSinceNow:5];
    while(correction && limit.timeIntervalSinceNow>0)
        [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.02]];
    assert(!correction && speech==JKReview);
}
static void setTestConfig(NSDictionary *cfg){
    [NSUserDefaults.standardUserDefaults setObject:cfg forKey:modelPreference];
}
static NSData *utf8(NSString *s){return [s dataUsingEncoding:NSUTF8StringEncoding];}
static void testMemory(JKModelSettings *panel){
    NSUserDefaults *store=NSUserDefaults.standardUserDefaults;
    [store setObject:@{@"context":@YES,@"terms":@YES,@"learn":@YES} forKey:memoryPreference];
    [store removeObjectForKey:vocabularyPreference];
    NSDictionary *pair=voiceReplacement(@"打开 Touch Kiss 项目。",@"打开 TouchKeys 项目。");
    assert([pair[@"from"] isEqual:@"Touch Kiss"] && [pair[@"to"] isEqual:@"TouchKeys"]);
    assert(!voiceReplacement(@"你好",@"你好。") && !voiceReplacement(@"打开",@"打开项目"));
    assert(!voiceReplacement(@"hello world",@"hello") && !voiceReplacement(@"hello",@"hello world"));
    assert([voiceReplacement(@"Touch Keys",@"TouchKeys")[@"to"] isEqual:@"TouchKeys"]);
    assert(!voiceReplacement(@"密码123456",@"密码123457"));
    assert([voiceReplacement(@"请联系张伟。",@"请联系张玮。")[@"to"] isEqual:@"张玮"]);
    assert(!matchingVoiceTerms(@[@{@"from":@"AI",@"to":@"AI"}],@"mail").count);
    NSMutableArray *many=[NSMutableArray array];
    NSMutableString *input=[NSMutableString string];
    for(int n=0;n<12;n++){
        NSString *w=[NSString stringWithFormat:@"Word%d",n];
        [many addObject:@{@"from":w,@"to":w}];
        [input appendFormat:@" %@",w];
    }
    assert(matchingVoiceTerms(many,input).count==8);
    rememberSpeech(target,@"other",@"无关记录",nil);
    rememberSpeech(target,@"field",@"请打开 TouchKeys",@"请打开 Touch Kiss");
    assert([store arrayForKey:vocabularyPreference].count==1);
    assert(!voiceReferences(target,@"field",@"无关")[@"terms"]);
    assert(!voiceReferences(target,nil,@"无关").count);
    assert(!voiceReferences(target+1,@"field",@"无关").count);
    [store setObject:@[@{@"from":@"Touch Kiss",@"to":@"TouchKeys"}] forKey:vocabularyPreference];
    rememberSpeech(target,@"other",@"TouchCase",@"Touch Kiss");
    assert([[[store arrayForKey:vocabularyPreference] firstObject][@"to"] isEqual:@"TouchKeys"]);
    assert([voiceReferences(target,nil,@"试试 TOUCH KEYS")[@"terms"] count]==1);
    for(NSString *s in @[@"一",@"二",@"三"])rememberSpeech(target,@"field",s,nil);
    assert(([voiceReferences(target,@"field",@"无关")[@"history"] isEqual:@[@"一",@"二",@"三"]]));
    [recentSpeech addObject:@{@"pid":@(target),@"field":@"field",@"time":@0,@"text":@"过期"}];
    [recentSpeech removeObjectsInRange:NSMakeRange(0,recentSpeech.count-1)];
    assert(!voiceReferences(target,@"field",@"无关").count);
    clearRecentSpeech();
    panel.words.string=@"Touch Kiss → TouchKeys\nCodex\n张伟 -> 张玮";
    assert(panel.wordPairs.count==3);
    panel.pages.selectedSegment=1;
    [panel selectPage:nil];
    if(getenv("JK_SETTINGS_SNAPSHOT")){
        panel.context.state=panel.terms.state=panel.learn.state=NSControlStateValueOn;
        [panel toggleTerms:nil];
        NSView *root=panel.window.contentView;
        [root layoutSubtreeIfNeeded];
        NSBitmapImageRep *img=[root bitmapImageRepForCachingDisplayInRect:root.bounds];
        [root cacheDisplayInRect:root.bounds toBitmapImageRep:img];
        [[img representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:@(getenv("JK_SETTINGS_SNAPSHOT")) atomically:YES];
    }
    panel.words.string=@"a -> b\nA -> c";
    assert(!panel.wordPairs);
    [store setObject:@{} forKey:memoryPreference];
    assert(!voiceReferences(target,@"field",@"Touch Kiss").count);
    [store setObject:@{@"context":@YES,@"terms":@YES,@"learn":@YES} forKey:memoryPreference];
    rememberSpeech(target,@"other",@"无关记录",nil);
    rememberSpeech(target,@"field",@"打开 TouchKeys",nil);
    rememberSpeech(target,@"other",@"其他词",@"测试词");
    puts("Voice memory, isolation, expiry and vocabulary OK");
}

int main(int argc,char **argv){@autoreleasepool{
    [NSApplication sharedApplication];
    [NSApp setActivationPolicy:NSApplicationActivationPolicyProhibited];
    gSystem.secret=noSecureInput;
    gShown=true;
    target=NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier;
    osk_layout(&gBoard,(OskMode){.chinese=true,.nine=true},520);
    setTestConfig(@{});
    reviewTranscript(@"原文");
    assert([speechText isEqual:@"原文"] && !correction && !correctionLabel);
    juniorCancelVoice();
    assert([modelEndpoint(@{@"base":@"http://localhost/v1"}) isEqual:@"http://localhost/v1/responses"]);
    assert(!modelEndpoint(@{@"base":@"file:///tmp/test"}));
    assert([modelListEndpoint(@{@"base":@"http://localhost/api/v1/chat/completions/"}) isEqual:@"http://localhost/api/v1/models"]);
    assert([modelListEndpoint(@{@"base":@"https://example.org/v1/responses"}) isEqual:@"https://example.org/v1/models"]);
    assert([modelEffort(@{@"low":@YES}) isEqual:@"low"]);
    assert(!modelEffort(@{@"low":@YES,@"chat":@YES}).length);
    setTestConfig(@{@"enabled":@YES,@"hasKey":@YES,@"base":@"http://localhost/v1",@"model":@"old"});
    reviewTranscript(@"离线");
    assert(!correction && [speechText isEqual:@"离线"]);
    juniorCancelVoice();
    setTestConfig(@{});
    assert(!modelEndpoint(@{@"base":@"https://u:p@invalid.test/v1"}));
    assert([modelEndpoint(@{@"base":@"https://example.org/v1/"}) isEqual:@"https://example.org/v1/responses"]);
    assert(!modelAnswer(utf8(@"data: {\"type\":\"response.output_text.delta\",\"delta\":\"半句\"}\n"),NO));
    assert(!modelAnswer(utf8(@"{\"choices\":[{\"message\":{\"content\":\"半句\"},\"finish_reason\":\"length\"}]}"),YES));
    assert([modelAnswer(utf8(@"{\"choices\":[{\"message\":{\"content\":\"完整\"},\"finish_reason\":\"stop\"}]}"),YES) isEqual:@"完整"]);
    assert([modelAnswer(utf8(@"{\"output\":[{\"type\":\"message\",\"content\":[{\"type\":\"output_text\",\"text\":\"完整\"}]}]}"),NO) isEqual:@"完整"]);
    JKModelSettings *panel=[JKModelSettings new];
    panel.model.stringValue=@"test";
    panel.enabled.state=NSControlStateValueOn;
    panel.address.stringValue=@"https://example.org/v1";
    assert(![panel configForTest:YES]);
    testMemory(panel);
    if(argc==1){puts("Offline and parsing OK");return 0;}
    int port=atoi(argv[1]);
    assert(port>0 && port<=65535);
    NSString *base=[NSString stringWithFormat:@"http://127.0.0.1:%d/v1",port];
    panel.pages.selectedSegment=0;
    [panel selectPage:nil];
    panel.model.stringValue=@"";
    panel.address.stringValue=base;
    panel.key.stringValue=@"test-only";
    [panel fetchModels:nil];
    assert(panel.probe && !panel.fetch.enabled);
    NSDate *deadline=[NSDate dateWithTimeIntervalSinceNow:4];
    while(panel.probe && deadline.timeIntervalSinceNow>0)
        [NSRunLoop.mainRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.02]];
    assert(panel.fetch.enabled && panel.model.numberOfItems==2);
    [panel.model selectItemAtIndex:0];
    assert([[panel.model itemObjectValueAtIndex:0] isEqual:@"alpha · Alpha Voice"]);
    assert([panel.modelID isEqual:@"alpha"] && panel.effort.numberOfItems==3);
    [panel.effort selectItemAtIndex:2];
    assert([[panel configForTest:YES][@"effort"] isEqual:@"high"]);
    if(getenv("JK_SERVICE_SNAPSHOT")){
        NSView *root=panel.window.contentView;
        [root layoutSubtreeIfNeeded];
        NSBitmapImageRep *img=[root bitmapImageRepForCachingDisplayInRect:root.bounds];
        [root cacheDisplayInRect:root.bounds toBitmapImageRep:img];
        [[img representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:@(getenv("JK_SERVICE_SNAPSHOT")) atomically:YES];
    }
    [panel.model selectItemAtIndex:1];
    assert([panel.modelID isEqual:@"beta"] && panel.effort.numberOfItems>3 && panel.effort.indexOfSelectedItem==0);
    [panel fetchModels:nil];
    NSProgress *pending=panel.probe;
    panel.address.stringValue=@"https://example.org/v1";
    [panel changed:panel.address];
    assert(pending.cancelled && !panel.model.numberOfItems);
    panel.key.stringValue=@"";
    assert(!readModelKey(base));
    panel.address.stringValue=base;
    panel.key.stringValue=@"test-only";
    panel.words.string=@"Touch Kiss → TouchKeys";
    panel.context.state=panel.terms.state=panel.learn.state=NSControlStateValueOn;
    panel.model.stringValue=@"alpha";
    [panel changed:panel.model];
    [panel.effort selectItemWithTitle:@"高 (high)"];
    [panel save:nil];
    NSDictionary *saved=[NSUserDefaults.standardUserDefaults dictionaryForKey:modelPreference];
    assert([saved[@"model"] isEqual:@"alpha"] && [saved[@"effort"] isEqual:@"high"] && [saved[@"localKey"] boolValue]);
    assert(![saved.description containsString:@"test-only"]);
    assert(!voiceReferences(target,@"field",@"无关")[@"history"]);
    rememberSpeech(target,@"field",@"打开 TouchKeys",nil);
    panel.key.stringValue=@"";
    assert([panel configForTest:YES]);
    panel.address.stringValue=@"https://example.org/v1";
    assert(![panel configForTest:YES]);
    [NSUserDefaults.standardUserDefaults removeObjectForKey:modelPreference];
    assert([readModelKey(base) isEqual:@"test-only"]);
    assert(!readModelKey(@"https://example.org/v1"));
    assert([NSFileManager.defaultManager attributesOfItemAtPath:modelKeyFile().path error:nil].filePosixPermissions==0600);
    NSMutableDictionary *cfg=[@{@"enabled":@YES,@"base":base,@"effort":@"low",@"localKey":@YES,@"model":@"test"} mutableCopy];
    for(int i=0;i<2;i++){
        cfg[@"chat"]=@(i);
        cfg[@"effort"]=i?@"high":@"low";
        NSMutableDictionary *automatic=[cfg mutableCopy];
        automatic[@"effort"]=@"";
        NSDictionary *body=[NSJSONSerialization JSONObjectWithData:modelPayload(automatic,@"test") options:0 error:nil];
        assert(!body[@"reasoning"] && !body[@"reasoning_effort"]);
        setTestConfig(cfg);
        assert(![panel configForTest:YES]);
        reviewTranscript(@"原文");
        assert(correction && [speechText isEqual:@"原文"]);
        waitForCorrection();
        assert([speechText isEqual:@"改稿。"]);
        switchDraft();assert([speechText isEqual:@"原文"]);
        switchDraft();assert([speechText isEqual:@"改稿。"]);
        juniorCancelVoice();
        memoryField=@"field";
        reviewTranscript(@"继续改 touch kiss");
        waitForCorrection();
        assert([speechText isEqual:@"改稿。"]);
        juniorCancelVoice();
    }
    cfg[@"chat"]=@NO;
    cfg[@"effort"]=@"low";
    for(NSString *model in @[@"partial",@"timeout"]){
        cfg[@"model"]=model;
        setTestConfig(cfg);
        reviewTranscript(@"原文");
        waitForCorrection();
        assert([speechText isEqual:@"原文"] && !alternateDraft && [correctionLabel isEqual:@"用原文"]);
    }
    reviewTranscript(@"原文");
    NSProgress *job=correction;
    replaceDraft(@"修改");assert(job.cancelled && !correction && [speechText isEqual:@"原文修改"]);
    juniorCancelVoice();
    assert([NSFileManager.defaultManager removeItemAtURL:modelKeyFile() error:nil]);
    [NSUserDefaults.standardUserDefaults removeObjectForKey:modelPreference];
    [NSUserDefaults.standardUserDefaults removeObjectForKey:vocabularyPreference];
    [NSUserDefaults.standardUserDefaults removeObjectForKey:memoryPreference];
    puts("Model integration OK");
    return 0;
}}

#import "BaldurPinyin.h"
static BaldurPinyin *engine;
int main(int argc,char **argv) {
  @autoreleasepool {
    NSString *input = @(argv[1]);
    engine=[[BaldurPinyin alloc] initWithFolder:[NSURL fileURLWithPath:@"work/testdictionary" isDirectory:YES] learning:NO send:^(NSString *s){
        NSLog(@"%@ -> %@",input,s);
        exit([s isEqual:@"你好"]?0:2);
    } changed:^(BaldurReading *r){
        NSUInteger i=[r.candidates indexOfObject:@"你好"];
        if(r && i!=NSNotFound) [engine take:i version:r.version];
    }];
    [engine start:^(BOOL ok,double ms){
        if(!ok) exit(3);
        for(NSUInteger i=0;i<input.length;i++){
            int c=[input characterAtIndex:i];
            [engine type:c>='2'&&c<='9'?baldurNine(c-'0'):[input substringWithRange:NSMakeRange(i,1)]];
        }
    }];
    [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:4]];
    return 4;
  }
}

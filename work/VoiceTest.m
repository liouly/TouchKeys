#import "osk/Recognize.h"
#include <assert.h>
int main(int argc,char **argv){ @autoreleasepool {
    const SherpaOnnxWave *w=SherpaOnnxReadWave(argv[2]);
    assert(w && w->num_samples>0);
    float silent[16000]={0};
    assert([jkTranscribe(@(argv[1]),silent,16000,16000) isEqual:@""]);
    float *copy=calloc(3*w->num_samples,sizeof(float));
    for(int i=0;i<3*w->num_samples;i++)copy[i]=w->samples[i/3];
    NSString *text=jkTranscribe(@(argv[1]),copy,3*w->num_samples,3*w->sample_rate);
    puts(text.UTF8String?:"failed");
    free(copy);
    SherpaOnnxFreeWave(w);
    return text.length>3 ? 0:1;
}}

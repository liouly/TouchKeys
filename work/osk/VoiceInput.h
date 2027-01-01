#pragma once
#import <AVFoundation/AVFoundation.h>

// The audio thread only copies input. The main thread drains it, including
// the final partial interval after stop. No allocations or locks in the callback.
enum { JKCapacity=1<<19 };
typedef struct {
    uint32_t written,read;
    bool overflow;
    float pcm[JKCapacity];
} JKInput;
static JKInput jkInput;
static AVAudioEngine *preparedInput;
static int preparedRate;
static void receiveFrames(JKInput *q,const float *src,uint32_t n){
    uint32_t w=__atomic_load_n(&q->written,__ATOMIC_RELAXED);
    uint32_t used=w-__atomic_load_n(&q->read,__ATOMIC_ACQUIRE);
    if(n>JKCapacity-used){__atomic_store_n(&q->overflow,true,__ATOMIC_RELEASE);return;}
    unsigned offset=w%JKCapacity,first=MIN(n,JKCapacity-offset);
    memcpy(q->pcm+offset,src,first*sizeof(float));
    if(n>first)memcpy(q->pcm,src+first,(n-first)*sizeof(float));
    __atomic_store_n(&q->written,w+n,__ATOMIC_RELEASE);
}
static bool drainFrames(JKInput *q,NSMutableData *dest){
    uint32_t r=__atomic_load_n(&q->read,__ATOMIC_RELAXED);
    uint32_t n=__atomic_load_n(&q->written,__ATOMIC_ACQUIRE)-r;
    if(!n)return false;
    unsigned offset=r%JKCapacity,first=MIN(n,JKCapacity-offset);
    [dest appendBytes:q->pcm+offset length:first*sizeof(float)];
    if(n>first)[dest appendBytes:q->pcm length:(n-first)*sizeof(float)];
    __atomic_store_n(&q->read,r+n,__ATOMIC_RELEASE);
    return true;
}
static void prepareInput(void){
    if(!gVoiceEnabled || preparedInput || recorder || !gShown || gSecret || gSystem.secret() ||
       [AVCaptureDevice authorizationStatusForMediaType:AVMediaTypeAudio]!=AVAuthorizationStatusAuthorized)return;
    @try {
        AVAudioEngine *engine=[AVAudioEngine new];
        AVAudioInputNode *input=engine.inputNode;
        AVAudioFormat *hw=[input inputFormatForBus:0],*fmt=[input outputFormatForBus:0];
        if(!hw.channelCount || !hw.sampleRate || fmt.sampleRate<8000 || !fmt.channelCount ||
           fmt.commonFormat!=AVAudioPCMFormatFloat32 || fmt.interleaved)return;
        AVAudioSinkNode *sink=[[AVAudioSinkNode alloc] initWithReceiverBlock:
            ^OSStatus(const AudioTimeStamp *time,AVAudioFrameCount frames,const AudioBufferList *buffers){
                if(buffers && buffers->mNumberBuffers && frames){
                    const AudioBuffer *b=&buffers->mBuffers[0];
                    if(b->mData && b->mDataByteSize>=frames*sizeof(float))
                        receiveFrames(&jkInput,b->mData,frames);
                }
                return noErr;
            }];
        [engine attachNode:sink];
        [engine connect:input to:sink format:fmt];
        [engine prepare];
        preparedRate=(int)fmt.sampleRate;
        preparedInput=engine;
    } @catch(NSException *exception){
        // A device may disappear between the format query and connection.
        preparedInput=nil;
    }
}
static void warmInput(void){
    if(gVoiceEnabled)dispatch_async(dispatch_get_main_queue(),^{prepareInput();});
}

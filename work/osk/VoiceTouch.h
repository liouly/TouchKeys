#pragma once
#import <IOKit/hid/IOHIDManager.h>
#import "BaldurOskFocus.h"
static BOOL voiceContacts(OskContact *points,const uint8_t *report,long bytes){
    if(!report)return NO;
    if(bytes==49){
        uint8_t full[OskReportBytes]={0};
        memcpy(full,report,bytes);
        return osk_contacts(points,full,sizeof full);
    }
    return bytes==OskReportBytes && osk_contacts(points,report,bytes);
}
// Accept only the start of a single-finger gesture, never a drag into the key.
static int voiceLanding(const OskContact *points,unsigned *previous){
    unsigned mask=0;
    for(int i=0;i<OskSlots;i++)if(points[i].down || points[i].taken)mask|=1u<<i;
    unsigned old=*previous;
    *previous=mask;
    if(old || !mask || (mask & (mask-1)))return -1;
    int slot=__builtin_ctz(mask);
    return points[slot].down?slot:-1;
}
static CGPoint voicePoint(OskContact point){
    CGDirectDisplayID display=CGMainDisplayID();
    CGRect r=CGDisplayBounds(display);
    double x,y;
    osk_to_desktop((int)(CGDisplayRotation(display)+0.5),point.x,point.y,&x,&y);
    return CGPointMake(r.origin.x+x*r.size.width,r.origin.y+y*r.size.height);
}
static IOHIDManagerRef voiceManager;
static IOReturn openVoiceScreen(IOHIDReportCallback report){
    if(voiceManager)return kIOReturnSuccess;
    IOHIDManagerRef m=IOHIDManagerCreate(NULL,kIOHIDOptionsTypeNone);
    if(!m)return kIOReturnError;
    IOHIDManagerSetDeviceMatching(m,(__bridge CFDictionaryRef)@{
        @kIOHIDVendorIDKey:@0x1af4,@kIOHIDProductIDKey:@0x5453,
        @kIOHIDPrimaryUsagePageKey:@13,@kIOHIDPrimaryUsageKey:@4});
    IOReturn status=IOHIDManagerOpen(m,kIOHIDOptionsTypeNone);
    NSSet *devs=CFBridgingRelease(IOHIDManagerCopyDevices(m));
    if(status!=kIOReturnSuccess || devs.count!=1){
        IOHIDManagerClose(m,kIOHIDOptionsTypeNone);
        CFRelease(m);
        return status!=kIOReturnSuccess?status:kIOReturnNoDevice;
    }
    voiceManager=m;
    IOHIDManagerRegisterInputReportCallback(m,report,NULL);
    IOHIDManagerScheduleWithRunLoop(m,CFRunLoopGetMain(),kCFRunLoopCommonModes);
    return kIOReturnSuccess;
}

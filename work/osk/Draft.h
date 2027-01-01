#pragma once
#import <CoreText/CoreText.h>
static NSUInteger anchor;
static CGFloat draftLeft(void){return 56;}
static CGFloat draftWidth(void){return osk_voice(&gBoard).x-draftLeft()-23;}
static CTLineRef draftLine(void){
    NSAttributedString *a=[[NSAttributedString alloc] initWithString:speechText ?: @"" attributes:look(20,ink(),0)];
    return CTLineCreateWithAttributedString((__bridge CFAttributedStringRef)a);
}
static void revealDraft(NSUInteger pos){
    CTLineRef line=draftLine();
    CGFloat x=CTLineGetOffsetForStringIndex(line,pos,NULL);
    CGFloat w=draftWidth();
    scrollX=fmax(0,fmin(scrollX,x-2));
    scrollX=fmax(scrollX,x-w+3);
    CFRelease(line);
    gView.needsDisplay=YES;
}
static NSUInteger draftIndex(CGFloat x){
    CGFloat local=x-draftLeft()+scrollX;
    if(local<=0)return 0;
    CTLineRef line=draftLine();
    CFIndex i=CTLineGetStringIndexForPosition(line,CGPointMake(local,0));
    CFRelease(line);
    if(i==kCFNotFound || i>=speechText.length)return speechText.length;
    return [speechText rangeOfComposedCharacterSequenceAtIndex:i].location;
}
static void selectDraft(CGFloat x,BOOL start){
    NSUInteger i=draftIndex(x);
    if(start)anchor=i;
    anchor=MIN(anchor,speechText.length);
    selection=NSMakeRange(MIN(i,anchor),MAX(i,anchor)-MIN(i,anchor));
    revealDraft(i);
}
static void replaceDraft(NSString *s){
    speechText=[speechText stringByReplacingCharactersInRange:selection withString:s];
    if(!speechText.length){juniorCancelVoice();return;}
    selection=NSMakeRange(selection.location+s.length,0);
    revealDraft(selection.location);
}
static void eraseDraft(void){
    if(!selection.length && selection.location)selection=[speechText rangeOfComposedCharacterSequenceAtIndex:selection.location-1];
    if(selection.length)replaceDraft(@"");
}
static void draftKey(CGEventRef ev){
    if(CGEventGetType(ev)!=kCGEventKeyDown)return;
    int code=(int)CGEventGetIntegerValueField(ev,kCGKeyboardEventKeycode);
    if(CGEventGetFlags(ev)&kCGEventFlagMaskCommand){
        if(code==0){selection=NSMakeRange(0,speechText.length);revealDraft(speechText.length);}
        if(code==8 && selection.length){
            [NSPasteboard.generalPasteboard clearContents];
            [NSPasteboard.generalPasteboard setString:[speechText substringWithRange:selection] forType:NSPasteboardTypeString];
        }
        if(code==9){
            NSString *s=[NSPasteboard.generalPasteboard stringForType:NSPasteboardTypeString];
            if(s.length)replaceDraft([[s componentsSeparatedByCharactersInSet:NSCharacterSet.controlCharacterSet] componentsJoinedByString:@" "]);
        }
        return;
    }
    if(code==0x33){
        eraseDraft();
        return;
    }
    if(code>=0x7b && code<=0x7e){
        NSUInteger i=selection.location;
        if(code==0x7b && !selection.length && i)i=[speechText rangeOfComposedCharacterSequenceAtIndex:i-1].location;
        if(code==0x7c)i=selection.length?NSMaxRange(selection):(i<speechText.length?NSMaxRange([speechText rangeOfComposedCharacterSequenceAtIndex:i]):i);
        if(code==0x7e)i=0;
        if(code==0x7d)i=speechText.length;
        selection=NSMakeRange(i,0);revealDraft(i);return;
    }
    UniChar buf[32];UniCharCount n=0;
    CGEventKeyboardGetUnicodeString(ev,32,&n,buf);
    if(code==0x31)replaceDraft(@" ");
    else if(n && buf[0]>=32 && buf[0]!=127 && !(buf[0]>=0xf700 && buf[0]<=0xf8ff))
        replaceDraft([NSString stringWithCharacters:buf length:n]);
}
// Pinyin commits on a serial queue. Keep its events inside the originating draft.
static BOOL routeDraft(CGEventRef ev){
    NSUInteger ticket=__atomic_load_n(&editTicket,__ATOMIC_ACQUIRE);
    if(!ticket)return NO;
    CFRetain(ev);
    dispatch_async(dispatch_get_main_queue(),^{
        if(ticket==__atomic_load_n(&editTicket,__ATOMIC_ACQUIRE))draftKey(ev);
        CFRelease(ev);
    });
    return YES;
}
static void drawVoiceRow(void){
    OskRect button=osk_voice(&gBoard);
    CGFloat y=button.y+button.h/2, x=button.x+button.w/2;
    NSColor *blue=shade(0x0066db,0x0a69d8);
    BOOL disabled=gSecret || gReading || speech==JKPermission || speech==JKDecoding;
    fill(rect(button),12,disabled?shade(0xdcdde0,0x444444):speech==JKListening?NSColor.systemRedColor:speech==JKStarting?shade(0x0048a5,0x0048a5):blue);
    NSString *icon=gSecret?@"mic.slash":speech==JKReview?@"checkmark":speech==JKListening?@"waveform":speech==JKDenied?@"gearshape.fill":@"mic.fill";
    NSString *label=speech==JKReview?@"填入":speech==JKListening?@"录音中":speech==JKStarting?@"启动中":speech==JKDenied?@"设置":speech==JKDecoding?@"识别中":@"按住说";
    symbol(icon,23,disabled?faint():NSColor.whiteColor,x-33,y);
    text(label,17,disabled?faint():NSColor.whiteColor,x+16,y,0);
    fill(NSMakeRect(OskMargin,button.y,button.x-2*OskMargin,button.h),12,shade(0xffffff,0x39393b));
    if(speech)symbol(@"xmark",18,ink(),30,y);
    if(speech==JKReview){
        clip((OskRect){draftLeft(),button.y,draftWidth(),button.h},0,^{
            CTLineRef line=draftLine();
            CGFloat left=draftLeft()-scrollX;
            CGFloat a=left+CTLineGetOffsetForStringIndex(line,selection.location,NULL);
            CGFloat b=left+CTLineGetOffsetForStringIndex(line,NSMaxRange(selection),NULL);
            CFRelease(line);
            if(selection.length)fill(NSMakeRect(MIN(a,b),y-15,fabs(b-a),30),2,[NSColor.systemBlueColor colorWithAlphaComponent:0.28]);
            [speechText drawAtPoint:NSMakePoint(left,y-13) withAttributes:look(20,ink(),0)];
            fill(NSMakeRect(b,y-14,2,28),1,NSColor.systemBlueColor);
        });
    }else if(speech==JKListening){
        fill(NSMakeRect(draftLeft(),y-6,12,12),6,NSColor.systemRedColor);
        [speechText drawAtPoint:NSMakePoint(draftLeft()+22,y-13) withAttributes:look(20,shade(0xc22520,0xff736b),0)];
    }else{
        NSString *s=speechText ?: (gSecret?@"安全输入":@"语音预览");
        [s drawAtPoint:NSMakePoint(speech?draftLeft():22,y-12) withAttributes:look(18,speech?ink():faint(),0)];
    }
}

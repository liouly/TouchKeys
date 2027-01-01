#pragma once
#import <ApplicationServices/ApplicationServices.h>
#import "BaldurKeys.h"

typedef enum {JKUnknown, JKOutside, JKField} JKHit;
static id jkAttr(AXUIElementRef e, CFStringRef key) {
    CFTypeRef result=NULL;
    if (!e || AXUIElementCopyAttributeValue(e,key,&result)!=kAXErrorSuccess) return nil;
    return CFBridgingRelease(result);
}
static BOOL jkRole(NSString *role, NSString *subrole, NSNumber *enabled, BOOL writable) {
    if(enabled && !enabled.boolValue) return NO;
    if([subrole isEqual:@"AXPasscodeBox"] || [subrole isEqual:@"AXSearchField"] || [subrole isEqual:@"AXSecureTextField"]) return YES;
    if([role isEqual:@"AXTextField"] || [role isEqual:@"AXComboBox"] || [role isEqual:@"AXSearchField"]) return YES;
    return [role isEqual:@"AXTextArea"] && writable;
}
static BOOL jkEditable(AXUIElementRef e, BOOL focused) {
    if(!e) return NO;
    NSString *role=jkAttr(e,kAXRoleAttribute);
    NSNumber *enabled=jkAttr(e,kAXEnabledAttribute);
    if(!role || (enabled && !enabled.boolValue)) return NO;
    if(jkRole(role,jkAttr(e,kAXSubroleAttribute),enabled,NO))return YES;
    Boolean writable=false;
    if(AXUIElementIsAttributeSettable(e,kAXSelectedTextAttribute,&writable)==kAXErrorSuccess && writable)return YES;
    if([role isEqual:@"AXTextArea"]) {
        AXUIElementIsAttributeSettable(e,kAXValueAttribute,&writable);
        if(writable || focused || jkAttr(e,CFSTR("AXInsertionPointLineNumber")))return YES;
    }
    return [jkAttr(e,CFSTR("AXEditable")) boolValue] || jkAttr(e,CFSTR("AXEditableAncestor"))!=nil;
}
static BOOL jkCandidate(NSString *role, NSNumber *enabled, NSNumber *readOnly){
    if(!role || (enabled && !enabled.boolValue) || readOnly.boolValue)return NO;
    return ![@[@"AXButton",@"AXLink",@"AXWindow",@"AXApplication",@"AXWebArea",
        @"AXMenuItem",@"AXCheckBox",@"AXRadioButton",@"AXSlider",@"AXToolbar"] containsObject:role];
}
static id jkField(id focus, pid_t pid, BOOL focused){
    id node=focus;
    for(int depth=0; node && depth<6; depth++){
        AXUIElementRef el=(__bridge AXUIElementRef)node;
        AXUIElementSetMessagingTimeout(el,0.15);
        pid_t owner=0;
        if(AXUIElementGetPid(el,&owner)!=kAXErrorSuccess || owner!=pid)return nil;
        NSString *role=jkAttr(el,kAXRoleAttribute);
        if(!jkCandidate(role,jkAttr(el,kAXEnabledAttribute),jkAttr(el,CFSTR("AXReadOnly"))))return nil;
        if(![role isEqual:@"AXStaticText"] && jkEditable(el,(focused && depth==0) ||
           ([role isEqual:@"AXTextArea"] && [jkAttr(el,kAXFocusedAttribute) boolValue])))return node;
        node=jkAttr(el,kAXParentAttribute);
    }
    return nil;
}
// Only inspect the type and identity of the focused element. Never read its value.
static JKHit jkSystemFocus(pid_t pid,id __autoreleasing *field){
    *field=nil;
    if(pid<=0 || pid==getpid())return JKOutside;
    id sys=CFBridgingRelease(AXUIElementCreateSystemWide());
    AXUIElementRef root=(__bridge AXUIElementRef)sys;
    AXUIElementSetMessagingTimeout(root,0.15);
    id focus=jkAttr(root,kAXFocusedUIElementAttribute);
    *field=jkField(focus,pid,YES);
    if(*field)return JKField;
    AXUIElementRef app=AXUIElementCreateApplication(pid);
    AXUIElementSetMessagingTimeout(app,0.15);
    id local=jkAttr(app,kAXFocusedUIElementAttribute);
    CFRelease(app);
    if(![local isEqual:focus])*field=jkField(local,pid,YES);
    return *field?JKField:(focus || local?JKOutside:JKUnknown);
}
static BOOL jkInside(AXUIElementRef e,CGPoint p) {
    id origin=jkAttr(e,kAXPositionAttribute), size=jkAttr(e,kAXSizeAttribute);
    CGRect frame=CGRectZero;
    if(!origin || !size || CFGetTypeID((__bridge CFTypeRef)origin)!=AXValueGetTypeID() ||
       CFGetTypeID((__bridge CFTypeRef)size)!=AXValueGetTypeID() ||
       !AXValueGetValue((__bridge AXValueRef)origin,kAXValueCGPointType,&frame.origin) ||
       !AXValueGetValue((__bridge AXValueRef)size,kAXValueCGSizeType,&frame.size))return YES;
    return CGRectIsEmpty(frame) || CGRectContainsPoint(CGRectInset(frame,-10,-10),p);
}
static JKHit jkProbe(pid_t pid,CGPoint p) {
    id app=CFBridgingRelease(AXUIElementCreateApplication(pid));
    AXUIElementSetMessagingTimeout((__bridge AXUIElementRef)app,0.15);
    id focus=jkAttr((__bridge AXUIElementRef)app,kAXFocusedUIElementAttribute);
    id field=jkField(focus,pid,YES);
    if(field && jkInside((__bridge AXUIElementRef)field,p))return JKField;
    id system=CFBridgingRelease(AXUIElementCreateSystemWide());
    AXUIElementSetMessagingTimeout((__bridge AXUIElementRef)system,0.15);
    AXUIElementRef under=NULL;
    AXUIElementCopyElementAtPosition((__bridge AXUIElementRef)system,p.x,p.y,&under);
    id node=CFBridgingRelease(under);
    return jkField(node,pid,NO)?JKField:(node || focus?JKOutside:JKUnknown);
}
static OskAnswer jkDecide(JKHit hit,BOOL last,BOOL shown,BOOL automatic) {
    if(hit==JKUnknown)return OskKeep;
    return osk_focus((OskFocus){hit==JKField,hit==JKField,last,shown,automatic});
}

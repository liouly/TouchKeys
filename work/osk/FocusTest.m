#import "Auto.h"
#include <assert.h>
int main(void){
    @autoreleasepool{
        assert(jkRole(@"AXTextField",nil,nil,NO));
        assert(jkRole(@"AXTextArea",nil,@YES,YES));
        assert(jkRole(@"AXComboBox",nil,@YES,NO));
        assert(jkRole(@"AXGroup",@"AXSearchField",nil,NO));
        assert(!jkRole(@"AXTextField",nil,@NO,YES));
        assert(!jkRole(@"AXButton",nil,nil,NO));
        assert(!jkRole(@"AXStaticText",nil,nil,NO));
        assert(jkDecide(JKField,NO,NO,NO)==OskShow);
        assert(jkDecide(JKField,YES,YES,YES)==OskKeep);
        assert(jkDecide(JKOutside,NO,YES,YES)==OskKeep);
        assert(jkDecide(JKOutside,YES,YES,YES)==OskHide);
        assert(jkDecide(JKOutside,YES,YES,NO)==OskKeep);
        assert(jkDecide(JKUnknown,YES,YES,YES)==OskKeep);
        assert(jkCandidate(@"AXTextArea",@YES,nil));
        assert(!jkCandidate(@"AXTextArea",@NO,nil));
        assert(!jkCandidate(@"AXTextArea",@YES,@YES));
        assert(!jkCandidate(@"AXWebArea",@YES,nil));
        assert(!jkCandidate(@"AXLink",@YES,nil));
        assert(!jkCandidate(@"AXButton",@YES,nil));
        assert(!jkCandidate(@"AXTextField",@YES,@YES));
        assert(!jkCandidate(nil,nil,nil));
        assert(!jkCandidate(@"AXSlider",nil,nil));
        id field=nil;
        assert(jkSystemFocus(getpid(),&field)==JKOutside && !field);
        puts("23 checks passed");
    }
}

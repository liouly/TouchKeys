#!/bin/zsh
set -eu
cd "${0:A:h:h}"
app=work/v19/指间键盘.app
sdk=work/sherpa-onnx-v1.12.23-osx-universal2-static-no-tts
[[ -s "$app/Contents/Resources/model.int8.onnx" && -s "$app/Contents/Resources/tokens.txt" ]]
cp packaging/Info.plist "$app/Contents/"
zsh packaging/icon.zsh "$app/Contents/Resources/TouchKeys.icns"
clang -fobjc-arc -O2 -Werror -framework Cocoa -framework Carbon -framework QuartzCore -framework IOKit -framework ApplicationServices \
    work/osk/{Junior,BaldurKeys,BaldurPinyin}.m -I"$sdk/include" "$sdk"/lib/*.a -lc++ -framework Accelerate -framework AVFoundation \
    -framework CoreML -framework CoreMedia -framework AudioToolbox -framework Security -lcurl -Wl,-dead_strip -Wl,-no_warn_duplicate_libraries -o "$app/Contents/MacOS/TouchKeys"
zsh work/sign-junior.zsh "$app"

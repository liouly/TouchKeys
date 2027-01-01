#!/bin/zsh
set -eu
cd "${0:A:h:h}"
sdk=sherpa-onnx-v1.12.23-osx-universal2-static-no-tts
model=sherpa-onnx-sense-voice-zh-en-ja-ko-yue-int8-2024-07-17
app=work/v18/JuniorKeys.app/Contents
mkdir -p "$app/MacOS" "$app/Resources"
fetch_dependency() {
    local file=work/$1.tar.bz2
    if [[ ! -f $file ]]; then
        curl -fL --retry 3 "https://github.com/k2-fsa/sherpa-onnx/releases/download/$2/$1.tar.bz2" -o "$file.part"
        mv "$file.part" "$file"
    fi
    printf '%s  %s\n' "$3" "$file" | shasum -a 256 -c -
    tar -xjf "$file" -C work
}
if [[ ! -d work/$sdk/lib ]]; then
    fetch_dependency "$sdk" v1.12.23 6585223c9c1c3bfc8a0a43cac4f2ed23da32edd5097bc9b64bde33a3ab54ddc0
fi
if [[ ! -s work/$model/model.int8.onnx || ! -s work/$model/tokens.txt ]]; then
    fetch_dependency "$model" asr-models 7d1efa2138a65b0b488df37f8b89e3d91a60676e416f515b952358d83dfd347e
fi
cp packaging/Info.plist "$app/"
cp LICENSE THIRD_PARTY.md packaging/licenses/* work/$model/{model.int8.onnx,tokens.txt} "$app/Resources/"

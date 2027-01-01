#!/bin/zsh
set -eu
out=${1:A}
src=${0:A:h}/TouchKeys.svg
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
icons="$tmp/TouchKeys.iconset"
mkdir "$icons"
sips -s format png "$src" --out "$tmp/master.png" >/dev/null
for size in 16 32 128 256 512; do
    base="$icons/icon_${size}x${size}"
    sips -Z "$size" "$tmp/master.png" --out "$base.png" >/dev/null
    sips -Z "$((size * 2))" "$tmp/master.png" --out "$base@2x.png" >/dev/null
done
iconutil -c icns "$icons" -o "$out"

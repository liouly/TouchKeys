#!/bin/zsh
set -eu
db="$HOME/Library/Keychains/JuniorKeysBuild.keychain-db"
id=D3E2CD415D387342FBE63D54471A545A046B01D9
req="identifier \"local.y700.JuniorKeys\" and certificate leaf = H\"$id\""
app="$1"
[[ "$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")" == local.y700.JuniorKeys ]]
security unlock-keychain -p "$(security find-generic-password -s local.y700.JuniorKeys.Build -a "$USER" -w)" "$db"
trap 'security lock-keychain "$db"' EXIT
codesign --force --sign "$id" --keychain "$db" --timestamp=none -r="designated => $req" "$app"
codesign --verify --strict -R="$req" "$app"

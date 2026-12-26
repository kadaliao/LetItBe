#!/usr/bin/env bash
# 用 App 里同一份着色器渲染图标和小组件素材。改了泥的长相或配色之后跑一遍。
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

BUILD="$(mktemp -d)"
cp Tools/RenderLump.swift "$BUILD/main.swift"
swiftc -O -o "$BUILD/render" LetItBeApp/Core/Mood.swift LetItBeApp/Core/Palette.swift LetItBeApp/Lump/LumpPose.swift "$BUILD/main.swift"
render() { "$BUILD/render" "$@"; }

ICON=LetItBeApp/Assets.xcassets/AppIcon.appiconset
render --mood tired --dark 0 --width 1024 --height 1024 --ss 3 --span 3.75 --x 0.475 --y 0.72 --flatten 0.08 --out "$ICON/icon.png" &
render --mood tired --dark 1 --width 1024 --height 1024 --ss 3 --span 3.75 --x 0.475 --y 0.72 --flatten 0.08 --out "$ICON/icon-dark.png" &
render --mood numb --dark 1 --width 1024 --height 1024 --ss 3 --span 3.75 --x 0.475 --y 0.72 --flatten 0.08 --eye 0 --out "$BUILD/tinted.png" &
wait
sips --matchTo "/System/Library/ColorSync/Profiles/Generic Gray Gamma 2.2 Profile.icc" "$BUILD/tinted.png" --out "$ICON/icon-tinted.png" >/dev/null

for mood in tired numb hide annoyed; do
  SET="LetItBeWidget/Assets.xcassets/Lump-$mood.imageset"
  mkdir -p "$SET"
  render --mood "$mood" --dark 0 --cutout 1 --width 540 --height 270 --ss 3 --span 4.5 --y 0.80 --out "$SET/light.png" &
  render --mood "$mood" --dark 1 --cutout 1 --width 540 --height 270 --ss 3 --span 4.5 --y 0.80 --out "$SET/dark.png" &
  cat > "$SET/Contents.json" <<'JSON'
{
  "images" : [
    { "filename" : "light.png", "idiom" : "universal" },
    { "appearances" : [ { "appearance" : "luminosity", "value" : "dark" } ], "filename" : "dark.png", "idiom" : "universal" }
  ],
  "info" : { "author" : "xcode", "version" : 1 }
}
JSON
done
wait

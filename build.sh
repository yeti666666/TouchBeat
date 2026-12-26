#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
mkdir -p .build/out/cache .build/out/TouchBeat.app/Contents/MacOS .build/out/TouchBeat.app/Contents/Resources
cp BuildResources/Info.plist .build/out/TouchBeat.app/Contents/Info.plist
cp BuildResources/AppIcon.icns .build/out/TouchBeat.app/Contents/Resources/AppIcon.icns
xcrun swiftc -O -module-cache-path .build/out/cache Sources/*.swift -o .build/out/TouchBeat.app/Contents/MacOS/TouchBeat -framework AppKit -framework CoreAudio -framework AVFoundation -framework AudioToolbox -framework Accelerate -framework IOKit -framework ServiceManagement
codesign --force --sign - .build/out/TouchBeat.app
codesign --verify --deep --strict .build/out/TouchBeat.app
print "Built: $PWD/.build/out/TouchBeat.app"

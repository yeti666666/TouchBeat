#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
mkdir -p build/cache build/TouchBeat.app/Contents/MacOS build/TouchBeat.app/Contents/Resources
cp TouchBeat.app/Contents/Info.plist build/TouchBeat.app/Contents/Info.plist
cp -R TouchBeat.app/Contents/Resources/. build/TouchBeat.app/Contents/Resources/
xcrun swiftc -O -module-cache-path build/cache Sources/*.swift -o build/TouchBeat.app/Contents/MacOS/TouchBeat -framework AppKit -framework CoreAudio -framework AVFoundation -framework AudioToolbox -framework Accelerate -framework IOKit -framework ServiceManagement
codesign --force --sign - build/TouchBeat.app
codesign --verify --deep --strict build/TouchBeat.app
print "Built: $PWD/build/TouchBeat.app"

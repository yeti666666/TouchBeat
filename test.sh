#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
mkdir -p .build/test-cache .build/tests
for name in Signal Beat Rhythm Variation Loudness DynamicVariation ChannelsScope; do
  print "Testing $name"
  xcrun swiftc -O -module-cache-path .build/test-cache Sources/Signal.swift "Tests/$name/main.swift" -o ".build/tests/$name" -framework Accelerate
  ".build/tests/$name"
done

print "Testing ExtendedStyles"
xcrun swiftc -O -module-cache-path .build/test-cache Sources/Signal.swift Sources/Styles.swift Sources/ExtendedStyles.swift Tests/ExtendedStyles/main.swift -o .build/tests/ExtendedStyles -framework AppKit -framework Accelerate
.build/tests/ExtendedStyles

print "Testing ExtendedRender"
xcrun swiftc -O -module-cache-path .build/test-cache Sources/Signal.swift Sources/Styles.swift Sources/ExtendedStyles.swift Tests/ExtendedRender/main.swift -o .build/tests/ExtendedRender -framework AppKit -framework Accelerate
.build/tests/ExtendedRender

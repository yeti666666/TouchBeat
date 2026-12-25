#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
mkdir -p build/cache build/tests
for name in Signal Beat Rhythm Variation Loudness DynamicVariation; do
  print "Testing $name"
  xcrun swiftc -O -module-cache-path build/cache Sources/Signal.swift "Tests/$name/main.swift" -o "build/tests/$name" -framework Accelerate
  "build/tests/$name"
done

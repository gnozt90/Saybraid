#!/bin/bash
set -eu
cd "$(dirname "$0")"
mkdir -p .build
sdk="${SDKROOT:-$(xcrun --sdk macosx --show-sdk-path)}"
# The macOS 27 standalone tools can lack the SwiftUI macro plug-in.
if [[ -z "${SDKROOT:-}" && "$sdk" == */CommandLineTools/SDKs/* && -d "${sdk%/*}/MacOSX26.sdk" ]]; then
    sdk="${sdk%/*}/MacOSX26.sdk"
fi
swiftc -sdk "$sdk" -target arm64-apple-macos14.0 -parse-as-library Core.swift Store.swift Picker.swift Handoff.swift MenuReader.swift Discovery.swift Design.swift Tests.swift -o .build/checkConsumer
.build/checkConsumer

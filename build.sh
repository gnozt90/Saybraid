#!/bin/bash
set -eu
cd "$(dirname "$0")"
bundle=Saybraid.app/Contents
mkdir -p "$bundle/MacOS" "$bundle/Resources"
sdk="${SDKROOT:-$(xcrun --sdk macosx --show-sdk-path)}"
# The macOS 27 standalone tools can lack the SwiftUI macro plug-in.
if [[ -z "${SDKROOT:-}" && "$sdk" == */CommandLineTools/SDKs/* && -d "${sdk%/*}/MacOSX26.sdk" ]]; then
    sdk="${sdk%/*}/MacOSX26.sdk"
fi
swiftc -sdk "$sdk" -target arm64-apple-macos14.0 -parse-as-library Core.swift Store.swift Picker.swift Handoff.swift MenuReader.swift Discovery.swift Design.swift App.swift -o "$bundle/MacOS/Saybraid"
cp Info.plist "$bundle/"
if test -f Saybraid.icns; then cp Saybraid.icns "$bundle/Resources/"; fi
codesign --force -s - Saybraid.app
codesign --verify --strict Saybraid.app

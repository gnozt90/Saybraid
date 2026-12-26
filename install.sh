#!/bin/bash
set -eu
cd "$(dirname "$0")"
codesign --verify --strict Saybraid.app
target="$HOME/Applications/Saybraid.app"
mkdir -p "$HOME/Applications"
backup=$(mktemp -d "$HOME/.Trash/Saybraid-previous.XXXXXX")
previous="$target"
if ! test -e "$target" && test -d "$HOME/Applications/Threadline.app"; then
    previous="$HOME/Applications/Threadline.app"
fi
if test -e "$previous"; then
    test "$(plutil -extract CFBundleIdentifier raw "$previous/Contents/Info.plist")" = local.threadline.chat
    swift -e 'import AppKit; for a in NSRunningApplication.runningApplications(withBundleIdentifier:"local.threadline.chat") { _ = a.terminate() }'
    for i in {1..30}; do if ! pgrep -x "Saybraid|Threadline" >/dev/null; then break; fi; sleep .2; done
    if pgrep -x "Saybraid|Threadline"; then exit 1; fi
    mv "$previous" "$backup/"
fi
ditto Saybraid.app "$target"
codesign --verify --strict "$target"
open "$target"

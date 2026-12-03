#!/bin/bash
# Explicit SDK/target fallback when the installed SDK has no eligible destination.
set -eu
cd "$(dirname "$0")/.."
if [[ -x "$HOME/.nvm/versions/node/v24.22.2/bin/node" ]]; then
  export PATH="$HOME/.nvm/versions/node/v24.22.2/bin:/opt/homebrew/bin:$PATH"
fi
case "${1:-}" in
  simulator) sdk=iphonesimulator; derived=ios ;;
  device) sdk=iphoneos; derived=device ;;
  *) echo 'Usage: scripts/build-ios-sdk.sh simulator | device' >&2; exit 2 ;;
esac
npm run typecheck
args=(-configuration Release -sdk "$sdk" "SYMROOT=$PWD/.build/$derived/Build/Products"
  "OBJROOT=$PWD/.build/$derived/Build/Intermediates.noindex" ARCHS=arm64 ONLY_ACTIVE_ARCH=NO)
if [[ "$sdk" == iphoneos ]]; then args+=(CODE_SIGNING_ALLOWED=NO); fi
xcodebuild -project ios/Pods/Pods.xcodeproj -target Pods-PaneFerryRN "${args[@]}" build
xcodebuild -project ios/PaneFerryRN.xcodeproj -target PaneFerryRN "${args[@]}" build

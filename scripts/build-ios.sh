#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
if [[ -x "$HOME/.nvm/versions/node/v24.22.2/bin/node" ]]; then export PATH="$HOME/.nvm/versions/node/v24.22.2/bin:/opt/homebrew/bin:$PATH"; fi
platform="${1:-simulator}"
case "$platform" in
  simulator) destination="${2:+id=$2}"; destination="${destination:-generic/platform=iOS Simulator}"; derived=".build/ios";;
  device) destination="generic/platform=iOS"; derived=".build/device";;
  *) echo 'Usage: scripts/build-ios.sh simulator [UDID] | device' >&2; exit 2;;
esac
npm run typecheck
args=(-workspace ios/PaneFerryRN.xcworkspace -scheme PaneFerryRN -configuration Release -destination "$destination" -derivedDataPath "$derived" -jobs 6)
if [[ "$platform" == device ]]; then args+=(CODE_SIGNING_ALLOWED=NO); fi
xcodebuild "${args[@]}" build

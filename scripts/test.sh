#!/bin/zsh
# Runs the rules-engine tests, then the app tests in the iPhone simulator.
set -euo pipefail
cd "$(dirname "$0")/.."
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
DEVICE="${DEVICE:-iPhone 17 Pro}"

echo "== Rules engine (PitchRules) =="
(cd Packages/PitchRules && swift test 2>&1 | grep -E "✘|Test run with|error:")

echo "== App (simulator: $DEVICE) =="
xcodebuild test -project ArmCarePassport.xcodeproj -scheme ArmCarePassport \
  -destination "platform=iOS Simulator,name=$DEVICE" -derivedDataPath build 2>&1 \
  | grep -E "error:|✘|Test run with|TEST (SUCCEEDED|FAILED)"

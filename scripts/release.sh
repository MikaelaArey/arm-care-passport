#!/bin/zsh
# Archives a Release build and exports an App Store-signed .ipa to build/export.
# Build number = date and time (e.g. 202612081430) so every upload is unique.
# Upload the .ipa with Xcode's Organizer or Transporter, or pass --upload to send it to App Store Connect.
set -euo pipefail
cd "$(dirname "$0")/.."
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
BUILD_NUMBER=$(date +%Y%m%d%H%M)
ARCHIVE=build/ArmCarePassport.xcarchive

./scripts/test.sh

xcodebuild archive -project ArmCarePassport.xcodeproj -scheme ArmCarePassport -configuration Release \
  -destination 'generic/platform=iOS' -archivePath "$ARCHIVE" -allowProvisioningUpdates \
  CURRENT_PROJECT_VERSION="$BUILD_NUMBER" | grep -E "error:|ARCHIVE (SUCCEEDED|FAILED)"

OPTIONS=scripts/ExportOptions.plist
if [[ "${1:-}" == "--upload" ]]; then
  OPTIONS=build/ExportOptions-upload.plist
  sed 's#<string>export</string>#<string>upload</string>#' scripts/ExportOptions.plist > "$OPTIONS"
fi

xcodebuild -exportArchive -archivePath "$ARCHIVE" -exportPath build/export \
  -exportOptionsPlist "$OPTIONS" -allowProvisioningUpdates | grep -E "error:|EXPORT (SUCCEEDED|FAILED)|Upload"

echo "Build $BUILD_NUMBER: $(ls build/export/*.ipa 2>/dev/null || echo uploaded)"

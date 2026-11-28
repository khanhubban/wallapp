#!/bin/bash
# Usage: run-screen-tour.sh <derivedData> <outDir>
set -e
DD=${1:?derivedData}; OUT=${2:?outDir}
cd "$(dirname "$0")"
rm -rf "$DD/Build/Products/Debug-iphonesimulator/wallApp.swiftmodule"
mkdir -p "$OUT"
TEST_RUNNER_SCREEN_TOUR_DIR="$OUT" xcodebuild test -workspace wallApp.xcworkspace -scheme "WallApp - ScreenTour" \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro Max' -derivedDataPath "$DD" CODE_SIGN_IDENTITY=- \
  -only-testing:wallAppUITests/ScreenTourUITests -resultBundlePath "$DD/../tour-$(date +%H%M%S).xcresult"

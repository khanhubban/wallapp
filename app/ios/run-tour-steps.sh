#!/bin/bash
# Usage: run-tour-steps.sh <derivedData> <outDir> "<steps>"   (build once with build-for-testing first)
DD=${1:?derivedData}; OUT=${2:?outDir}; STEPS=${3:?steps}
cd "$(dirname "$0")"; mkdir -p "$OUT"
TEST_RUNNER_SCREEN_TOUR_DIR="$OUT" TEST_RUNNER_TOUR_STEPS="$STEPS" xcodebuild test-without-building \
  -workspace wallApp.xcworkspace -scheme "WallApp - ScreenTour" \
  -destination "platform=iOS Simulator,name=${SIM:-iPhone 17 Pro Max}" -derivedDataPath "$DD" \
  -parallel-testing-enabled NO -only-testing:wallAppUITests/ScreenTourUITests/testSteps 2>&1 | grep -E "error|passed|failed|bad step|no button" | head -20

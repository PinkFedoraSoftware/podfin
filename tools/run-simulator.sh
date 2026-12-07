#!/bin/sh
# Builds Podfin for the iOS Simulator and launches it on an iOS 9.3 device.
# Needs macOS with Xcode 9 or 10 and the iOS 9.3 Simulator runtime (see README).
#
#   tools/run-simulator.sh                  # iPhone 5 (same 320x568 screen as the iPod touch 5th gen)
#   DEVICE_TYPE="iPhone 5s" tools/run-simulator.sh
#   RUNTIME=iOS-10-3 tools/run-simulator.sh # any other installed runtime
set -eu

cd "$(dirname "$0")/.."

RUNTIME="${RUNTIME:-iOS-9-3}"
DEVICE_TYPE="${DEVICE_TYPE:-iPhone 5}"
DEVICE_NAME="Podfin ${DEVICE_TYPE} (${RUNTIME})"
RUNTIME_ID="com.apple.CoreSimulator.SimRuntime.${RUNTIME}"
DEVICE_TYPE_ID="com.apple.CoreSimulator.SimDeviceType.$(echo "$DEVICE_TYPE" | tr ' ' '-')"
BUILD_DIR="build/simulator"
APP="${BUILD_DIR}/Build/Products/Debug-iphonesimulator/Podfin.app"

if ! xcrun simctl list runtimes | grep -q "$RUNTIME_ID"; then
	echo "The ${RUNTIME} Simulator runtime isn't installed." >&2
	echo "In Xcode: Preferences > Components > Simulators, install it, then run this again." >&2
	echo "Installed runtimes:" >&2
	xcrun simctl list runtimes >&2
	exit 1
fi

# Reuse our own device if it exists, otherwise create it.
UDID="$(xcrun simctl list devices | grep -F "$DEVICE_NAME (" | head -n 1 | sed -E 's/.*\(([0-9A-F-]{36})\).*/\1/' || true)"
if [ -z "$UDID" ]; then
	echo "Creating Simulator device: $DEVICE_NAME"
	UDID="$(xcrun simctl create "$DEVICE_NAME" "$DEVICE_TYPE_ID" "$RUNTIME_ID")"
fi

echo "Building Podfin for the Simulator..."
xcodebuild -project Podfin.xcodeproj -scheme Podfin -configuration Debug \
	-sdk iphonesimulator -destination "id=$UDID" -derivedDataPath "$BUILD_DIR" \
	-quiet build || { echo "Build failed. Open Podfin.xcodeproj in Xcode to see the errors." >&2; exit 1; }

xcrun simctl boot "$UDID" 2>/dev/null || true   # already booted is fine
open -a Simulator --args -CurrentDeviceUDID "$UDID"
xcrun simctl install "$UDID" "$APP"
xcrun simctl launch "$UDID" net.jeremedia.podfin
echo "Podfin is running in the Simulator ($DEVICE_NAME)."

#!/usr/bin/env bash
# Theos's patched iPhoneOS10.3 SDK drops armv7-only exports from libobjc's stub,
# so 32-bit links fail on objc_msgSend_stret (used for struct returns like CGRect/CMTime).
# This adds them back. Safe to run more than once.
set -euo pipefail
: "${THEOS:?Set THEOS to your Theos install}"
TBD="$THEOS/sdks/iPhoneOS10.3.sdk/usr/lib/libobjc.A.tbd"
[[ -f "$TBD" ]] || { echo "Missing $TBD; install the iPhoneOS10.3 SDK first" >&2; exit 1; }
if grep -q "_objc_msgSend_stret" "$TBD"; then
	echo "libobjc stub already patched"
	exit 0
fi
cp "$TBD" "$TBD.orig"
# Insert an armv7/armv7s export block just before the YAML document end marker.
awk '
	/^\.\.\.$/ {
		print "  - archs:                [ armv7, armv7s ]"
		print "    symbols:              [ _objc_msgSend_stret, _objc_msgSendSuper_stret,"
		print "                            _objc_msgSendSuper2_stret ]"
	}
	{ print }
' "$TBD.orig" > "$TBD"
echo "Patched $TBD"

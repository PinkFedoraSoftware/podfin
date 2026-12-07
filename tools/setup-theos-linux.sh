#!/usr/bin/env bash
# Installs Theos, L1ghtmann's Linux iOS toolchain, and the iPhoneOS 10.3 SDK into $THEOS.
# Works on Arch Linux (reference, checked in CI) and Ubuntu 24.04, x86_64.
# Arch:   sudo pacman -S --needed git curl xz make perl rsync zip ncurses
# Ubuntu: sudo apt-get install -y git curl xz-utils make perl rsync zip
set -euo pipefail
THEOS="${THEOS:-$HOME/theos}"
export THEOS
[[ -d "$THEOS" ]] || git clone --recursive https://github.com/theos/theos.git "$THEOS"
if [[ ! -x "$THEOS/toolchain/linux/iphone/bin/clang" ]]; then
	mkdir -p "$THEOS/toolchain"
	curl -sL "https://github.com/L1ghtmann/llvm-project/releases/latest/download/iOSToolchain-$(uname -m).tar.xz" \
		| tar -xJf - -C "$THEOS/toolchain/"
fi
if [[ ! -d "$THEOS/sdks/iPhoneOS10.3.sdk" ]]; then
	tmp="$(mktemp -d)"
	git clone -q --depth 1 --filter=blob:none --sparse https://github.com/theos/sdks.git "$tmp/sdks"
	git -C "$tmp/sdks" sparse-checkout set iPhoneOS10.3.sdk
	mkdir -p "$THEOS/sdks"
	cp -a "$tmp/sdks/iPhoneOS10.3.sdk" "$THEOS/sdks/"
	rm -rf "$tmp"
fi
"$(dirname "$0")/patch-sdk.sh"
echo "Theos ready at $THEOS. Add 'export THEOS=$THEOS' to your shell profile."

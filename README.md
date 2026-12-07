# Podfin

A Jellyfin music player for the iPod touch 5th gen (iOS 9.3.5, 32-bit armv7, jailbroken).

This is the toolchain spike: a single screen that signs in, lists 50 random songs, and streams
them with AVPlayer through Jellyfin's universal audio endpoint. It has background audio and
lock-screen controls. The full plan lives in the project's plan doc.

## Build (Linux or WSL)

```sh
sudo apt-get install -y git curl xz-utils make perl rsync fakeroot
export THEOS=~/theos
tools/setup-theos-linux.sh      # Theos + Linux iOS toolchain + iPhoneOS 10.3 SDK, patched for armv7
make package FINALPACKAGE=1     # -> packages/net.jeremedia.podfin_<version>_iphoneos-arm.deb
```

CI runs the same steps on every push (`.github/workflows/build.yml`) and uploads the .deb.

On macOS, install Theos with its official installer, then add the iPhoneOS 10.3 SDK and run
`tools/patch-sdk.sh`. That path is untested so far; Linux is the reference build.

### Why the 10.3 SDK and not 9.3

Theos's iPhoneOS 9.3 SDK uses old stub files that the current linker treats as simulator
libraries, so links fail. The 10.3 SDK still has armv7 stubs, and the deployment target stays
at iOS 9.0 (`TARGET := iphone:clang:10.3:9.0`). `-Wunguarded-availability` turns any use of an
iOS 10 API into a build error. `tools/patch-sdk.sh` restores the armv7-only
`objc_msgSend_stret` exports that Theos's SDK strips, and the app links `libgcc_s.1` for the
armv7 SjLj unwinder.

## Install on the iPod

1. Jailbreak iOS 9.3.5 (EverPwnage), then install OpenSSH and AppSync Unified from Cydia.
2. Either copy the .deb over and run `dpkg -i`, or let Theos do it:
   `export THEOS_DEVICE_IP=<ipod-ip>; make package install`.

### TLS

iOS 9 doesn't trust Let's Encrypt's ISRG Root X1. Before signing in over HTTPS, open the
root certificate (https://letsencrypt.org/certs/isrgrootx1.der, plus isrg-root-x2.der for an
ECDSA certificate) in Safari on the iPod and install the profile. If streaming fails, the app
shows the NSURLError code; -1202 means the certificate still isn't trusted.

# Podfin

A Jellyfin music player for the iPod touch 5th gen (iOS 9.3.5, 32-bit armv7, jailbroken).

Podfin looks and behaves like the stock iOS 9 Music app:

- Sign in with your server address, username and password. The session is kept in the Keychain.
- Tabs for Playlists, Artists, Albums, Songs and Settings, with artwork and paged lists.
- Settings: Dark Mode, which library tab opens first, account details and Sign Out.
- Album and playlist track lists, with Shuffle.
- A mini player above the tab bar, and a full Now Playing screen with scrubbing, volume,
  Repeat (off, all, one) and Shuffle.
- Background audio, lock-screen and headphone controls.
- Playback is reported to Jellyfin, so play counts and "now playing" show on the server.

Streams use Jellyfin's universal audio endpoint: MP3, AAC and ALAC play as stored, and anything
else (FLAC, Opus) is transcoded to 320 kbps MP3. Seeking a transcoded song restarts the stream
at the new position.

## Build on Arch Linux

```sh
sudo pacman -S --needed git curl xz make perl rsync zip ncurses
export THEOS=~/theos
tools/setup-theos-linux.sh      # Theos + Linux iOS toolchain + iPhoneOS 10.3 SDK, patched for armv7
make package FINALPACKAGE=1     # -> packages/net.jeremedia.podfin_<version>.ipa
```

CI builds the same way in an Arch Linux container on every push (`.github/workflows/build.yml`)
and uploads the .ipa as a build artifact.

macOS is not a supported build host: current Xcode dropped armv7 and iOS 9 targets, so Theos on
macOS Tahoe would need an old toolchain (untested). Build on Arch, or download the .ipa from CI.

### Why the 10.3 SDK and not 9.3

Theos's iPhoneOS 9.3 SDK uses old stub files that the current linker treats as simulator
libraries, so links fail. The 10.3 SDK still has armv7 stubs, and the deployment target stays
at iOS 9.0 (`TARGET := iphone:clang:10.3:9.0`). `-Wunguarded-availability` turns any use of an
iOS 10 API into a build error. `tools/patch-sdk.sh` restores the armv7-only
`objc_msgSend_stret` exports that Theos's SDK strips, and the app links `libgcc_s.1` for the
armv7 SjLj unwinder.

## Install on the iPod

The .ipa is fakesigned with ldid, so the iPod needs AppSync Unified to accept it.

1. Jailbreak iOS 9.3.5 (EverPwnage), then install AppSync Unified from Cydia.
2. Install the .ipa from your computer over USB with libimobiledevice, which works on Arch
   (`sudo pacman -S ideviceinstaller`) and macOS (`brew install ideviceinstaller`):
   `ideviceinstaller -i packages/net.jeremedia.podfin_<version>.ipa`.
   Legacy iOS Kit's "Sideload IPA" option also works.

### TLS

iOS 9 doesn't trust Let's Encrypt's ISRG Root X1. Before signing in over HTTPS, open the
root certificate (https://letsencrypt.org/certs/isrgrootx1.der, plus isrg-root-x2.der for an
ECDSA certificate) in Safari on the iPod and install the profile. If streaming fails, the app
shows the NSURLError code; -1202 means the certificate still isn't trusted.

## App icon

`tools/make-icon.py` (needs Pillow) draws the icon and writes every iOS 9 size into
`Resources/` (`Icon-60@2x/@3x`, `Icon-40`, `Icon-Small`) plus 512/1024 px artwork in `icon/`.
Edit the colours or shapes in the script and rerun it; `--preview` also writes a 1024 px
`icon-preview.png`. iOS rounds the corners itself, so the PNGs are square and opaque.

DISCLAIMER 1: This project was just for my own use, not really intended to be useful for most people.
DISCLAIMER 2: This project was made using Claude CLI.
DISCLAIMER 3: This project is not affiliated with the Jellyfin project or Apple Inc. 

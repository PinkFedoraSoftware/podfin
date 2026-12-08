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
To preview the app on a Mac, use the Simulator project below.

### Why the 10.3 SDK and not 9.3

Theos's iPhoneOS 9.3 SDK uses old stub files that the current linker treats as simulator
libraries, so links fail. The 10.3 SDK still has armv7 stubs, and the deployment target stays
at iOS 9.0 (`TARGET := iphone:clang:10.3:9.0`). `-Wunguarded-availability` turns any use of an
iOS 10 API into a build error. `tools/patch-sdk.sh` restores the armv7-only
`objc_msgSend_stret` exports that Theos's SDK strips, and the app links `libgcc_s.1` for the
armv7 SjLj unwinder.

## Run in the iOS 9.3 Simulator (Mac)

`Podfin.xcodeproj` builds the same `Sources/` for the Simulator, so you can try the app on a
Mac without the iPod. It's only for the Simulator; the .ipa for the iPod still comes from the
Arch build above.

### 1. Install Xcode

Use **Xcode 10.1** on macOS High Sierra 10.13.6 (or **Xcode 9.4.1** on 10.13.2 to 10.13.5).
Newer Xcode can't run the iOS 9 Simulator.

1. Sign in at <https://developer.apple.com/download/all/> with a free Apple ID and search for
   "Xcode 10.1" (or 9.4.1). Download the `.xip`.
2. Double-click the `.xip` to expand it, and move `Xcode.app` to `/Applications`.
3. Open Xcode once, accept the licence and let it install its components.
4. In Terminal: `sudo xcode-select -s /Applications/Xcode.app`

### 2. Install the iOS 9.3 Simulator runtime

1. In Xcode, open **Xcode > Preferences > Components**.
2. Under **Simulators**, click the download button next to **iOS 9.3 Simulator** and wait for
   it to finish (about 1 GB).
3. Check it's there: `xcrun simctl list runtimes` should list `iOS 9.3`.

If iOS 9.3 isn't offered in your Xcode's list, Xcode 9.4.1 offers it.

### 3. Run Podfin

From the repository folder in Terminal:

```sh
tools/run-simulator.sh
```

This creates an "iPhone 5" Simulator on iOS 9.3 (same 320x568 screen as the iPod touch 5th
gen), builds Podfin, installs it and opens it. Run it again after you change the code.

Or in Xcode: open `Podfin.xcodeproj`, pick **Podfin > iPhone 5 (9.3)** in the toolbar's
device menu (add one in **Window > Devices and Simulators > Simulators > +** if it's missing),
and press **Run** (⌘R).

### Simulator notes

- **HTTPS:** the iOS 9.3 Simulator has the same old root certificates as the iPod, so it
  doesn't trust Let's Encrypt. Download <https://letsencrypt.org/certs/isrgrootx1.der> on the
  Mac and drag it onto the Simulator window, then tap **Install** in the profile that opens.
  Without it, sign-in fails with error -1202.
- Audio plays through the Mac's speakers. Lock-screen controls can be checked with
  **Hardware > Lock** in the Simulator.
- The Simulator runs Intel (i386/x86_64) code, not armv7, so a few device-only problems
  won't show here. Check on the iPod before calling something done.
- After adding or removing a file in `Sources/`, regenerate the project with
  `python3 tools/gen-xcodeproj.py` (the Theos build picks up new files on its own).
  A GitHub Actions check (`simulator.yml`) builds the project with current Xcode whenever it
  changes.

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

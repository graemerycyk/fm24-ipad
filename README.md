# FM24 on iPad

Run the Mac edition of **Football Manager 2024** locally on an iPad. Each player builds and signs a private copy on an Apple silicon Mac, then transfers it and the game data over USB. The iPad runs the game without streaming from the Mac.

**Experimental · iPad only.** You need your own licensed copy of **FM24 for Mac from Steam, version 24.4.2 (build 2081827)**. The build checks that exact executable. Keep a backup of your career on the Mac and test with a disposable save first.

[Platform support](#platform-support) · [Device support](#device-support) · [Requirements](#requirements) · [Play](#6-play) · [Backups](#7-back-up-ipad-saves) · [Renewal](#updates-renewal-and-removal) · [Troubleshooting](#troubleshooting)

## Platform support

[Desktop FM24 runs on Windows and macOS](https://support.sega.com/hc/en-us/articles/19393074935313-Getting-Started). **Building and installing the iPad version requires an Apple silicon Mac.**

| Platform | Role in this project |
| --- | --- |
| Apple silicon Mac (M1 or later) | Build, sign and install the app using full Xcode, the iOS SDK and the supported Mac edition of FM24. |
| Intel Mac | Unsupported for setup. The build scripts require a native arm64 shell. |
| Windows | Unsupported for setup. The Windows executable cannot replace the Mac game bundle (`fm.app`). |
| Linux | Unsupported for setup. The build uses Xcode and Apple’s signing tools on macOS. |
| iPad | Runs the game locally after installation. See [tested devices](#device-support). |

**After installation**, you can disconnect the USB cable. The Mac does not need to stay on while you play. You’ll need it again for [signing renewal](#updates-renewal-and-removal), updates and [USB save backups](#7-back-up-ipad-saves). Starting the app from a fully closed state with USB disconnected remains unverified.

## First installation

1. **[Prepare the Mac](#1-prepare-the-mac).** Download and extract the source ZIP or clone this repository. Install full Xcode and launch your own copy of FM24 on the Mac once.
2. **[Pair and sign](#2-pair-the-ipad-and-create-a-signing-project).** Connect your iPad by USB, enable Developer Mode and build an empty iOS app in Xcode using your own Apple Account. This provides the signing details for your device.
3. **[Build FM24](#3-build-the-app).** Run the build script with the path to the empty app. It creates a separate, signed `FM24.app` on your Mac.
4. **[Install and copy the data](#4-install-over-usb).** Install `FM24.app` on the iPad, then copy your Mac game’s `data` folder into `Documents/data` before the first launch.
5. **[Play](#6-play).** Open FM24 in landscape. Start a career or [import a local save](#5-import-a-local-save). Saves stay on the iPad until you copy them back.

**What you can share.** This repository contains source code, configuration templates and synthetic tests. It includes no prebuilt app, game executable, graphics, icon artwork, databases, saves or signing profiles. Keep your generated app, game data and signing files private. Use the tools only where you have permission to do so.

## Device support

Both tests used the same **11-inch iPad Pro (2nd generation, 2020, A12Z, Wi-Fi + Cellular)**. Setup uses USB and requires no cellular subscription.

| Device | Status | What was verified |
| --- | --- | --- |
| 11-inch iPad Pro, 2nd generation, Wi-Fi + Cellular · iPadOS 26.6.1 | Tested | Opened a local Mac career and reached the dashboard. |
| Same iPad · iPadOS 27.2.1 | Tested | Opened the Dressing Room at half-time, completed a match, returned to the league screen and saved locally. |
| Wi-Fi-only version of the same iPad Pro | Untested | No device results yet. |
| Other iPads, including M-series iPad Pro and iPad Air, iPad mini and standard iPad | Untested | Compatibility and performance are unknown. |
| iPhone and iPhone Duo | Unsupported and untested | The app targets iPad only. |

The build targets iPadOS 17 and later. Only the two versions above have been tested. Testing used private development builds with temporary diagnostics that are omitted from this repository.

## What works

- **Controls.** Touch, scrolling and on-screen keyboard entry worked on the test iPad.
- **Match play.** A full match completed with **Low** graphics, **2D** match view and **Goals Only** replays. The match returned to 2D after a 3D goal replay.
- **Saves.** A USB copy of an imported career matched the Mac original byte for byte. Two USB reads of the post-match save had identical SHA-256 checksums.
- **Known issue.** A goal-line technology replay froze on High graphics and iPadOS recorded GPU page faults. That specific sequence remains unverified on Low.
- **Still to verify.** Advancing to the next day, reloading the post-match save and long sessions.

## Requirements

- An Apple silicon Mac running a native arm64 shell. The build was developed with full Xcode 27.2, its iOS SDK and the bundled Python 3. No extra Python packages are needed.
- A physical iPad, a USB data cable and an Apple Account set up for device signing in Xcode.
- **Free Personal Team signing** is untested with this project. Apple [limits these provisioning profiles to seven days](https://developer.apple.com/help/account/basics/about-your-developer-account). Plan to [renew the installation](#updates-renewal-and-removal) weekly if you use this option.
- The stock Steam Mac release above. Launch it on the Mac first. Leave `fm.app` and its sibling `data` directory together. A different storefront, modified executable or another FM release may fail the version check.
- Free space for a temporary build on the Mac and for the app, game data and saves on the iPad. The tested installation’s data folder alone used about 4.8 GiB. Check your own folder sizes in step 1 and leave extra room for saves.

## 1. Prepare the Mac

Get a local checkout or extract the source ZIP. Open Terminal in the folder containing `build.sh`. Keep this Terminal tab open for the following commands. Replace example paths and identifiers with your own. Keep the Xcode project, game and backups outside this folder.

Install and open Xcode, finish first-launch setup and install iOS platform support if prompted. In **Xcode → Settings → Locations**, select the full Xcode installation for Command Line Tools.

```sh
uname -m
xcodebuild -version
xcrun --sdk iphoneos --show-sdk-version
xcrun devicectl --version
bash test.sh
```

Look for `arm64` and `Source checks passed.` The tests use temporary fixtures, compile the Objective-C sources and check texture decoding and the CPU fallback. They do not read a game, use a signing key or connect to a device. For an additional colour and transparency check, run `bash test.sh --metal` on the Mac. It decodes synthetic blocks and checks the pixels read back from the GPU.

Set the location of your Steam game. For a custom Steam library, use **Steam → Library → Football Manager 2024 → Manage → Browse local files** to find the folder.

```sh
export FM24_HOME="$HOME/Library/Application Support/Steam/steamapps/common/Football Manager 2024"
du -sh "$FM24_HOME/fm.app" "$FM24_HOME/data"
```

If either path is missing, correct `FM24_HOME` before continuing.

## 2. Pair the iPad and create a signing project

1. Add your Apple Account in Xcode. Choose **File → New → Project → iOS → App** and create an empty app outside the repository. Use a name such as `TabletBuild` and your own organization identifier. Reserve the resulting bundle identifier exclusively for this installation.
2. Connect the unlocked iPad by USB. Confirm **Trust** on both devices if prompted. In the new Xcode project, select your physical iPad as the run destination so pairing begins.
3. On the iPad, open **Settings → Privacy & Security → Developer Mode**. Enable it, restart and confirm after unlocking. See [Apple’s Developer Mode guide](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device/).
4. Under **Signing & Capabilities** in Xcode, select your team and **Automatically manage signing**. Keep the default capabilities. Let Xcode register the iPad and resolve any signing issues. [Apple’s signing guide](https://developer.apple.com/documentation/xcode/distributing-apps-to-your-development-devices) explains device registration.
5. Choose **Product → Build** with the Debug configuration. **Do not run the empty app on your iPad.** It uses the same bundle identifier as your personal FM24 build and could replace it.
6. Find the product under **Products** in Xcode and choose **Show in Finder**, or open **Product → Show Build Folder in Finder** and navigate to `Products/Debug-iphoneos`. Locate the development `.app`. Keep this project for future renewals.

## 3. Build the app

Set `development` to the absolute path of the Xcode-built product. Dragging the file into Terminal after typing `development=` is a convenient way to enter it. If macOS prompts for Keychain access, confirm that the request is from the expected signing tool.

```sh
development="/absolute/path/to/Debug-iphoneos/TabletBuild.app"
bid=$(plutil -extract CFBundleIdentifier raw "$development/Info.plist")
printf 'Dedicated bundle identifier is %s\n' "$bid"
bash build.sh "$development"
```

Check the identifier against your dedicated Xcode project. The tool checks the Mac executable, profile, signing identity and six ARM64 code sections. Only proceed if the last line says **Verified private device build at** followed by a path ending in `/FM24.app`.

The build runs in a private temporary directory on the Mac. It reads the app icon from your Mac installation, builds a UIKit compatibility layer and signs the result locally. The app contains licensed content and an embedded device profile. **Never send it to anyone or attach it to an issue.**

## 4. Install over USB

Run `xcrun devicectl list devices`. Use the **Identifier** of your paired iPad. Set `app` to the exact path printed in step 3. Keep the product name `FM24.app` unchanged because the game uses that path to locate its data.

**Updating an existing installation?** Back up your saves with [step 7](#7-back-up-ipad-saves) first. Check that the identifier and team match the installed copy. Finish saving and close the game before updating.

```sh
device="YOUR_PAIRED_IPAD_IDENTIFIER"
app="/private/tmp/REPLACE_WITH_BUILD_DIRECTORY/FM24.app"
test -n "$bid" &&
  test "$(plutil -extract CFBundleIdentifier raw "$app/Info.plist")" = "$bid" &&
  codesign --verify --deep --strict "$app" &&
  xcrun devicectl device install app --device "$device" --timeout 180 "$app"
```

Check the installation result before proceeding. Inspect the app's Documents folder.

```sh
xcrun devicectl device info files --device "$device" \
  --domain-type appDataContainer --domain-identifier "$bid" \
  --subdirectory Documents --no-recurse
```

On **first installation**, copy just the game installation's `data` directory into the app. If an in-place update already has a complete `Documents/data` directory, skip the copy. A previous interrupted transfer needs to finish successfully before you launch.

```sh
xcrun devicectl device copy to --device "$device" --timeout 1800 \
  --domain-type appDataContainer --domain-identifier "$bid" \
  --source "$FM24_HOME/data" --destination Documents/data
```

Wait for the transfer to finish. Launch **FM24** on the iPad in landscape orientation. Startup can take a minute. Complete the first-run screens yourself. You can start a new career or bring over a local save.

## 5. Import a local save

This step is optional. On the Mac, use **Save Game As** to make a local copy if your career is in Steam Cloud. Keep the original safe. On the iPad, let the game reach its menu once so it creates its folders, then close it after saving any progress.

Set `games` to the path **inside the app container**.

```sh
games="Library/Application Support/Sports Interactive/Football Manager 2024/games"
xcrun devicectl device info files --device "$device" \
  --domain-type appDataContainer --domain-identifier "$bid" \
  --subdirectory "$games" --no-recurse
```

Replace the example Mac filename with your own. The command creates a new, uniquely named iPad copy. The Mac save remains in place. If the folder listing failed, resolve that first.

```sh
save="$HOME/$games/YourCareer.fm"
imported="Imported-$(uuidgen).fm"
test -s "$save" &&
  xcrun devicectl device copy to --device "$device" --timeout 600 \
    --domain-type appDataContainer --domain-identifier "$bid" \
    --source "$save" --destination "$games/$imported" &&
  printf 'Choose %s in Load Game\n' "$imported"
```

Open **Load Game → FM 24** and choose the imported file. If you see a blank Create Manager form, use **Discard and Exit** only if you have no edits to keep. Select the **FM 24** tab if the game initially shows the FM 23 panel. Use **Save Game As** with a new name to preserve the original import.

## 6. Play

**Recommended match settings on the A12Z** — use **Low** graphics, **2D** match view and **Goals Only** replays. A full match completed with these settings. The goal-line technology replay that froze on High remains unverified on Low. Save before kick-off.

**Screen timeout.** FM24 keeps the screen awake while active, including in menus and during matches without taps. Switch away from FM24 or lock the iPad manually when you take a break. The app leaves the iPad’s Auto-Lock setting unchanged.

| Action | Gesture |
| --- | --- |
| Click a control | Tap once |
| Drag a scrollbar | Press and drag its thumb with one finger |
| Scroll a panel | Swipe with two fingers over the panel |
| Enter text | Tap the field, then tap the keyboard button at bottom right |
| Dismiss the keyboard | Tap **Done** |

**Saves stay local.** No Steam Cloud sync is provided. Before relying on the iPad away from home, try loading a disposable career, playing a match, saving under a new name, quitting, disconnecting USB and reopening the new save. Retain the Mac original until you have verified your backups.

## 7. Back up iPad saves

Wait for saving to finish. Connect and unlock the iPad. If you reopened Terminal, set `device` from `xcrun devicectl list devices` and set `bid` to the exact bundle identifier from your Xcode project. The command below creates a fresh backup directory on the Mac every time.

```sh
games="Library/Application Support/Sports Interactive/Football Manager 2024/games"
backup=$(mktemp -d "$HOME/Documents/FM24-backup.XXXXXXXX") &&
  xcrun devicectl device copy from --device "$device" --timeout 900 \
    --domain-type appDataContainer --domain-identifier "$bid" \
    --source "$games" --destination "$backup/games" &&
  ls -lh "$backup/games"
```

Check that the expected files and sizes are present. To verify a freshly imported file in the same Terminal session, run `cmp "$save" "$backup/games/$imported"` before changing that file in-game. A successful comparison produces no output. For new progress, test loading a **copy** of the backup on the Mac. To restore a file, use its backup path as `save` in step 5.

## Updates, renewal and removal

- **Renew without deleting the app.** [Back up the iPad saves](#7-back-up-ipad-saves). Rebuild the dedicated Xcode project for the same iPad with the same team and bundle identifier and a fresh profile. Repeat [step 3](#3-build-the-app) and [step 4](#4-install-over-usb) to update in place. Skip the data transfer if the complete `Documents/data` folder is still present.
- When switching to another iPad, repeat the pairing and signing steps for the new device. Transfer the game data and import the latest backed-up save. Keep the old iPad intact until the new copy loads.
- After installation you can remove the generated `fm24-ipad.…` temporary build folder on the Mac. Keep the source, dedicated signing project and backups. Removing the iPad app may delete all its local saves.

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| Missing iOS SDK or `devicectl` | Select full Xcode, finish first-launch setup and install iOS platform support. |
| Unsupported executable | Check the release and installation folder. The checksum deliberately limits this build to the tested Mac executable. |
| Missing profile or signing error | Rebuild for the connected physical device in Debug. Check the Apple account, team, certificate, profile validity and registered device in Xcode. |
| App stops during startup | Verify `Documents/data` directly under the correct bundle identifier. A nested `data/data` folder is the wrong layout. Some Mac system dialogs are unsupported and can stop the app. |
| Save missing | Confirm the game created the local games folder. Check the bundle identifier and list the folder using step 5. If the file exists, try the FM 24 tab or **Browse**. |
| Exit when entering the Dressing Room | Check that your build includes the compact texture decoder. Lower the in-game graphics quality if memory warnings persist. Report the match view and transition where it happened. |
| Goal-line replay freezes | Start with **Low** graphics and choose **Goals Only** in [match settings](https://community.sports-interactive.com/sigames-manual/football-manager-2024/playing-a-match-r4966/). Save before kick-off. If a replay freezes again, try turning off automatic replays. A 2D match can still show a separate goal-line sequence. |
| Black screen, crash or incorrect rendering | Record the game build, iPad model, iPadOS version and last working screen. Test with a disposable save before risking progress. |

## How it works

The build reads the original Mac installation and stages a separate copy. It selects the arm64 code, updates Mach-O platform and library references, and builds libraries for macOS interfaces that are missing on iPadOS. UIKit supplies the window, touch events and keyboard. Metal compatibility code handles selected texture formats and storage modes. Older CPUs can use a fallback for the EOR3 instruction.

On devices without native BC texture support, the decoder uploads CPU data in strips of up to 64 rows. It uses 16-bit colour for eligible linear BC1, BC2 and BC3 textures at least 512 pixels wide and tall. This halves their decoded size and preserves the dimensions and mip levels. Subtle gradients can show banding. Smaller textures and sRGB textures retain full precision.

The verification step compares the `__TEXT,__text` section of each of six native components against its original arm64 code. Headers, library references, packaging and signatures change. The comparison checks executable code bytes only.

The compatibility layer implements a subset of desktop behaviour. Some calls return placeholders. Online services and multiplayer are unverified. A Foundation URL protocol rejects requests routed through it, and other networking paths may still operate. The build supplies no store credentials or licence emulation.

## Contributing and privacy

For a device report, include the iPad model and generation, iPadOS version, FM24 build, graphics and replay settings, and the furthest point you reached. For example, say whether you reached the menu, loaded a save, completed a match or reloaded a new save. For a bug, add short reproduction steps and a redacted error message. Never post saves, profiles, certificates, account details, paths containing user names, device identifiers, screenshots of private data, raw build logs or game content. Review both the diff and the staged file list before committing. The ignore file allows only the intended source paths. Add a new source path there deliberately if you extend the project.

## Credits and licence

Maintained by [@graemerycyk](https://github.com/graemerycyk). The compatibility tools and UIKit bridge build on [Ross Fisher’s macos-on-ios-public, revision c2562a3](https://github.com/zorrobyte/macos-on-ios-public/tree/c2562a333d4de4c08da4ceb4a4f1485bddb84e04). The original [MIT licence](LICENSE) is included.

This is an independent community project. Sports Interactive, SEGA, Apple and Valve have no affiliation with it. Product names identify the software and hardware involved. The repository licence covers the source tools only. The game and other third-party content remain subject to their own terms.

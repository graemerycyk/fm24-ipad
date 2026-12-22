# FM24 on iPad

Play the full Mac edition of Football Manager 2024 locally on iPad. You’ll need a Mac for setup and signing renewals.

## Install with Touchline (recommended)

**[Download Touchline for Mac](https://github.com/graemerycyk/touchline/releases/latest/download/Touchline.zip)** · [Setup guide](https://github.com/graemerycyk/touchline#first-install) · [Licence](https://github.com/graemerycyk/touchline/blob/main/LICENSE)

**Touchline is the preferred way to install FM24 on your iPad.** It builds and installs your Steam copy without Terminal or an Xcode project. You’ll need an Apple silicon Mac running macOS 14 or later and full Xcode. Pair over USB, trust the Mac and enable Developer Mode. You can then use the same Wi-Fi network. USB is faster and more reliable for checking free space.

On a fresh install, review your FM24 saves under **Choose**. Touchline finds local Mac files, cached Steam Cloud copies and saves from completed Touchline backups. If a save is missing, use **Save Game As** on the Mac to create a local copy. There’s no live Steam Cloud sync.

Already installed? Close FM24 and use **Saves → Copy saves to iPad…**. Updates back up iPad saves to your Mac. Choose an iCloud Drive folder in **Setup** for an extra copy.

For a manual install, follow steps 1–4 below.

## Requirements

- Your own unmodified **FM24 for Mac on Steam, version 24.4.2 (build 2081827)**. Open it once on the Mac and quit. Only this build is supported.
- An Apple silicon Mac with full Xcode and the iOS SDK, an Apple Account and a USB data cable. Windows and Linux are unsupported.
- An iPad with iPadOS 17 or later. Allow **6 GB free on the iPad** plus space for saves. iPhone is unsupported.

Check your signing expiry before travelling. Apple’s [free Personal Team profiles](https://developer.apple.com/help/account/basics/about-your-developer-account/) expire after seven days. We haven’t tested this option.

## Recommended match settings

**Low graphics · 2D match view · Goals Only replays**

FM24 ran very well on an **11-inch iPad Pro (2nd generation, A12Z)** running iPadOS 27.2.1. We finished a match on Low. A goal-line replay froze on High.

**Save before and after matches.** Older iPads have less memory available. If iPadOS closes FM24 during a match, restart the game between matches. Other iPads remain untested.

## 1. Set up signing for a manual install

1. Add your Apple Account in Xcode. Under **Xcode → Settings → Locations → Command Line Tools**, select the full Xcode installation.
2. Connect the unlocked iPad by USB. Trust the Mac and pair the iPad with Xcode. Enable [Developer Mode](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device) under **Settings → Privacy & Security** on the iPad. Restart and confirm.
3. In Xcode, choose **File → New → Project → iOS → App**. Name it `TabletBuild` and give it a unique bundle identifier reserved for FM24. In **Signing & Capabilities**, select your team and automatic signing.
4. Select the physical iPad and choose **Product → Build**. Under **Products**, reveal `TabletBuild.app` in Finder. Use the **Debug-iphoneos** build. Avoid **Run**, which can replace an existing game installation.

Keep the project for renewal. Extract the source ZIP or clone this repo. Open Terminal in the folder containing `build.sh`. Replace example paths, run commands in the same tab and stop on errors.

## 2. Build FM24

Set `FM24_HOME` to the folder containing both `fm.app` and `data`. Adjust the default Steam path if needed. Replace the example path with the full path to `TabletBuild.app`.

```sh
export FM24_HOME="$HOME/Library/Application Support/Steam/steamapps/common/Football Manager 2024"
development="/path/to/Debug-iphoneos/TabletBuild.app"
bid=$(plutil -extract CFBundleIdentifier raw "$development/Info.plist")
bash build.sh "$development"
```

Copy the `FM24.app` path printed after **Verified private device build at**. Keep the app’s name unchanged.

## 3. Install over USB

Keep the iPad unlocked. If updating, [back up your saves](#back-up-and-renew) and quit FM24 first.

```sh
xcrun devicectl list devices
```

Use your iPad’s **Identifier** and the generated app path.

```sh
device="YOUR_IPAD_IDENTIFIER"
app="/private/tmp/fm24-ipad.XXXXXXXX/FM24.app"
test -n "$bid" &&
  test "$(plutil -extract CFBundleIdentifier raw "$app/Info.plist")" = "$bid" &&
  codesign --verify --deep --strict "$app" &&
  xcrun devicectl device install app --device "$device" --timeout 180 "$app"
```

**Before first launch**, wait for installation to succeed, then copy the game data. Skip this on renewal if the complete `Documents/data` folder is already present.

```sh
xcrun devicectl device copy to --device "$device" --timeout 1800 \
  --domain-type appDataContainer --domain-identifier "$bid" \
  --source "$FM24_HOME/data" --destination Documents/data
```

Wait for the copy to finish. Open FM24 in landscape and complete the first-run screens. If startup fails, check the data is directly in `Documents/data` without a second nested `data` folder.

## 4. Play

Tap to click, drag with one finger and scroll lists with two. To type, tap a field, then the bottom-right keyboard button. Tap **Done** to close the keyboard. The screen stays awake while the game is active.

Saves are local. Steam Cloud sync is unavailable. Before travelling, disconnect USB, enable Airplane Mode and test launching, saving, quitting and reloading a copy of your career.

## Import a save

Reach the main menu once, then close FM24 in the app switcher. For a cloud career, use **Save Game As** on the Mac to create a local copy. Replace the example filename below. The import gets a fresh name.

```sh
games="Library/Application Support/Sports Interactive/Football Manager 2024/games"
save="$HOME/$games/YourCareer.fm"
imported="Imported-$(uuidgen).fm"
test -s "$save" &&
  xcrun devicectl device copy to --device "$device" --timeout 600 \
    --domain-type appDataContainer --domain-identifier "$bid" \
    --source "$save" --destination "$games/$imported" &&
  printf 'Choose %s in Load Game\n' "$imported"
```

Open **Load Game → FM 24**, choose the imported copy and save under a new name. Keep the original until the new save reloads.

## Back up and renew

Save and quit FM24, connect the unlocked iPad and run the following. If you reopened Terminal, set `device` to the iPad identifier and `bid` to your Xcode bundle identifier first.

```sh
games="Library/Application Support/Sports Interactive/Football Manager 2024/games"
backup=$(mktemp -d "$HOME/Documents/FM24-backup.XXXXXXXX") &&
  xcrun devicectl device copy from --device "$device" --timeout 900 \
    --domain-type appDataContainer --domain-identifier "$bid" \
    --source "$games" --destination "$backup/games" &&
  ls -lh "$backup/games"
```

Check the files in the new backup folder under Documents. To restore one, use its path as `save` above.

For renewal, rebuild the signing app with the **same team and bundle identifier**. Repeat steps 2 and 3 to update in place. **Deleting the app can erase all local saves.**

## Credits and licence

Free for [non-commercial use](LICENSE). Commercial use of covered contributions requires a written licence from [@graemerycyk](https://github.com/graemerycyk) and agreed credit.

Based on [Ross Fisher’s macos-on-ios-public](https://github.com/zorrobyte/macos-on-ios-public/tree/c2562a333d4de4c08da4ceb4a4f1485bddb84e04) under the [MIT licence](LICENSES/MIT.txt). Unofficial project. Keep game files, signed apps, profiles and saves private.

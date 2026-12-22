# <img src="Resources/AppIcon.png" alt="Mint computer with open eyes" width="72" height="72" align="middle"> SleepSwitch

Keep your Mac awake for a long-running job, then let it sleep again from the menu bar. SleepSwitch also controls lid-triggered sleep on supported MacBooks.

[Download the Mac app](https://github.com/tim0120/SleepSwitch/releases/latest) · [Report an issue](https://github.com/tim0120/SleepSwitch/issues) · [MIT license](LICENSE)

**macOS 14 Sonoma or later · Apple Silicon and Intel · No dependencies**

<img src="Resources/MenuBar.png" alt="Sleep blocked shows a solid computer with open eyes. Sleep allowed shows an outlined computer with closed eyes. Both are shown in light and dark menu bars." width="452">

**Option-click** the computer to toggle sleep blocking. Click normally to open the menu.

## Install

1. Download `SleepSwitch-<version>-universal.dmg` from [Releases](https://github.com/tim0120/SleepSwitch/releases/latest). A ZIP is also available.
2. Open the DMG and drag **SleepSwitch.app** onto **Applications**. For a ZIP, extract it and move the app into Applications.
3. Open SleepSwitch. Look for a small computer in the menu bar.

The current download uses an **ad hoc signature** and **has not been notarized by Apple**. macOS may block its first launch. If you trust the release, attempt to open it, then go to **System Settings → Privacy & Security → Open Anyway**. See [Apple's instructions](https://support.apple.com/en-us/102445).

You can also [build from source](#build-from-source). `SHA256SUMS.txt` accompanies each download so you can verify the downloaded files with `shasum -a 256 -c SHA256SUMS.txt` when both packages are in the same folder.

## Use

- Choose **Block Sleep** or **Restore Normal Sleep** from the menu, or press **Control–Option–Command–S** from anywhere.
- While sleep is blocked, choose **Remind Me in an Hour**. SleepSwitch checks the setting again in an hour and shows a single alert only if sleep is still blocked. The reminder never changes power settings.
- The menu shows **Cancel Reminder** with the scheduled time. Restoring normal sleep or quitting SleepSwitch also cancels the reminder.
- A **solid screen with open eyes** means sleep is blocked. An **outlined screen with closed eyes** means the Mac is allowed to sleep.
- The eyes blink once when the setting changes. With Reduce Motion enabled, the icon switches instantly.
- Hover over the computer to read the setting. SleepSwitch checks it at launch, when the Mac wakes, when you open the menu, and when you toggle sleep.
- Three dots indicate the initial status check. While a change is pending, the last known face stays visible. A question mark means SleepSwitch couldn't read the setting, so toggling is disabled.

Changing the setting requires administrator authentication. The app first tries a noninteractive `sudo` command; without the optional passwordless rule, it shows the macOS administrator prompt. SleepSwitch needs no Accessibility permission and contains no analytics, updater, or network requests.

**Sleep blocking persists after quitting, logging out, or restarting.** Restore normal sleep before putting a MacBook in a bag. Blocking sleep can drain the battery and cause heat buildup. Hardware and macOS behavior can vary; this is a system sleep switch and does not separately keep the display lit.

## What it changes

SleepSwitch invokes only these power-setting commands:

```sh
/usr/bin/pmset -a disablesleep 1  # Block system sleep
/usr/bin/pmset -a disablesleep 0  # Restore normal sleep
```

`-a` applies the setting on battery and AC power. It reads state using `pmset -g`. macOS omits `SleepDisabled` when no override has been saved; readable live settings without that override indicate the default, normal sleep. This follows Apple's [pmset implementation](https://github.com/apple-oss-distributions/PowerManagement/blob/main/pmset/pmset.m) and [power-setting implementation](https://github.com/apple-oss-distributions/PowerManagement/blob/main/pmconfigd/PMSettings.m).

The app does not automatically undo the setting when it quits. To restore sleep without the app:

```sh
sudo /usr/bin/pmset -a disablesleep 0
```

## Optional setup

The download's `Extras` folder includes these scripts. In a source checkout, they are under `Scripts`.

### Toggle without repeated password prompts

```sh
./Scripts/install-passwordless-toggle.sh
```

This asks for administrator approval once and installs `/etc/sudoers.d/sleepswitch`, granting your current macOS user only these exact commands:

```sudoers
<your-user> ALL=(root) NOPASSWD: /usr/bin/pmset -a disablesleep 0, /usr/bin/pmset -a disablesleep 1
```

Any process running as that user can then invoke those two commands without a password. This optional rule covers one user; installing it again replaces the existing rule. Remove it with `./Scripts/uninstall-passwordless-toggle.sh`.

### Open at login

In System Settings, use **General → Login Items & Extensions → Open at Login** to add the installed app. Alternatively:

```sh
./Scripts/install-launch-agent.sh /Applications/SleepSwitch.app
```

The script creates `~/Library/LaunchAgents/io.github.tim0120.SleepSwitch.plist` for your account and starts the app. With no argument it searches `/Applications`, then `~/Applications`. It also replaces the original personal version's login entry when upgrading. Remove the entry with `./Scripts/uninstall-launch-agent.sh`.

## Build from source

Install Apple's Command Line Tools (`xcode-select --install`) with Swift 6 or newer, then:

```sh
git clone https://github.com/tim0120/SleepSwitch.git
cd SleepSwitch
./Scripts/test.sh
./Scripts/build-app.sh
open build/SleepSwitch.app
```

The status and reminder tests need no third-party packages or full Xcode installation. Build both CPU architectures with `./Scripts/build-app.sh universal`. Create the release DMG, ZIP, and checksums with `./Scripts/package-release.sh`. See [release instructions](Docs/RELEASING.md) for signing and notarization.

The built app supports a read-only diagnostic:

```sh
build/SleepSwitch.app/Contents/MacOS/SleepSwitch --status
```

## Command line

```sh
./Scripts/sleep-switch status
./Scripts/sleep-switch block
./Scripts/sleep-switch normal
./Scripts/sleep-switch toggle
```

The CLI uses `sudo` and respects the same optional passwordless rule.

## Uninstall

Restore normal sleep, remove any optional login entry and passwordless rule, quit SleepSwitch, and move the app to Trash. Deleting the app does not restore sleep or remove optional setup.

## Contribute

Issues and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md) and the [changelog](CHANGELOG.md). SleepSwitch is available under the [MIT license](LICENSE).

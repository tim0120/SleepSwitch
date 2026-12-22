# Changelog

## Unreleased

- `sleep-switch toggle` now explains why it refuses to toggle when the sleep status is unavailable, instead of exiting silently.

## 0.2.4 — 2026-12-21

- Fixed Option-click on macOS 27 when the menu bar forwards a click without its modifier keys. Regular clicks still open the menu.

## 0.2.3 — 2026-12-21

- Replaced the moon and slash with a computer that opens its eyes when sleep is blocked and closes them when sleep is allowed.
- Option-click the computer to toggle sleep blocking directly. A regular click opens the menu.
- Choose **Remind Me in an Hour** for a single alert if sleep is still blocked. The reminder never changes the setting.
- The face stays visible while a change is pending and blinks once when confirmed. Reduce Motion keeps changes instant.
- Added distinct indicators for the initial check and unavailable settings, plus clearer tooltips and VoiceOver labels.
- The menu bar icon refreshes when the Mac wakes.

## 0.2.2 — 2026-10-07

- Centered the crescent itself across the app, repository, and menu bar icons.
- Kept the moon in the same position when switching sleep states.

## 0.2.1 — 2026-10-07

- Standardized the app, repository, and menu bar icons using one shared vector mark.
- Replaced overlapping moon outlines with a clean crescent and separated slash that remains clear at small sizes.

## 0.2.0 — 2026-10-06

First open-source release.

- MIT license, installation guide, and contribution instructions.
- Universal macOS app, ZIP and drag-to-Applications DMG with checksums.
- Portable optional login scripts and an app icon.
- Build verification in GitHub Actions and optional Developer ID signing and notarization.
- Strict parsing of sleep status; unavailable or invalid settings cannot trigger a toggle.
- Correctly recognizes fresh macOS defaults before a sleep override has been saved.
- About panel explaining persistent system sleep behavior and a read-only `--status` diagnostic.

## 0.1.0

- Original personal menu bar utility, global shortcut, CLI, and optional passwordless toggle.

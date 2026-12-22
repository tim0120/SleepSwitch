import AppKit
import Carbon
import Foundation
import SleepSwitchCore
import SleepSwitchIcon

private enum PowerChangeResult {
    case success
    case failure(String)
}

private enum Shell {
    struct Result {
        let output: String
        let status: Int32
    }

    static func run(_ executable: String, _ arguments: [String]) throws -> Result {
        let process = Process()
        let pipe = Pipe()

        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.standardOutput = pipe
        process.standardError = pipe

        try process.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        let output = String(data: data, encoding: .utf8) ?? ""
        return Result(output: output, status: process.terminationStatus)
    }
}

private final class SleepPowerController {
    func readStatus() -> SleepStatus {
        do {
            let result = try Shell.run("/usr/bin/pmset", ["-g"])
            guard result.status == 0 else {
                return .unknown(result.output.trimmingCharacters(in: .whitespacesAndNewlines))
            }

            return SleepStatus.parse(result.output)
        } catch {
            return .unknown(error.localizedDescription)
        }
    }

    func setSleepBlocked(_ blocked: Bool) -> PowerChangeResult {
        let value = blocked ? "1" : "0"
        let passwordlessResult = runPasswordlessPmset(value: value)
        if passwordlessResult.status == 0 {
            return .success
        }

        let command = "/usr/bin/pmset -a disablesleep \(value)"
        let script = #"do shell script "\#(escapeForAppleScript(command))" with administrator privileges"#

        do {
            let result = try Shell.run("/usr/bin/osascript", ["-e", script])
            if result.status == 0 {
                return .success
            }

            let message = result.output.trimmingCharacters(in: .whitespacesAndNewlines)
            return .failure(message.isEmpty ? "pmset failed with status \(result.status)." : message)
        } catch {
            return .failure(error.localizedDescription)
        }
    }

    private func runPasswordlessPmset(value: String) -> Shell.Result {
        do {
            return try Shell.run("/usr/bin/sudo", ["-n", "/usr/bin/pmset", "-a", "disablesleep", value])
        } catch {
            return Shell.Result(output: error.localizedDescription, status: 1)
        }
    }

    private func escapeForAppleScript(_ text: String) -> String {
        text
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
    }
}

@MainActor
private final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, NSGestureRecognizerDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let iconAnimator = SleepIconAnimator()
    private let menu = NSMenu()
    private let statusMenuItem = NSMenuItem(title: "Checking sleep status...", action: nil, keyEquivalent: "")
    private let toggleMenuItem = NSMenuItem(title: "Toggle Sleep Blocker", action: #selector(toggleSleepBlocked), keyEquivalent: "s")
    private let reminderMenuItem = NSMenuItem(title: "Remind Me in an Hour", action: #selector(toggleReminder), keyEquivalent: "")
    private let controller = SleepPowerController()

    private var reminder = SleepReminder()
    private var reminderTimer: Timer?
    private var hotKeyRef: EventHotKeyRef?
    private var isChanging = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        configureStatusItem()
        configureMenu()
        registerHotKey()
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(didWake(_:)), name: NSWorkspace.didWakeNotification, object: nil
        )
        refreshStatus()
    }

    func applicationWillTerminate(_ notification: Notification) {
        reminderTimer?.invalidate()
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
        }
    }

    func menuWillOpen(_ menu: NSMenu) {
        refreshStatus()
    }

    private func configureStatusItem() {
        statusItem.button?.imagePosition = .imageOnly
        let quickToggle = NSClickGestureRecognizer(target: self, action: #selector(toggleSleepBlocked))
        quickToggle.delegate = self
        statusItem.button?.addGestureRecognizer(quickToggle)
        setIcon(.checking, label: "Checking sleep status…")
    }

    // Decline ordinary clicks on mouse-down so AppKit can track the menu immediately.
    func gestureRecognizer(_ gestureRecognizer: NSGestureRecognizer, shouldAttemptToRecognizeWith event: NSEvent) -> Bool {
        event.type == .leftMouseDown &&
            event.modifierFlags.intersection([.option, .command, .control, .shift, .function]) == .option
    }

    private func setIcon(_ icon: SleepSwitchIcon, label: String, detail: String? = nil) {
        guard let button = statusItem.button else { return }
        iconAnimator.show(icon, on: button)
        let title = "SleepSwitch — \(label)"
        let hint: String?
        switch icon {
        case .normal: hint = "Option-click to block sleep."
        case .blocked: hint = "Option-click to restore normal sleep."
        case .checking, .unknown: hint = nil
        }
        let help = [hint, detail].compactMap { $0 }.joined(separator: "\n")
        button.toolTip = help.isEmpty ? title : title + "\n" + help
        button.setAccessibilityLabel(title)
        button.setAccessibilityHelp(help.isEmpty ? nil : help)
    }

    private func configureMenu() {
        statusMenuItem.isEnabled = false

        toggleMenuItem.target = self
        toggleMenuItem.keyEquivalentModifierMask = [.control, .option, .command]
        reminderMenuItem.target = self
        menu.autoenablesItems = false

        // Status refreshes automatically in menuWillOpen, so no manual
        // refresh item; utility shortcuts stay out of the status menu.
        menu.delegate = self
        menu.addItem(statusMenuItem)
        menu.addItem(.separator())
        menu.addItem(toggleMenuItem)
        menu.addItem(reminderMenuItem)
        menu.addItem(.separator())
        let aboutItem = NSMenuItem(title: "About SleepSwitch", action: #selector(showAbout), keyEquivalent: "")
        aboutItem.target = self
        menu.addItem(aboutItem)
        menu.addItem(NSMenuItem(title: "Quit SleepSwitch", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))

        statusItem.menu = menu
    }

    @objc private func didWake(_ notification: Notification) {
        refreshStatus()
    }

    private func refreshStatus() {
        guard !isChanging else { return }
        renderStatus(controller.readStatus())
    }

    @objc private func toggleReminder() {
        guard !isChanging else { return }
        let status = controller.readStatus()
        if reminder.deadline == nil {
            reminder.schedule(if: status)
        } else {
            reminder.cancel()
        }
        renderStatus(status)
    }

    @objc private func reminderFired(_ timer: Timer) {
        reminderTimer = nil
        refreshStatus()
    }

    private func updateReminder(for status: SleepStatus) {
        let shouldRemind = reminder.shouldRemind(for: status)
        reminderMenuItem.isEnabled = !isChanging
        reminderMenuItem.isHidden = !status.isBlocked && reminder.deadline == nil

        if let deadline = reminder.deadline {
            let time = deadline.formatted(date: .omitted, time: .shortened)
            reminderMenuItem.title = "Cancel Reminder (\(time))"
            guard reminderTimer == nil else { return }
            let timer = Timer(fireAt: deadline, interval: 0, target: self, selector: #selector(reminderFired(_:)),
                              userInfo: nil, repeats: false)
            RunLoop.main.add(timer, forMode: .default)
            reminderTimer = timer
            return
        }

        reminderTimer?.invalidate()
        reminderTimer = nil
        reminderMenuItem.title = "Remind Me in an Hour"
        if shouldRemind {
            NSApp.activate(ignoringOtherApps: true)
            showAlert(
                title: "Sleep is still blocked",
                body: "To allow your Mac to sleep, choose Restore Normal Sleep in the SleepSwitch menu.",
                style: .informational
            )
        }
    }

    @objc private func toggleSleepBlocked() {
        guard !isChanging else { return }

        let currentStatus = controller.readStatus()
        if case .unknown(let message) = currentStatus {
            renderStatus(currentStatus)
            showAlert(title: "Sleep status unavailable", body: message)
            return
        }
        let shouldBlock = !currentStatus.isBlocked
        // A fresh block must not inherit a reminder after an external restore.
        if currentStatus == .normal { reminder.cancel() }

        isChanging = true
        toggleMenuItem.isEnabled = false
        reminderMenuItem.isEnabled = false
        let action = shouldBlock ? "Blocking sleep…" : "Restoring normal sleep…"
        statusMenuItem.title = action
        toggleMenuItem.title = "Waiting for admin confirmation…"
        setIcon(.checking, label: action)

        let result = controller.setSleepBlocked(shouldBlock)
        isChanging = false
        refreshStatus()
        if case .failure(let message) = result {
            showAlert(title: "SleepSwitch could not toggle sleep", body: message)
        }
    }

    private func renderStatus(_ status: SleepStatus) {
        statusMenuItem.title = status.menuTitle
        toggleMenuItem.isEnabled = !isChanging

        switch status {
        case .blocked:
            toggleMenuItem.title = "Restore Normal Sleep"
            setIcon(.blocked, label: "Sleep blocked", detail: "Sleep stays blocked after you quit SleepSwitch.")
        case .normal:
            toggleMenuItem.title = "Block Sleep"
            setIcon(.normal, label: "Sleep allowed")
        case .unknown(let message):
            toggleMenuItem.title = "Sleep Status Unavailable"
            setIcon(.unknown, label: "Sleep status unavailable", detail: message)
            toggleMenuItem.isEnabled = false
        }
        updateReminder(for: status)
    }

    @objc private func showAbout() {
        NSApp.orderFrontStandardAboutPanel(options: [
            .credits: NSAttributedString(string: "Free and open source • MIT license\nhttps://github.com/tim0120/SleepSwitch\n\nSleepSwitch changes a system-wide power setting. Restore Normal Sleep before putting your Mac in a bag. Quitting the app does not restore sleep.")
        ])
        NSApp.activate(ignoringOtherApps: true)
    }

    private func registerHotKey() {
        let eventTarget = GetApplicationEventTarget()
        let hotKeyID = EventHotKeyID(signature: OSType(0x53575357), id: 1)
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: OSType(kEventHotKeyPressed))

        InstallEventHandler(
            eventTarget,
            { _, _, _ in
                Task { @MainActor in
                    AppDelegate.current?.toggleSleepBlocked()
                }
                return noErr
            },
            1,
            &eventType,
            nil,
            nil
        )

        let modifiers = UInt32(cmdKey | optionKey | controlKey)
        let sKeyCode: UInt32 = 1
        let status = RegisterEventHotKey(sKeyCode, modifiers, hotKeyID, eventTarget, 0, &hotKeyRef)

        if status != noErr {
            showAlert(title: "SleepSwitch hotkey unavailable", body: "Control-Option-Command-S could not be registered.")
        }
    }

    private func showAlert(title: String, body: String, style: NSAlert.Style = .warning) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = body
        alert.alertStyle = style
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    private static weak var current: AppDelegate?

    override init() {
        super.init()
        Self.current = self
    }
}

// Read-only diagnostics for build/release checks; never change power settings.
if CommandLine.arguments.contains("--status") {
    let status = SleepPowerController().readStatus()
    print(status.menuTitle)
    if case .unknown(let message) = status {
        fputs("\(message)\n", stderr)
        exit(1)
    }
} else {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    withExtendedLifetime(delegate) {
        app.run()
    }
}

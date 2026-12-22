import AppKit

@main
struct StatusItemClickTests {
    static func main() {
        typealias Flags = NSEvent.ModifierFlags
        func toggles(_ type: NSEvent.EventType? = .leftMouseDown,
                     event: Flags = [], live: Flags = [], buttons: Int = 1) -> Bool {
            StatusItemClick.shouldToggle(type: type, eventFlags: event, liveFlags: live, pressedButtons: buttons)
        }

        // macOS 27 sends a primary down event with empty flags even when
        // Option is held. Older systems include Option on the event itself.
        precondition(toggles(live: .option))
        precondition(toggles(event: .option))
        precondition(toggles(live: [.option, .capsLock], buttons: 0))
        precondition(!toggles())
        precondition(!toggles(.rightMouseDown, event: .option, buttons: 2))
        precondition(!toggles(live: .option, buttons: 2))
        precondition(!toggles(.leftMouseUp, live: .option))
        precondition(!toggles(.keyDown, live: .option))
        precondition(!toggles(nil, live: .option))
        for other: Flags in [.control, .command, .shift, .function] {
            precondition(!toggles(live: [.option, other]))
            precondition(!toggles(event: [.option, other], live: .option))
        }
        print("Passed menu bar click checks.")
    }
}

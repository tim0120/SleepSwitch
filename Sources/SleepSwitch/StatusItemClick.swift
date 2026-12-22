import AppKit

enum StatusItemClick {
    // macOS 27 can deliver a synthesized mouse-down with no modifier flags.
    // Check the live modifiers at the time of the action, before showing a menu.
    static func shouldToggle(
        type: NSEvent.EventType?,
        eventFlags: NSEvent.ModifierFlags,
        liveFlags: NSEvent.ModifierFlags,
        pressedButtons: Int
    ) -> Bool {
        // A secondary click can also arrive as a synthesized primary click.
        guard type == .leftMouseDown, pressedButtons & ~1 == 0 else { return false }
        let modifiers: NSEvent.ModifierFlags = [.option, .command, .control, .shift, .function]
        let flags = eventFlags.intersection(modifiers)
        return (flags.isEmpty ? liveFlags.intersection(modifiers) : flags) == .option
    }

    @MainActor
    static func handle(_ item: NSStatusItem, menu: NSMenu, toggle: () -> Void) {
        guard let button = item.button, item.menu == nil else { return }
        let event = NSApp.currentEvent
        if shouldToggle(type: event?.type, eventFlags: event?.modifierFlags ?? [],
                        liveFlags: NSEvent.modifierFlags, pressedButtons: NSEvent.pressedMouseButtons) {
            toggle()
            return
        }

        // A permanently attached menu takes priority over the button action.
        // Let AppKit track this menu normally, then restore the click handler.
        item.menu = menu
        defer { item.menu = nil }
        button.performClick(nil)
    }
}

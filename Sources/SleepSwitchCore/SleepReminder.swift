import Foundation

/// A single, opt-in reminder for the current period of blocked sleep.
public struct SleepReminder: Sendable {
    public private(set) var deadline: Date?

    public init() {}

    public mutating func schedule(if status: SleepStatus, now: Date = .now) {
        guard status.isBlocked, deadline == nil else { return }
        deadline = now.addingTimeInterval(60 * 60)
    }

    public mutating func cancel() {
        deadline = nil
    }

    /// Consume the reminder before displaying it, even if wake and timer events coincide.
    /// An unreadable setting at the deadline must never be reported as blocked.
    public mutating func shouldRemind(for status: SleepStatus, now: Date = .now) -> Bool {
        guard let deadline else { return false }
        guard status == .normal || now >= deadline else { return false }
        cancel()
        return status.isBlocked
    }
}

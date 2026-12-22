import Foundation

// Compiled with the actual core source by Scripts/test.sh. No test framework or
// full Xcode installation is required, and no power settings are changed.
let cases: [(String, SleepStatus, String)] = [
    ("System-wide power settings:\n SleepDisabled\t\t1\nCurrently in use:\n sleep 0 (sleep prevented by another app)\n", .blocked, "system setting takes priority over idle sleep timer"),
    ("System-wide power settings:\n SleepDisabled 0\nCurrently in use:\n sleep 0\n", .normal, "zero idle sleep timer does not mean system sleep is blocked"),
    ("\tdisablesleep\t1\r\n", .blocked, "alternate setting key and CRLF"),
    (" SLEEPDISABLED   0 ", .normal, "case and whitespace"),
    ("Currently in use:\n standby 1\n sleep 20\n displaysleep 10\n", .normal, "fresh macOS defaults without a saved system override"),
    ("Currently in use:\n sleep 0 (sleep prevented by another app)\n", .normal, "an idle-sleep assertion does not enable the system switch"),
    ("Currently in use:\n", .unknown("pmset output did not include SleepDisabled."), "truncated live settings are not defaults"),
    ("sleep 0", .unknown("pmset output did not include SleepDisabled."), "missing system setting"),
    ("SleepDisabled 2", .unknown("pmset reported an unexpected sleep value: 2."), "invalid value cannot imply normal sleep"),
    ("Currently in use:\n sleep 20\n SleepDisabled 2\n", .unknown("pmset reported an unexpected sleep value: 2."), "invalid explicit override takes priority over defaults"),
    ("SleepDisabled", .unknown("pmset reported a sleep setting without a value."), "truncated output"),
    ("", .unknown("pmset output did not include SleepDisabled."), "empty output")
]
for (input, expected, scenario) in cases {
    let actual = SleepStatus.parse(input)
    guard actual == expected else {
        FileHandle.standardError.write(Data("FAIL: \(scenario): expected \(expected), got \(actual)\n".utf8))
        exit(1)
    }
}
print("Passed \(cases.count) sleep-status checks without changing power settings.")

// Advance a simulated clock without waiting an hour or touching pmset.
let start = Date(timeIntervalSinceReferenceDate: 100_000)
let early = start.addingTimeInterval(3_599)
let due = start.addingTimeInterval(3_600)
let late = due.addingTimeInterval(60)
let unreadable = SleepStatus.unknown("read failed")
var reminder = SleepReminder()
precondition(!reminder.shouldRemind(for: .blocked, now: late), "Opt-in only")
for status in [SleepStatus.normal, unreadable] {
    reminder.schedule(if: status, now: start)
    precondition(reminder.deadline == nil, "Only confirmed blocking can start a reminder")
}

reminder.schedule(if: .blocked, now: start)
precondition(reminder.deadline == due, "Deadline must be exactly one hour from the click")
precondition(!reminder.shouldRemind(for: .blocked, now: early), "Never remind early")
precondition(!reminder.shouldRemind(for: unreadable, now: early), "No alert on a transient read failure")
precondition(reminder.deadline == due, "Refreshes must not move the deadline")
precondition(reminder.shouldRemind(for: .blocked, now: due), "Remind if still blocked")
precondition(reminder.deadline == nil && !reminder.shouldRemind(for: .blocked, now: late), "Only once")

for status in [SleepStatus.normal, unreadable] {
    reminder.schedule(if: .blocked, now: start)
    precondition(!reminder.shouldRemind(for: status, now: due), "Require positive confirmation at delivery")
    precondition(reminder.deadline == nil, "Do not deliver a stale reminder later")
}
reminder.schedule(if: .blocked, now: start)
precondition(!reminder.shouldRemind(for: .normal, now: early), "Restoring sleep cancels the reminder")
precondition(!reminder.shouldRemind(for: .blocked, now: due), "Reblocking must not revive it")
reminder.schedule(if: .blocked, now: start)
reminder.cancel()
precondition(!reminder.shouldRemind(for: .blocked, now: due), "Respect manual cancellation")
reminder.schedule(if: .blocked, now: start)
precondition(reminder.shouldRemind(for: .blocked, now: late), "Handle a delayed timer or wake")
precondition(!reminder.shouldRemind(for: .blocked, now: late), "Wake and timer cannot both notify")
print("Passed reminder scheduling, delivery, suppression, and cancellation checks.")

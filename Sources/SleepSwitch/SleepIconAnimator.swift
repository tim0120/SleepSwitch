import AppKit
import SleepSwitchIcon

@MainActor
final class SleepIconAnimator {
    private var target: SleepSwitchIcon?
    private var openness: CGFloat?
    private var animation: Task<Void, Never>?

    func show(_ icon: SleepSwitchIcon, on button: NSButton) {
        // Only use dots at startup. During a toggle, keep the last face visible
        // until the system confirms a change, even if authorization takes time.
        if icon == .checking && target != nil { return }
        guard target != icon else { return }
        target = icon
        animation?.cancel()
        animation = nil

        let end: CGFloat
        switch icon {
        case .checking:
            button.image = icon.image()
            return
        case .unknown:
            openness = nil
            button.image = icon.image()
            return
        case .normal: end = 0
        case .blocked: end = 1
        }

        guard let start = openness, start != end, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
            openness = end
            button.image = icon.image()
            return
        }

        // Retarget from the last displayed frame if a second toggle interrupts a blink.
        let began = ContinuousClock.now
        let duration = Duration.milliseconds(280)
        animation = Task { [weak self, weak button] in
            while !Task.isCancelled, let self, let button {
                let now = ContinuousClock.now
                let t = (now - began) / duration
                if t >= 1 || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                    self.openness = end
                    button.image = icon.image()
                    self.animation = nil
                    return
                }
                // The renderer already eases the eyelids and screen fill.
                let progress = start + (end - start) * t
                self.openness = progress
                button.image = SleepSwitchIcon.normal.image(transitioningTo: .blocked, progress: progress)
                let nextFrame = min(now + .milliseconds(16), began + duration)
                try? await Task.sleep(until: nextFrame, tolerance: .milliseconds(1))
            }
        }
    }
}

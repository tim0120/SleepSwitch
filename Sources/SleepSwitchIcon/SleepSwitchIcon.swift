import AppKit

/// The screen fill conveys the setting even when the eyes are hard to see.
/// All states share the same 18-point grid, with the origin at the top left.
public enum SleepSwitchIcon: Sendable {
    case blocked, normal, checking, unknown

    public func image(
        size: CGFloat = 18,
        color: NSColor = .black,
        template: Bool = true
    ) -> NSImage {
        image(transitioningTo: self, progress: 1, size: size, color: color, template: template)
    }

    /// Supply linear progress. The screen and eyelids ease independently.
    public func image(
        transitioningTo target: SleepSwitchIcon,
        progress: CGFloat,
        size: CGFloat = 18,
        color: NSColor = .black,
        template: Bool = true
    ) -> NSImage {
        let openness: CGFloat
        switch (self, target) {
        case (.normal, .blocked): openness = progress
        case (.blocked, .normal): openness = 1 - progress
        default: openness = target == .blocked ? 1 : 0
        }

        let image = NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.saveGState()
            defer { context.restoreGState() }
            context.translateBy(x: rect.minX, y: rect.maxY)
            context.scaleBy(x: rect.width / 18, y: -rect.height / 18)
            context.setFillColor(color.cgColor)
            context.setStrokeColor(color.cgColor)
            context.setLineCap(.round)
            context.setLineWidth(1.5)

            let monitor = CGMutablePath()
            monitor.addRoundedRect(in: CGRect(x: 0.5, y: 1, width: 17, height: 12),
                                   cornerWidth: 3, cornerHeight: 3)
            monitor.addRect(CGRect(x: 7.5, y: 13, width: 3, height: 2))
            monitor.addRoundedRect(in: CGRect(x: 5, y: 15, width: 8, height: 2),
                                   cornerWidth: 1, cornerHeight: 1)

            // Even-odd fill makes the eyes transparent over the moving fill
            // and opaque over the empty screen, including mid-blink.
            let bounds = CGRect(x: 2, y: 2.5, width: 14, height: 9)
            let level = bounds.minY + bounds.height * Self.smooth(openness)
            if level < bounds.maxY {
                let screen = CGPath(roundedRect: bounds, cornerWidth: 1.5, cornerHeight: 1.5, transform: nil)
                let below = CGPath(rect: CGRect(x: 0, y: level, width: 18, height: 18), transform: nil)
                monitor.addPath(level <= bounds.minY ? screen : screen.intersection(below))
            }
            if target == .normal || target == .blocked {
                Self.addEyes(to: monitor, openness: openness)
            }
            context.addPath(monitor)
            context.fillPath(using: .evenOdd)

            switch target {
            case .blocked, .normal:
                break
            case .checking:
                for x: CGFloat in [5.5, 9, 12.5] {
                    context.fillEllipse(in: CGRect(x: x - 1, y: 6, width: 2, height: 2))
                }
            case .unknown:
                context.move(to: CGPoint(x: 7.15, y: 5.65))
                context.addCurve(to: CGPoint(x: 10.9, y: 5.5),
                                 control1: CGPoint(x: 7.3, y: 3.55),
                                 control2: CGPoint(x: 10.9, y: 3.55))
                context.addCurve(to: CGPoint(x: 9, y: 7.8),
                                 control1: CGPoint(x: 10.9, y: 6.9),
                                 control2: CGPoint(x: 9, y: 6.9))
                context.strokePath()
                context.fillEllipse(in: CGRect(x: 8.2, y: 9, width: 1.6, height: 1.6))
            }
            return true
        }
        image.isTemplate = template
        return image
    }

    private static func smooth(_ value: CGFloat) -> CGFloat {
        let t = min(1, max(0, value))
        return t * t * (3 - 2 * t)
    }

    private static func addEyes(to monitor: CGMutablePath, openness: CGFloat) {
        let blink = smooth((openness - 0.42) / 0.58)
        let width = 1.5 + blink
        if openness >= 0.49 {
            let height = width + 1.5 * blink
            for x: CGFloat in [6, 12] {
                monitor.addRoundedRect(in: CGRect(x: x - width / 2, y: 7 - height / 2,
                                                  width: width, height: height),
                                       cornerWidth: width / 2, cornerHeight: width / 2)
            }
        } else {
            let curve = smooth(1 - openness / 0.49)
            let lids = CGMutablePath()
            let y = 7 - 0.25 * curve
            for side: CGFloat in [-1, 1] {
                let x = 9 + side * (3 + 0.1 * curve)
                lids.move(to: CGPoint(x: x - 1.55 * curve, y: y))
                lids.addCurve(to: CGPoint(x: x + 1.55 * curve, y: y),
                              control1: CGPoint(x: x - 1.15 * curve, y: y + 1.65 * curve),
                              control2: CGPoint(x: x + 1.15 * curve, y: y + 1.65 * curve))
            }
            monitor.addPath(lids.copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 1))
        }
    }
}

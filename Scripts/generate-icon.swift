import AppKit
import Foundation

@main
struct GenerateIcon {
    static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()

    @MainActor
    static func main() throws {
        let iconset = root.appendingPathComponent("build/AppIcon.iconset")
        try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
        for points in [16, 32, 128, 256, 512] {
            try render(size: points).write(to: iconset.appendingPathComponent("icon_\(points)x\(points).png"))
            try render(size: points * 2).write(to: iconset.appendingPathComponent("icon_\(points)x\(points)@2x.png"))
        }
        try render(size: 1024).write(to: root.appendingPathComponent("build/AppIcon-preview.png"))
        try render(size: 256).write(to: root.appendingPathComponent("Resources/AppIcon.png"))
        try menuPreview().write(to: root.appendingPathComponent("build/MenuIcon-preview.png"))
        print(iconset.path)
    }

    @MainActor
    static func bitmap(width: Int, height: Int) -> NSBitmapImageRep {
        NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height,
                         bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                         isPlanar: false, colorSpaceName: .deviceRGB,
                         bytesPerRow: 0, bitsPerPixel: 0)!
    }

    @MainActor
    static func render(size: Int) throws -> Data {
        let bitmap = bitmap(width: size, height: size)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        defer { NSGraphicsContext.restoreGraphicsState() }
        let transform = AffineTransform(scale: CGFloat(size) / 1024)
        (transform as NSAffineTransform).concat()
        let tile = NSBezierPath(roundedRect: NSRect(x: 62, y: 62, width: 900, height: 900),
                                xRadius: 205, yRadius: 205)
        NSGradient(starting: NSColor(calibratedRed: 0.15, green: 0.20, blue: 0.28, alpha: 1),
                   ending: NSColor(calibratedRed: 0.06, green: 0.09, blue: 0.15, alpha: 1))!
            .draw(in: tile, angle: -90)
        let mint = NSColor(calibratedRed: 0.67, green: 0.92, blue: 0.86, alpha: 1)
        SleepSwitchIcon.blocked.image(size: 684, color: mint, template: false)
            .draw(in: NSRect(x: 170, y: 170, width: 684, height: 684))
        return bitmap.representation(using: .png, properties: [:])!
    }

    @MainActor
    static func menuPreview() throws -> Data {
        let states: [(String, SleepSwitchIcon)] = [
            ("Sleep blocked", .blocked), ("Sleep allowed", .normal),
            ("Checking", .checking), ("Unavailable", .unknown)
        ]
        let width = 180 * states.count
        let bitmap = bitmap(width: width, height: 264)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSColor(calibratedWhite: 0.96, alpha: 1).setFill()
        NSRect(x: 0, y: 0, width: width, height: 264).fill()
        NSColor(calibratedRed: 0.13, green: 0.17, blue: 0.23, alpha: 1).setFill()
        NSRect(x: 0, y: 0, width: width, height: 108).fill()
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 15, weight: .semibold), .foregroundColor: NSColor.black
        ]
        for (index, state) in states.enumerated() {
            let (label, icon) = state
            let x = CGFloat(index * 180)
            let title = label as NSString
            let titleX = x + 90 - title.size(withAttributes: attributes).width / 2
            title.draw(at: CGPoint(x: titleX, y: 223), withAttributes: attributes)
            for (color, y) in [(NSColor.white, CGFloat(18)), (NSColor.black, CGFloat(126))] {
                icon.image(size: 72, color: color, template: false)
                    .draw(in: NSRect(x: x + 33, y: y, width: 72, height: 72))
                icon.image(color: color, template: false)
                    .draw(in: NSRect(x: x + 129, y: y + 27, width: 18, height: 18))
            }
        }
        return bitmap.representation(using: .png, properties: [:])!
    }
}

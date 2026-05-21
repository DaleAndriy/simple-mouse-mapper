#!/usr/bin/env swift

import AppKit
import Foundation

let outputURL = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "dist/AppIcon.iconset")
try FileManager.default.createDirectory(at: outputURL, withIntermediateDirectories: true)

let sizes: [(name: String, pixels: CGFloat)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

func drawIcon(in rect: NSRect) {
    let scale = rect.width / 1024
    NSGraphicsContext.current?.imageInterpolation = .high

    func r(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) -> NSRect {
        NSRect(x: x * scale, y: y * scale, width: width * scale, height: height * scale)
    }

    let background = NSBezierPath(roundedRect: rect.insetBy(dx: 64 * scale, dy: 64 * scale), xRadius: 210 * scale, yRadius: 210 * scale)
    NSColor(calibratedRed: 0.07, green: 0.12, blue: 0.18, alpha: 1).setFill()
    background.fill()

    let glow = NSBezierPath(ovalIn: r(90, 610, 470, 340))
    NSColor(calibratedRed: 0.00, green: 0.68, blue: 0.84, alpha: 0.20).setFill()
    glow.fill()

    let mouseBody = NSBezierPath(roundedRect: r(322, 172, 380, 680), xRadius: 190 * scale, yRadius: 190 * scale)
    NSColor(calibratedRed: 0.92, green: 0.96, blue: 0.98, alpha: 1).setFill()
    mouseBody.fill()

    NSColor(calibratedRed: 0.14, green: 0.19, blue: 0.25, alpha: 1).setStroke()
    mouseBody.lineWidth = 28 * scale
    mouseBody.stroke()

    let divider = NSBezierPath()
    divider.move(to: NSPoint(x: 512 * scale, y: 826 * scale))
    divider.line(to: NSPoint(x: 512 * scale, y: 580 * scale))
    divider.lineWidth = 18 * scale
    divider.lineCapStyle = .round
    NSColor(calibratedRed: 0.14, green: 0.19, blue: 0.25, alpha: 1).setStroke()
    divider.stroke()

    let wheel = NSBezierPath(roundedRect: r(480, 620, 64, 148), xRadius: 32 * scale, yRadius: 32 * scale)
    NSColor(calibratedRed: 0.00, green: 0.48, blue: 0.70, alpha: 1).setFill()
    wheel.fill()

    let sideButtonOne = NSBezierPath(roundedRect: r(272, 540, 110, 54), xRadius: 27 * scale, yRadius: 27 * scale)
    let sideButtonTwo = NSBezierPath(roundedRect: r(272, 444, 110, 54), xRadius: 27 * scale, yRadius: 27 * scale)
    NSColor(calibratedRed: 0.00, green: 0.48, blue: 0.70, alpha: 1).setFill()
    sideButtonOne.fill()
    sideButtonTwo.fill()

    func arrow(from start: NSPoint, to end: NSPoint) {
        let path = NSBezierPath()
        path.move(to: NSPoint(x: start.x * scale, y: start.y * scale))
        path.line(to: NSPoint(x: end.x * scale, y: end.y * scale))
        path.lineWidth = 34 * scale
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        NSColor(calibratedRed: 0.99, green: 0.70, blue: 0.23, alpha: 1).setStroke()
        path.stroke()

        let angle = atan2((end.y - start.y), (end.x - start.x))
        let headLength: CGFloat = 82
        let spread: CGFloat = 0.70
        let left = NSPoint(
            x: (end.x - cos(angle - spread) * headLength) * scale,
            y: (end.y - sin(angle - spread) * headLength) * scale
        )
        let right = NSPoint(
            x: (end.x - cos(angle + spread) * headLength) * scale,
            y: (end.y - sin(angle + spread) * headLength) * scale
        )

        let head = NSBezierPath()
        head.move(to: NSPoint(x: end.x * scale, y: end.y * scale))
        head.line(to: left)
        head.move(to: NSPoint(x: end.x * scale, y: end.y * scale))
        head.line(to: right)
        head.lineWidth = 34 * scale
        head.lineCapStyle = .round
        head.lineJoinStyle = .round
        head.stroke()
    }

    arrow(from: NSPoint(x: 702, y: 442), to: NSPoint(x: 850, y: 442))
    arrow(from: NSPoint(x: 850, y: 578), to: NSPoint(x: 702, y: 578))
}

for size in sizes {
    let image = NSImage(size: NSSize(width: size.pixels, height: size.pixels))
    image.lockFocus()
    drawIcon(in: NSRect(x: 0, y: 0, width: size.pixels, height: size.pixels))
    image.unlockFocus()

    guard
        let tiff = image.tiffRepresentation,
        let rep = NSBitmapImageRep(data: tiff),
        let png = rep.representation(using: .png, properties: [:])
    else {
        throw NSError(domain: "IconGeneration", code: 1)
    }

    try png.write(to: outputURL.appendingPathComponent(size.name))
}

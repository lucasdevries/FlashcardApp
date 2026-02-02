#!/usr/bin/env swift

import Foundation
import CoreGraphics
import AppKit

// Generate app icon: white flashcard with lines and blue accent

func createIcon(size: Int) -> NSImage {
    let image = NSImage(size: NSSize(width: size, height: size))

    image.lockFocus()

    let context = NSGraphicsContext.current!.cgContext
    let s = CGFloat(size)

    // Background - rounded rectangle with gradient
    let bgRect = CGRect(x: s * 0.08, y: s * 0.08, width: s * 0.84, height: s * 0.84)
    let bgPath = CGPath(roundedRect: bgRect, cornerWidth: s * 0.18, cornerHeight: s * 0.18, transform: nil)

    // Gradient background (light blue to white)
    context.saveGState()
    context.addPath(bgPath)
    context.clip()

    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let colors = [
        CGColor(red: 0.95, green: 0.97, blue: 1.0, alpha: 1.0),
        CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 1.0)
    ] as CFArray
    let gradient = CGGradient(colorsSpace: colorSpace, colors: colors, locations: [0.0, 1.0])!
    context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: s), end: CGPoint(x: s, y: 0), options: [])
    context.restoreGState()

    // Shadow for the card
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -s * 0.02), blur: s * 0.06, color: CGColor(gray: 0, alpha: 0.25))

    // Card background (white with slight tilt)
    let cardInset = s * 0.18
    let cardRect = CGRect(x: cardInset, y: cardInset + s * 0.02, width: s - cardInset * 2, height: s - cardInset * 2 - s * 0.04)
    let cardPath = CGPath(roundedRect: cardRect, cornerWidth: s * 0.06, cornerHeight: s * 0.06, transform: nil)

    context.setFillColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 1.0))
    context.addPath(cardPath)
    context.fillPath()
    context.restoreGState()

    // Card border
    context.setStrokeColor(CGColor(red: 0.85, green: 0.87, blue: 0.9, alpha: 1.0))
    context.setLineWidth(s * 0.01)
    context.addPath(cardPath)
    context.strokePath()

    // Blue accent bar at top of card
    let accentHeight = s * 0.08
    let accentRect = CGRect(x: cardInset, y: s - cardInset - accentHeight - s * 0.02, width: s - cardInset * 2, height: accentHeight)

    // Create rounded top corners only
    let accentPath = CGMutablePath()
    let cornerRadius = s * 0.06
    accentPath.move(to: CGPoint(x: accentRect.minX, y: accentRect.minY))
    accentPath.addLine(to: CGPoint(x: accentRect.minX, y: accentRect.maxY - cornerRadius))
    accentPath.addQuadCurve(to: CGPoint(x: accentRect.minX + cornerRadius, y: accentRect.maxY), control: CGPoint(x: accentRect.minX, y: accentRect.maxY))
    accentPath.addLine(to: CGPoint(x: accentRect.maxX - cornerRadius, y: accentRect.maxY))
    accentPath.addQuadCurve(to: CGPoint(x: accentRect.maxX, y: accentRect.maxY - cornerRadius), control: CGPoint(x: accentRect.maxX, y: accentRect.maxY))
    accentPath.addLine(to: CGPoint(x: accentRect.maxX, y: accentRect.minY))
    accentPath.closeSubpath()

    // Blue gradient for accent
    context.saveGState()
    context.addPath(accentPath)
    context.clip()
    let blueColors = [
        CGColor(red: 0.0, green: 0.48, blue: 1.0, alpha: 1.0),
        CGColor(red: 0.0, green: 0.40, blue: 0.9, alpha: 1.0)
    ] as CFArray
    let blueGradient = CGGradient(colorsSpace: colorSpace, colors: blueColors, locations: [0.0, 1.0])!
    context.drawLinearGradient(blueGradient, start: CGPoint(x: 0, y: accentRect.maxY), end: CGPoint(x: 0, y: accentRect.minY), options: [])
    context.restoreGState()

    // Text lines on card
    let lineColor = CGColor(red: 0.75, green: 0.78, blue: 0.82, alpha: 1.0)
    context.setStrokeColor(lineColor)
    context.setLineCap(.round)
    context.setLineWidth(s * 0.025)

    let lineStartX = cardInset + s * 0.08
    let lineEndX = s - cardInset - s * 0.08
    let lineY1 = s * 0.52
    let lineY2 = s * 0.40
    let lineY3 = s * 0.28

    // Line 1 (full width)
    context.move(to: CGPoint(x: lineStartX, y: lineY1))
    context.addLine(to: CGPoint(x: lineEndX, y: lineY1))
    context.strokePath()

    // Line 2 (3/4 width)
    context.move(to: CGPoint(x: lineStartX, y: lineY2))
    context.addLine(to: CGPoint(x: lineStartX + (lineEndX - lineStartX) * 0.75, y: lineY2))
    context.strokePath()

    // Line 3 (half width)
    context.move(to: CGPoint(x: lineStartX, y: lineY3))
    context.addLine(to: CGPoint(x: lineStartX + (lineEndX - lineStartX) * 0.5, y: lineY3))
    context.strokePath()

    image.unlockFocus()

    return image
}

func saveIcon(image: NSImage, filename: String) {
    guard let tiffData = image.tiffRepresentation,
          let bitmap = NSBitmapImageRep(data: tiffData),
          let pngData = bitmap.representation(using: .png, properties: [:]) else {
        print("Failed to create PNG for \(filename)")
        return
    }

    let url = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        .appendingPathComponent("FlashcardApp/Assets.xcassets/AppIcon.appiconset")
        .appendingPathComponent(filename)

    do {
        try pngData.write(to: url)
        print("Created: \(filename)")
    } catch {
        print("Failed to write \(filename): \(error)")
    }
}

// Generate all required sizes
let sizes: [(name: String, size: Int)] = [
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

print("Generating app icons...")

for (name, size) in sizes {
    let icon = createIcon(size: size)
    saveIcon(image: icon, filename: name)
}

print("Done!")

import AppKit
import UniformTypeIdentifiers

/// Draws the project icon on a rounded tile, the shape macOS expects, and returns .icns data.
func appIcon(svg: String) -> Data? {
    guard let shield = NSImage(data: Data(svg.utf8)) else { return nil }
    let output = NSMutableData()
    let sizes = [16, 32, 128, 256, 512, 1024]
    guard let destination = CGImageDestinationCreateWithData(output, UTType.icns.identifier as CFString, sizes.count, nil) else { return nil }
    for size in sizes {
        guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return nil }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        NSGraphicsContext.current?.imageInterpolation = .high
        // Proportions of the macOS icon grid: an 824-point tile on a 1024-point canvas.
        let unit = CGFloat(size) / 1024
        let tile = NSRect(x: 100 * unit, y: 100 * unit, width: 824 * unit, height: 824 * unit)
        let path = NSBezierPath(roundedRect: tile, xRadius: 185 * unit, yRadius: 185 * unit)
        NSGradient(starting: .white, ending: NSColor(red: 0.87, green: 0.94, blue: 0.98, alpha: 1))?.draw(in: path, angle: -90)
        shield.draw(in: tile.insetBy(dx: 72 * unit, dy: 72 * unit))
        NSGraphicsContext.restoreGraphicsState()
        guard let image = bitmap.cgImage else { return nil }
        CGImageDestinationAddImage(destination, image, nil)
    }
    return CGImageDestinationFinalize(destination) ? output as Data : nil
}

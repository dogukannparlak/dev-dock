import AppKit

@main
struct RenderIcon {
    static func main() throws {
        let size = 1024
        guard CommandLine.arguments.count == 2,
              let bitmap = NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
                bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
              ),
              let context = NSGraphicsContext(bitmapImageRep: bitmap) else {
            throw CocoaError(.fileWriteUnknown)
        }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        let graphics = context.cgContext
        graphics.clear(CGRect(x: 0, y: 0, width: size, height: size))

        let navy = NSColor(srgbRed: 0.027, green: 0.064, blue: 0.21, alpha: 1)
        let mint = NSColor(srgbRed: 0.21, green: 0.93, blue: 0.53, alpha: 1)
        let white = NSColor(srgbRed: 0.98, green: 0.97, blue: 0.95, alpha: 1)
        fillRounded(CGRect(x: 96, y: 96, width: 832, height: 832), radius: 180, color: navy)

        graphics.setStrokeColor(white.cgColor)
        graphics.setLineWidth(77)
        graphics.setLineCap(.round)
        graphics.setLineJoin(.round)
        graphics.move(to: CGPoint(x: 301, y: 641))
        graphics.addLine(to: CGPoint(x: 423, y: 512))
        graphics.addLine(to: CGPoint(x: 301, y: 383))
        graphics.strokePath()

        for position in [405, 525] {
            fillRounded(CGRect(x: 513, y: position, width: 262, height: 78), radius: 39, color: mint)
        }

        NSGraphicsContext.restoreGraphicsState()
        guard let encoded = bitmap.representation(using: .png, properties: [:]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        try encoded.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
    }

    private static func fillRounded(_ frame: CGRect, radius: CGFloat, color: NSColor) {
        color.setFill()
        NSBezierPath(roundedRect: frame, xRadius: radius, yRadius: radius).fill()
    }
}

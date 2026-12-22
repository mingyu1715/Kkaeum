// Regenerate in this directory with macOS Command Line Tools:
// DEVELOPER_DIR=/Library/Developer/CommandLineTools swift GenerateIcon.swift
import Foundation
import CoreGraphics
import ImageIO

private let rgb = CGColorSpace(name: CGColorSpace.sRGB)!
private func color(_ hex: Int, _ alpha: CGFloat = 1) -> CGColor {
    let values = [16, 8, 0].map { CGFloat((hex >> $0) & 0xff) / 255 }
    return CGColor(colorSpace: rgb, components: values + [alpha])!
}

private func gradient(_ shades: [CGColor]) -> CGGradient {
    CGGradient(colorsSpace: rgb, colors: shades as CFArray, locations: nil)!
}
private let extend: CGGradientDrawingOptions = [.drawsBeforeStartLocation, .drawsAfterEndLocation]

private func tile() -> CGPath {
    // Slightly squarer than circular corners. Leave room for the system icon grid.
    let p = CGMutablePath()
    p.move(to: CGPoint(x: 512, y: 100))
    for n in 0..<4 {
        let t = CGAffineTransform(translationX: 512, y: 512)
            .rotated(by: CGFloat(n) * .pi / 2)
            .translatedBy(x: -512, y: -512)
        p.addLine(to: CGPoint(x: 641, y: 100), transform: t)
        p.addCurve(to: CGPoint(x: 872, y: 152), control1: CGPoint(x: 758, y: 100), control2: CGPoint(x: 818, y: 101), transform: t)
        p.addCurve(to: CGPoint(x: 924, y: 383), control1: CGPoint(x: 923, y: 206), control2: CGPoint(x: 924, y: 266), transform: t)
        p.addLine(to: CGPoint(x: 924, y: 512), transform: t)
    }
    p.closeSubpath()
    return p
}

private func body() -> CGPath {
    let p = CGMutablePath()
    p.move(to: CGPoint(x: 282, y: 440))
    p.addLine(to: CGPoint(x: 625, y: 440))
    p.addQuadCurve(to: CGPoint(x: 659, y: 476), control: CGPoint(x: 660, y: 440))
    p.addLine(to: CGPoint(x: 652, y: 569))
    p.addCurve(to: CGPoint(x: 497, y: 754), control1: CGPoint(x: 644, y: 685), control2: CGPoint(x: 575, y: 754))
    p.addLine(to: CGPoint(x: 410, y: 754))
    p.addCurve(to: CGPoint(x: 255, y: 569), control1: CGPoint(x: 331, y: 754), control2: CGPoint(x: 263, y: 685))
    p.addLine(to: CGPoint(x: 248, y: 476))
    p.addQuadCurve(to: CGPoint(x: 282, y: 440), control: CGPoint(x: 247, y: 440))
    p.closeSubpath()
    return p
}

private func handle() -> CGPath {
    let p = CGMutablePath()
    p.move(to: CGPoint(x: 632, y: 493))
    p.addLine(to: CGPoint(x: 689, y: 493))
    p.addCurve(to: CGPoint(x: 761, y: 561), control1: CGPoint(x: 729, y: 493), control2: CGPoint(x: 761, y: 519))
    p.addCurve(to: CGPoint(x: 593, y: 675), control1: CGPoint(x: 761, y: 625), control2: CGPoint(x: 700, y: 675))
    return p
}

private func steam(x: CGFloat, y: CGFloat, height: CGFloat) -> CGPath {
    let p = CGMutablePath()
    p.move(to: CGPoint(x: x + 10, y: y))
    p.addCurve(to: CGPoint(x: x, y: y + height / 2),
               control1: CGPoint(x: x - 20, y: y + height * 0.26),
               control2: CGPoint(x: x - 16, y: y + height * 0.37))
    p.addCurve(to: CGPoint(x: x - 8, y: y + height),
               control1: CGPoint(x: x + 17, y: y + height * 0.64),
               control2: CGPoint(x: x + 25, y: y + height * 0.76))
    return p
}

private func sparkle() -> CGPath {
    let p = CGMutablePath()
    p.move(to: CGPoint(x: -11, y: -76))
    for n in 0..<4 {
        let t = CGAffineTransform(rotationAngle: CGFloat(n) * .pi / 2)
        p.addCurve(to: CGPoint(x: 11, y: -76), control1: CGPoint(x: -8, y: -89), control2: CGPoint(x: 8, y: -89), transform: t)
        p.addCurve(to: CGPoint(x: 76, y: -11), control1: CGPoint(x: 22, y: -31), control2: CGPoint(x: 31, y: -22), transform: t)
    }
    p.closeSubpath()
    return p
}

private func render(_ pixels: Int) -> CGImage {
    let g = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: pixels * 4, space: rgb, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let scale = CGFloat(pixels) / 1024
    let tiny = pixels <= 32
    g.translateBy(x: 0, y: CGFloat(pixels))
    g.scaleBy(x: scale, y: -scale)
    g.setLineCap(.round)
    g.setLineJoin(.round)
    let base = tile()
    g.saveGState()
    g.setShadow(offset: CGSize(width: 0, height: -14 * scale), blur: 24 * scale, color: color(0x020517, 0.28))
    g.addPath(base)
    g.setFillColor(color(0x10142c))
    g.fillPath()
    g.restoreGState()
    g.addPath(base)
    g.clip()
    g.drawLinearGradient(gradient([color(0x373b75), color(0x1b214b), color(0x0d1028)]),
                         start: CGPoint(x: 325, y: 95), end: CGPoint(x: 704, y: 900), options: extend)
    g.drawRadialGradient(gradient([color(0x427988, 0.44), color(0x396c89, 0)]),
                         startCenter: CGPoint(x: 324, y: 648), startRadius: 0, endCenter: CGPoint(x: 324, y: 648), endRadius: 465, options: [])
    g.addPath(base)
    g.setLineWidth(9)
    g.setStrokeColor(color(0xd5e7ff, 0.2))
    g.strokePath()
    g.saveGState()
    if !tiny {
        g.setShadow(offset: CGSize(width: 0, height: -16 * scale), blur: 27 * scale, color: color(0x070c22, 0.48))
    }
    g.beginTransparencyLayer(auxiliaryInfo: nil)
    g.saveGState()
    g.addPath(handle())
    g.setLineWidth(tiny ? 69 : 60)
    g.replacePathWithStrokedPath()
    g.clip()
    g.drawLinearGradient(gradient([color(0x1b947e), color(0x65e3c1), color(0x8df1d6)]),
                         start: CGPoint(x: 646, y: 599), end: CGPoint(x: 770, y: 515), options: extend)
    g.restoreGState()
    g.addPath(body())
    g.clip()
    g.drawLinearGradient(gradient([color(0xccffed), color(0x78f3ca), color(0x3bd4b2)]),
                         start: CGPoint(x: 341, y: 437), end: CGPoint(x: 533, y: 737), options: extend)
    if !tiny {
        g.addPath(body())
        g.setStrokeColor(color(0xfaffff, 0.5))
        g.setLineWidth(12)
        g.strokePath()
    }
    g.endTransparencyLayer()
    g.restoreGState()

    g.saveGState()
    g.addPath(steam(x: 379, y: tiny ? 255 : 253, height: tiny ? 94 : 108))
    g.addPath(steam(x: 508, y: 218, height: tiny ? 131 : 143))
    g.setLineWidth(tiny ? 60 : 45)
    g.replacePathWithStrokedPath()
    g.clip()
    g.drawLinearGradient(gradient([color(0xebfff9), color(0x87f9df)]),
                         start: CGPoint(x: 430, y: 210), end: CGPoint(x: 430, y: 367), options: extend)
    g.restoreGState()

    g.saveGState()
    g.translateBy(x: 695, y: 305)
    if tiny { g.scaleBy(x: 1.17, y: 1.17) }
    g.setShadow(offset: .zero, blur: 47 * scale, color: color(0xffbb48, 0.42))
    g.addPath(sparkle())
    g.setFillColor(color(0xffda76))
    g.fillPath()
    g.restoreGState()
    return g.makeImage()!
}

private func save(_ image: CGImage, to url: URL) {
    let out = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil)!
    CGImageDestinationAddImage(out, image, nil)
    precondition(CGImageDestinationFinalize(out))
}

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
// Each ICNS size has a four-character type and a PNG payload.
private func chunk(_ type: String, _ bytes: Data) -> Data {
    var size = UInt32(bytes.count + 8).bigEndian
    return Data(type.utf8) + withUnsafeBytes(of: &size) { Data($0) } + bytes
}
// macOS expects legacy 1x small icons as planar RGB with a separate mask.
// Encode each plane as runs of at most 128 literal bytes.
private func smallIcon(_ image: CGImage, type: String) -> Data {
    let n = image.width * image.height
    let pixels = image.dataProvider!.data!
    let bytes = CFDataGetBytePtr(pixels)!
    var planes = Data()
    for channel in 0..<3 {
        for start in stride(from: 0, to: n, by: 128) {
            planes.append(127)
            for i in start..<(start + 128) {
                let alpha = max(Int(bytes[i * 4 + 3]), 1)
                planes.append(UInt8(clamping: (255 * Int(bytes[i * 4 + channel]) + alpha / 2) / alpha))
            }
        }
    }
    let alpha = Data((0..<n).map { bytes[$0 * 4 + 3] })
    return chunk(type, planes) + chunk(image.width == 16 ? "s8mk" : "l8mk", alpha)
}
let sizes = [(16, "is32", "ic11"), (32, "il32", "ic12"), (128, "ic07", "ic13"),
             (256, "ic08", "ic14"), (512, "ic09", "ic10")]
var data = Data()
for (size, base, high) in sizes {
    for (pixels, type) in [(size, base), (size * 2, high)] {
        let image = render(pixels)
        if type == "is32" || type == "il32" {
            data += smallIcon(image, type: type)
            continue
        }
        let png = NSMutableData()
        let out = CGImageDestinationCreateWithData(png, "public.png" as CFString, 1, nil)!
        CGImageDestinationAddImage(out, image, nil)
        precondition(CGImageDestinationFinalize(out))
        data += chunk(type, png as Data)
        if type == "ic09" {
            save(image, to: root.appendingPathComponent("Preview.png"))
        }
    }
}
try chunk("icns", data).write(to: root.appendingPathComponent("AppIcon.icns"), options: .atomic)

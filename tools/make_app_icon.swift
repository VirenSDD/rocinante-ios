// make_app_icon.swift
//
// Draws Rocinante's app icon: a La Mancha windmill in gold on theatre-curtain
// red, whose four sails are speech bubbles with their tails pointing into the
// hub. Writes the three 1024 px variants the asset catalog needs:
//   - light: the full icon (opaque, as the App Store requires);
//   - dark: the same mill on a very dark wine background, softer colours;
//   - tinted: luminance only on black; iOS multiplies in the user's tint.
//
// Run from the repo root:
//   swift tools/make_app_icon.swift rocinante/Assets.xcassets/AppIcon.appiconset

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let S: CGFloat = 1024
let space = CGColorSpace(name: CGColorSpace.sRGB)!

func c(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255,
            blue: CGFloat(hex & 0xff) / 255, alpha: a)
}

struct Palette {
    var background: [CGColor]   // top → bottom
    var hill: CGColor
    var tower: CGColor
    var towerShade: CGColor
    var roof: CGColor
    var detail: CGColor         // door and window
    var sail: CGColor
    var dots: CGColor
}

let light = Palette(background: [c(0xA81224), c(0x5E0914)], hill: c(0x3E060D),
                    tower: c(0xE2B65A), towerShade: c(0xB98A35), roof: c(0x7A5418),
                    detail: c(0x5E0914), sail: c(0xFFF4DE), dots: c(0xA81224))
let dark = Palette(background: [c(0x2A0710), c(0x0A0204)], hill: c(0x2A0A10),
                   tower: c(0xD9AA4E), towerShade: c(0xA87C2E), roof: c(0x7A5418),
                   detail: c(0x5E0914), sail: c(0xF2E4C8), dots: c(0xD0303F))

let hub = CGPoint(x: 512, y: 430)

/// One sail along +x from the hub: a rounded speech bubble whose tail starts
/// at the middle of its inner end and narrows to a point at the hub.
func sailPath() -> CGPath {
    let x0: CGFloat = 130, x1: CGFloat = 450, y0: CGFloat = -74, y1: CGFloat = 74
    let r: CGFloat = 44, tailHalf: CGFloat = 30
    let p = CGMutablePath()
    p.move(to: CGPoint(x: x0 + r, y: y0))
    p.addArc(tangent1End: CGPoint(x: x1, y: y0), tangent2End: CGPoint(x: x1, y: y1), radius: r)
    p.addArc(tangent1End: CGPoint(x: x1, y: y1), tangent2End: CGPoint(x: x0, y: y1), radius: r)
    p.addArc(tangent1End: CGPoint(x: x0, y: y1), tangent2End: CGPoint(x: x0, y: y0), radius: r)
    p.addLine(to: CGPoint(x: x0, y: tailHalf))
    p.addQuadCurve(to: CGPoint(x: 38, y: 0), control: CGPoint(x: x0 - 44, y: 8))
    p.addQuadCurve(to: CGPoint(x: x0, y: -tailHalf), control: CGPoint(x: x0 - 44, y: -8))
    p.addArc(tangent1End: CGPoint(x: x0, y: y0), tangent2End: CGPoint(x: x1, y: y0), radius: r)
    p.closeSubpath()
    return p
}

func fill(_ ctx: CGContext, _ path: CGPath, _ color: CGColor) {
    ctx.addPath(path); ctx.setFillColor(color); ctx.fillPath()
}

/// Draws the icon; without `background` the sky is left transparent.
func draw(_ palette: Palette, background: Bool) -> CGImage {
    let ctx = CGContext(data: nil, width: Int(S), height: Int(S), bitsPerComponent: 8, bytesPerRow: 0,
                        space: space,
                        bitmapInfo: background ? CGImageAlphaInfo.noneSkipLast.rawValue    // opaque
                                               : CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.translateBy(x: 0, y: S); ctx.scaleBy(x: 1, y: -1)   // top-left origin

    if background {
        let g = CGGradient(colorsSpace: space, colors: palette.background as CFArray, locations: [0, 1])!
        ctx.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: S), options: [])
    }

    // Hill
    let hill = CGMutablePath()
    hill.move(to: CGPoint(x: -20, y: 900))
    hill.addQuadCurve(to: CGPoint(x: 1044, y: 900), control: CGPoint(x: 512, y: 760))
    hill.addLine(to: CGPoint(x: 1044, y: 1044)); hill.addLine(to: CGPoint(x: -20, y: 1044))
    hill.closeSubpath()
    fill(ctx, hill, palette.hill)

    // Tower: a slightly tapered cylinder, shaded on the right.
    let tower = CGMutablePath()
    tower.move(to: CGPoint(x: 410, y: 470)); tower.addLine(to: CGPoint(x: 614, y: 470))
    tower.addLine(to: CGPoint(x: 660, y: 850))
    tower.addQuadCurve(to: CGPoint(x: 364, y: 850), control: CGPoint(x: 512, y: 872))
    tower.closeSubpath()
    fill(ctx, tower, palette.tower)
    ctx.saveGState(); ctx.addPath(tower); ctx.clip()
    ctx.setFillColor(palette.towerShade); ctx.fill(CGRect(x: 580, y: 460, width: 100, height: 420))
    ctx.restoreGState()

    // Arched door (flat on the ground) and a small window.
    let door = CGMutablePath()
    door.move(to: CGPoint(x: 470, y: 862))
    door.addLine(to: CGPoint(x: 470, y: 772))
    door.addArc(center: CGPoint(x: 512, y: 772), radius: 42, startAngle: .pi, endAngle: 0, clockwise: false)
    door.addLine(to: CGPoint(x: 554, y: 862))
    door.closeSubpath()
    fill(ctx, door, palette.detail)
    fill(ctx, CGPath(roundedRect: CGRect(x: 492, y: 600, width: 40, height: 56),
                     cornerWidth: 20, cornerHeight: 20, transform: nil), palette.detail)

    // Conical roof
    let roof = CGMutablePath()
    roof.move(to: CGPoint(x: 392, y: 482))
    roof.addQuadCurve(to: CGPoint(x: 512, y: 340), control: CGPoint(x: 440, y: 390))
    roof.addQuadCurve(to: CGPoint(x: 632, y: 482), control: CGPoint(x: 584, y: 390))
    roof.addQuadCurve(to: CGPoint(x: 392, y: 482), control: CGPoint(x: 512, y: 500))
    roof.closeSubpath()
    fill(ctx, roof, palette.roof)

    // Sails: four speech bubbles in an X, each with three dots.
    for degrees in [-40.0, 50.0, 140.0, 230.0] {
        ctx.saveGState()
        ctx.translateBy(x: hub.x, y: hub.y)
        ctx.rotate(by: CGFloat(degrees) * .pi / 180)
        ctx.setShadow(offset: CGSize(width: 0, height: 10), blur: 24, color: c(0x000000, 0.28))
        fill(ctx, sailPath(), palette.sail)
        ctx.setShadow(offset: .zero, blur: 0, color: nil)
        ctx.setFillColor(palette.dots)
        for k in 0..<3 {
            let x = (130 + 450) / 2 - 58 + CGFloat(k) * 58
            ctx.fillEllipse(in: CGRect(x: x - 20, y: -20, width: 40, height: 40))
        }
        ctx.restoreGState()
    }
    fill(ctx, CGPath(ellipseIn: CGRect(x: hub.x - 34, y: hub.y - 34, width: 68, height: 68), transform: nil),
         palette.roof)

    return ctx.makeImage()!
}

/// Places a transparent layer on an opaque background.
func onBackground(_ layer: CGImage, _ colors: [CGColor]) -> CGImage {
    let ctx = CGContext(data: nil, width: Int(S), height: Int(S), bitsPerComponent: 8, bytesPerRow: 0,
                        space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    let g = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: nil)!
    ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: S), end: .zero, options: [])
    ctx.draw(layer, in: CGRect(x: 0, y: 0, width: S, height: S))
    return ctx.makeImage()!
}

/// Tinted icons are luminance only.
func grayscale(_ image: CGImage) -> CGImage {
    let ctx = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8,
                        bytesPerRow: 0, space: CGColorSpaceCreateDeviceGray(),
                        bitmapInfo: CGImageAlphaInfo.none.rawValue)!
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    return ctx.makeImage()!
}

func write(_ image: CGImage, _ name: String, in dir: URL) {
    let url = dir.appendingPathComponent(name)
    let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, image, nil)
    guard CGImageDestinationFinalize(dest) else { fatalError("Could not write \(url.path)") }
    print("wrote \(url.path)")
}

let outDir = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? ".")
write(draw(light, background: true), "AppIcon-light.png", in: outDir)
write(onBackground(draw(dark, background: false), dark.background), "AppIcon-dark.png", in: outDir)
write(grayscale(onBackground(draw(light, background: false), [c(0x000000), c(0x000000)])),
      "AppIcon-tinted.png", in: outDir)

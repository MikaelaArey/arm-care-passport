// Draws the Arm Care Passport app icon: a white baseball on brand green with a
// "cleared" check badge. Usage: swift make_icon.swift <output.png>
import AppKit

let size = 1024
let s = CGFloat(size)
let space = CGColorSpaceCreateDeviceRGB()
// App icons must not have an alpha channel.
let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                    space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!

func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> CGColor {
    CGColor(red: r / 255, green: g / 255, blue: b / 255, alpha: 1)
}

let brand = rgb(22, 128, 61)
let deep = rgb(13, 84, 40)

// Background gradient (CoreGraphics origin is bottom-left).
let gradient = CGGradient(colorsSpace: space, colors: [rgb(36, 160, 84), rgb(16, 104, 50)] as CFArray,
                          locations: [0, 1])!
ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: s), end: CGPoint(x: 0, y: 0), options: [])

// Baseball.
let center = CGPoint(x: 500, y: 530)
let radius: CGFloat = 310
let ball = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
ctx.setShadow(offset: CGSize(width: 0, height: -14), blur: 40, color: CGColor(gray: 0, alpha: 0.28))
ctx.setFillColor(CGColor(gray: 1, alpha: 1))
ctx.fillEllipse(in: ball)
ctx.setShadow(offset: .zero, blur: 0, color: nil)

// Seams: arcs of larger circles, clipped to the ball, with stitches along them.
ctx.saveGState()
ctx.addEllipse(in: ball)
ctx.clip()
let seamRadius: CGFloat = 400
let seamOffset: CGFloat = 540
for side in [-1.0, 1.0] as [CGFloat] {
    let seamCenter = CGPoint(x: center.x + side * seamOffset, y: center.y)
    ctx.setStrokeColor(brand)
    ctx.setLineWidth(16)
    ctx.addEllipse(in: CGRect(x: seamCenter.x - seamRadius, y: seamCenter.y - seamRadius,
                              width: seamRadius * 2, height: seamRadius * 2))
    ctx.strokePath()

    // Stitches: short angled ticks on both sides of the seam.
    ctx.setLineWidth(12)
    ctx.setLineCap(.round)
    let base: CGFloat = side < 0 ? 0 : .pi
    for i in -4...4 {
        let angle = base + CGFloat(i) * 0.105
        let p = CGPoint(x: seamCenter.x + seamRadius * cos(angle), y: seamCenter.y + seamRadius * sin(angle))
        let radial = CGVector(dx: cos(angle), dy: sin(angle))
        let tangent = CGVector(dx: -sin(angle), dy: cos(angle))
        for dir in [-1.0, 1.0] as [CGFloat] {
            let start = CGPoint(x: p.x + radial.dx * dir * 14, y: p.y + radial.dy * dir * 14)
            let end = CGPoint(x: p.x + radial.dx * dir * 44 + tangent.dx * 16,
                              y: p.y + radial.dy * dir * 44 + tangent.dy * 16)
            ctx.move(to: start)
            ctx.addLine(to: end)
        }
    }
    ctx.strokePath()
}
ctx.restoreGState()

// Check badge, bottom right.
let badgeCenter = CGPoint(x: 762, y: 268)
let badgeRadius: CGFloat = 150
ctx.setShadow(offset: CGSize(width: 0, height: -8), blur: 24, color: CGColor(gray: 0, alpha: 0.3))
ctx.setFillColor(CGColor(gray: 1, alpha: 1))
ctx.fillEllipse(in: CGRect(x: badgeCenter.x - badgeRadius, y: badgeCenter.y - badgeRadius,
                           width: badgeRadius * 2, height: badgeRadius * 2))
ctx.setShadow(offset: .zero, blur: 0, color: nil)
let inner = badgeRadius - 22
ctx.setFillColor(deep)
ctx.fillEllipse(in: CGRect(x: badgeCenter.x - inner, y: badgeCenter.y - inner, width: inner * 2, height: inner * 2))
ctx.setStrokeColor(CGColor(gray: 1, alpha: 1))
ctx.setLineWidth(34)
ctx.setLineCap(.round)
ctx.setLineJoin(.round)
ctx.move(to: CGPoint(x: badgeCenter.x - 62, y: badgeCenter.y + 2))
ctx.addLine(to: CGPoint(x: badgeCenter.x - 16, y: badgeCenter.y - 46))
ctx.addLine(to: CGPoint(x: badgeCenter.x + 66, y: badgeCenter.y + 50))
ctx.strokePath()

let image = ctx.makeImage()!
let rep = NSBitmapImageRep(cgImage: image)
let data = rep.representation(using: .png, properties: [:])!
try! data.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
print("wrote \(CommandLine.arguments[1])")

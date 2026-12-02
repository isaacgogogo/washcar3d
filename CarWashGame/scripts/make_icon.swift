import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let outPath = "/Volumes/硬盘盒/WorkSpace/洗車/CarWashGame/CarWashGame/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png"
let size = 1024
let cs = CGColorSpaceCreateDeviceRGB()
guard let ctx = CGContext(
  data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4,
  space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
) else { exit(1) }

// Background vibrant cyan-navy radial gradient
let colors = [
  CGColor(red: 0.08, green: 0.72, blue: 0.78, alpha: 1),
  CGColor(red: 0.05, green: 0.28, blue: 0.48, alpha: 1),
  CGColor(red: 0.04, green: 0.11, blue: 0.22, alpha: 1),
] as CFArray
if let grad = CGGradient(colorsSpace: cs, colors: colors, locations: [0.0, 0.58, 1.0]) {
  ctx.drawRadialGradient(grad, startCenter: CGPoint(x: 512, y: 620), startRadius: 40, endCenter: CGPoint(x: 512, y: 512), endRadius: 720, options: [.drawsAfterEndLocation])
}

// Diagonal shine sweep
ctx.saveGState()
ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.10))
ctx.move(to: CGPoint(x: 120, y: 1024))
ctx.addLine(to: CGPoint(x: 420, y: 1024))
ctx.addLine(to: CGPoint(x: 920, y: 0))
ctx.addLine(to: CGPoint(x: 620, y: 0))
ctx.closePath()
ctx.fillPath()
ctx.restoreGState()

// Stylized Cute Japanese Car Silhouette (front-ish 3/4 friendly icon)
// Shadow
ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 0.35))
ctx.fillEllipse(in: CGRect(x: 160, y: 205, width: 704, height: 110))

// Tires
ctx.setFillColor(CGColor(red: 0.10, green: 0.12, blue: 0.15, alpha: 1))
ctx.fill(CGRect(x: 215, y: 245, width: 115, height: 145))
ctx.fill(CGRect(x: 694, y: 245, width: 115, height: 145))

// White Roof
let roofPath = CGMutablePath()
roofPath.addRoundedRect(in: CGRect(x: 255, y: 500, width: 514, height: 225), cornerWidth: 68, cornerHeight: 68)
ctx.setFillColor(CGColor(red: 0.96, green: 0.97, blue: 0.94, alpha: 1))
ctx.addPath(roofPath)
ctx.fillPath()

// Windshield
let glassPath = CGMutablePath()
glassPath.addRoundedRect(in: CGRect(x: 300, y: 515, width: 424, height: 155), cornerWidth: 36, cornerHeight: 36)
ctx.setFillColor(CGColor(red: 0.10, green: 0.24, blue: 0.38, alpha: 1))
ctx.addPath(glassPath)
ctx.fillPath()

// Mint-Teal Body
let bodyPath = CGMutablePath()
bodyPath.addRoundedRect(in: CGRect(x: 185, y: 295, width: 654, height: 255), cornerWidth: 58, cornerHeight: 58)
ctx.setFillColor(CGColor(red: 0.20, green: 0.84, blue: 0.76, alpha: 1))
ctx.addPath(bodyPath)
ctx.fillPath()

// Dark Bumper + Yellow Japanese Kei Plate
let bumpPath = CGMutablePath()
bumpPath.addRoundedRect(in: CGRect(x: 180, y: 280, width: 664, height: 82), cornerWidth: 28, cornerHeight: 28)
ctx.setFillColor(CGColor(red: 0.14, green: 0.17, blue: 0.22, alpha: 1))
ctx.addPath(bumpPath)
ctx.fillPath()

let platePath = CGMutablePath()
platePath.addRoundedRect(in: CGRect(x: 432, y: 298, width: 160, height: 68), cornerWidth: 12, cornerHeight: 12)
ctx.setFillColor(CGColor(red: 0.98, green: 0.82, blue: 0.18, alpha: 1))
ctx.addPath(platePath)
ctx.fillPath()

// Round Glowing LED Headlights
for hx in [245.0, 669.0] {
  ctx.setFillColor(CGColor(red: 0.92, green: 0.95, blue: 0.98, alpha: 1))
  ctx.fillEllipse(in: CGRect(x: hx, y: 392, width: 110, height: 110))
  ctx.setFillColor(CGColor(red: 1.0, green: 0.98, blue: 0.86, alpha: 1))
  ctx.fillEllipse(in: CGRect(x: hx + 18, y: 410, width: 74, height: 74))
}

// Grille
let grillePath = CGMutablePath()
grillePath.addRoundedRect(in: CGRect(x: 382, y: 405, width: 260, height: 86), cornerWidth: 20, cornerHeight: 20)
ctx.setFillColor(CGColor(red: 0.12, green: 0.15, blue: 0.20, alpha: 1))
ctx.addPath(grillePath)
ctx.fillPath()

// Fluffy Soap Foam Bubbles across corner & roof
let bubbles: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
  (195, 650, 72, 0.95), (265, 700, 56, 0.92), (175, 570, 50, 0.90),
  (735, 725, 64, 0.95), (810, 670, 52, 0.92), (695, 775, 42, 0.88),
  (440, 748, 48, 0.90), (505, 775, 38, 0.88), (795, 485, 55, 0.90),
]
for (bx, by, br, ba) in bubbles {
  ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: ba))
  ctx.fillEllipse(in: CGRect(x: bx - br, y: by - br, width: br * 2, height: br * 2))
  ctx.setFillColor(CGColor(red: 0.80, green: 0.96, blue: 1.0, alpha: 0.55))
  ctx.fillEllipse(in: CGRect(x: bx - br * 0.55, y: by + br * 0.15, width: br * 0.65, height: br * 0.45))
}

// 4-Point Arcade Sparkle Stars
func drawStar(cx: CGFloat, cy: CGFloat, r: CGFloat) {
  let p = CGMutablePath()
  p.move(to: CGPoint(x: cx, y: cy + r))
  p.addQuadCurve(to: CGPoint(x: cx + r, y: cy), control: CGPoint(x: cx + r * 0.18, y: cy + r * 0.18))
  p.addQuadCurve(to: CGPoint(x: cx, y: cy - r), control: CGPoint(x: cx + r * 0.18, y: cy - r * 0.18))
  p.addQuadCurve(to: CGPoint(x: cx - r, y: cy), control: CGPoint(x: cx - r * 0.18, y: cy - r * 0.18))
  p.addQuadCurve(to: CGPoint(x: cx, y: cy + r), control: CGPoint(x: cx - r * 0.18, y: cy + r * 0.18))
  p.closeSubpath()
  ctx.setFillColor(CGColor(red: 1.0, green: 0.93, blue: 0.36, alpha: 1))
  ctx.addPath(p)
  ctx.fillPath()
}
drawStar(cx: 790, cy: 820, r: 78)
drawStar(cx: 240, cy: 820, r: 52)
drawStar(cx: 850, cy: 365, r: 42)

if let image = ctx.makeImage(),
   let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: outPath) as CFURL, UTType.png.identifier as CFString, 1, nil) {
  CGImageDestinationAddImage(dest, image, nil)
  CGImageDestinationFinalize(dest)
  print("Generated AppIcon.png")
}

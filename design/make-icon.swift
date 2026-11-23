// KALK app ikon generátor — futtatás: swift make-icon.swift
// Két mester: iOS (teljes kitöltés, a rendszer maszkol) és macOS (squircle + árnyék a Big Sur rács szerint).
import AppKit

func cg(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}

func gradient(_ c: [CGColor]) -> CGGradient {
    CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: c as CFArray, locations: nil)!
}

/// A jel: grafit lap + két eltolt kapszula („=” és csúszó deviza).
func drawMark(_ ctx: CGContext, rect r: CGRect) {
    // Alap: meleg grafit, bal-felső fénnyel
    ctx.saveGState()
    ctx.addRect(r); ctx.clip()
    ctx.drawLinearGradient(gradient([cg(0x2A2825), cg(0x121110), cg(0x0A0A09)]),
                           start: CGPoint(x: r.minX, y: r.maxY), end: CGPoint(x: r.maxX, y: r.minY), options: [])
    // finom radiális fény a sávok mögött
    ctx.drawRadialGradient(gradient([cg(0xFF5A1F, 0.22), cg(0xFF5A1F, 0)]),
                           startCenter: CGPoint(x: r.midX + r.width * 0.06, y: r.midY - r.height * 0.06), startRadius: 0,
                           endCenter: CGPoint(x: r.midX + r.width * 0.06, y: r.midY - r.height * 0.06), endRadius: r.width * 0.48, options: [])
    ctx.restoreGState()

    let h = r.height * 0.118
    let w = r.width * 0.50
    // Felső sáv: csont-fehér (Core Graphics y felfelé nő)
    let top = CGRect(x: r.minX + r.width * 0.215, y: r.minY + r.height * 0.555, width: w, height: h)
    // Alsó sáv: jelzőnarancs, jobbra csúsztatva
    let bot = CGRect(x: r.minX + r.width * 0.285, y: r.minY + r.height * 0.327, width: w, height: h)

    func capsule(_ rr: CGRect, _ colors: [CGColor], glow: CGColor?) {
        let path = CGPath(roundedRect: rr, cornerWidth: h / 2, cornerHeight: h / 2, transform: nil)
        if let glow {
            ctx.saveGState()
            ctx.setShadow(offset: CGSize(width: 0, height: -r.height * 0.018), blur: r.width * 0.07, color: glow)
            ctx.addPath(path); ctx.setFillColor(colors.last!); ctx.fillPath()
            ctx.restoreGState()
        }
        ctx.saveGState()
        ctx.addPath(path); ctx.clip()
        ctx.drawLinearGradient(gradient(colors), start: CGPoint(x: rr.minX, y: rr.maxY), end: CGPoint(x: rr.minX, y: rr.minY), options: [])
        // felső élfény
        ctx.setFillColor(cg(0xFFFFFF, 0.28))
        ctx.fill(CGRect(x: rr.minX, y: rr.maxY - h * 0.08, width: rr.width, height: h * 0.08))
        ctx.restoreGState()
    }
    capsule(top, [cg(0xFBF8F2), cg(0xDCD6CB)], glow: cg(0x000000, 0.55))
    capsule(bot, [cg(0xFF7A3D), cg(0xFF4A12)], glow: cg(0xFF4A12, 0.55))
}

func render(size: Int, mac: Bool, to path: String) {
    let s = CGFloat(size)
    let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    if mac {
        // Big Sur rács: 824/1024 lap, 100 px margó, lágy árnyék
        let inset = s * 100 / 1024
        let tile = CGRect(x: inset, y: inset + s * 8 / 1024, width: s - inset * 2, height: s - inset * 2)
        let radius = tile.width * 0.2237
        let shape = CGPath(roundedRect: tile, cornerWidth: radius, cornerHeight: radius, transform: nil)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -s * 10 / 1024), blur: s * 22 / 1024, color: cg(0x000000, 0.45))
        ctx.addPath(shape); ctx.setFillColor(cg(0x121110)); ctx.fillPath()
        ctx.restoreGState()
        ctx.saveGState(); ctx.addPath(shape); ctx.clip()
        drawMark(ctx, rect: tile)
        // vékony belső perem
        ctx.restoreGState()
        ctx.addPath(shape); ctx.setStrokeColor(cg(0xFFFFFF, 0.08)); ctx.setLineWidth(s * 2 / 1024); ctx.strokePath()
    } else {
        drawMark(ctx, rect: CGRect(x: 0, y: 0, width: s, height: s))
    }
    let img = ctx.makeImage()!
    let rep = NSBitmapImageRep(cgImage: img)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
}

render(size: 1024, mac: false, to: "icon-ios-1024.png")
render(size: 1024, mac: true, to: "icon-mac-1024.png")
print("ok")

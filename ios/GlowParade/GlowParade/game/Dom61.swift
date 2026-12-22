import UIKit

/**
 * base 6.1 F23 (Dom61.kt của bản Android): đom đóm cánh mở vẽ bằng mã (hàm firefly61 và bộ GP2 của bản web).
 * Toạ độ theo đơn vị của bản web: thân cao khoảng 90 đơn vị, tâm ngực ở (0, 0).
 */
enum Dom61 {
    static let COLORS: [CGColor] = ["#ff4b4f", "#66ed91", "#42b8ff", "#ffdc45", "#ff902c", "#c87aff"].map { c($0) }
    private static let DARK: [CGColor] = ["#b51037", "#136643", "#0f41c5", "#ef8300", "#da4010", "#8533c3"].map { c($0) }
    private static let INK = c("#392044")
    private static let space = CGColorSpaceCreateDeviceRGB()

    /** "#rrggbb" hoặc "#rrggbbaa" (kiểu CSS, alpha ở cuối). */
    static func c(_ s: String) -> CGColor {
        if let m = ccache[s] { return m }
        let m = doc(s); ccache[s] = m; return m
    }
    /** Hàm vẽ gọi lại cùng những mã màu này mỗi khung hình: đọc một lần rồi nhớ. */
    private static var ccache = [String: CGColor]()
    private static func doc(_ s: String) -> CGColor {
        let h = Array(s.hasPrefix("#") ? String(s.dropFirst()) : s)
        func b(_ i: Int) -> CGFloat { CGFloat(Int(String(h[i..<i + 2]), radix: 16) ?? 0) / 255 }
        return CGColor(colorSpace: space, components: [b(0), b(2), b(4), h.count >= 8 ? b(6) : 1])!
    }
    private static func alpha(_ col: CGColor, _ a: CGFloat) -> CGColor { col.copy(alpha: a) ?? col }

    enum To { case mau(CGColor), lin(CGFloat, CGFloat, CGFloat, CGFloat, [CGColor]), rad(CGFloat, CGFloat, CGFloat, [CGColor]) }
    private static var gcache = [[UInt32]: CGGradient]()
    private static func grad(_ cs: [CGColor]) -> CGGradient {
        // khoá là màu gói vào số nguyên: ghép chuỗi ở đây từng tốn 7% một nhân mỗi khung hình (đo 22/12 trên XS)
        let key: [UInt32] = cs.map { m in
            guard let q = m.components, q.count >= 4 else { return 0 }
            func b(_ v: CGFloat) -> UInt32 { UInt32(min(255, max(0, (v * 255).rounded()))) }
            return b(q[0]) << 24 | b(q[1]) << 16 | b(q[2]) << 8 | b(q[3])
        }
        if let g = gcache[key] { return g }
        let n = cs.count, loc: [CGFloat] = (0..<n).map { n == 1 ? 0 : CGFloat($0) / CGFloat(n - 1) }
        let g = CGGradient(colorsSpace: space, colors: cs as CFArray, locations: loc)!
        gcache[key] = g; return g
    }
    static func lin(_ x: CGFloat, _ y: CGFloat, _ u: CGFloat, _ v: CGFloat, _ a: CGColor...) -> To { .lin(x, y, u, v, a) }
    static func rad(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ a: CGColor...) -> To { .rad(x, y, max(0.001, r), a) }

    private static func to(_ g: CGContext, _ path: CGPath, _ f: To, _ a: CGFloat) {
        switch f {
        case .mau(let m): g.addPath(path); g.setFillColor(alpha(m, m.alpha * a)); g.fillPath()
        case .lin(let x, let y, let u, let v, let cs):
            g.saveGState(); g.addPath(path); g.clip(); if a < 1 { g.setAlpha(a) }
            g.drawLinearGradient(grad(cs), start: CGPoint(x: x, y: y), end: CGPoint(x: u, y: v), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            g.restoreGState()
        case .rad(let x, let y, let r, let cs):
            g.saveGState(); g.addPath(path); g.clip(); if a < 1 { g.setAlpha(a) }
            g.drawRadialGradient(grad(cs), startCenter: CGPoint(x: x, y: y), startRadius: 0, endCenter: CGPoint(x: x, y: y), endRadius: r, options: [.drawsAfterEndLocation])
            g.restoreGState()
        }
    }
    /** Tô và/hoặc viền một hình. */
    static func draw(_ g: CGContext, _ path: CGPath, _ f: To?, _ s: CGColor? = nil, _ w: CGFloat = 1, a: CGFloat = 1) {
        if let f = f { to(g, path, f, a) }
        if let s = s { g.addPath(path); g.setStrokeColor(alpha(s, s.alpha * a)); g.setLineWidth(w); g.strokePath() }
    }
    static func draw(_ g: CGContext, _ d: String, _ f: To?, _ s: CGColor? = nil, _ w: CGFloat = 1, a: CGFloat = 1) { draw(g, CaiDat.duong(d), f, s, w, a: a) }
    static func oval(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ f: To?, _ s: CGColor? = nil, _ w: CGFloat = 1, a: CGFloat = 1) {
        draw(g, CGPath(ellipseIn: CGRect(x: x - rx, y: y - ry, width: 2 * rx, height: 2 * ry), transform: nil), f, s, w, a: a)
    }
    static func oval(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ m: CGColor) { oval(g, x, y, rx, ry, .mau(m)) }
    /** Quầng sáng cộng màu (globalCompositeOperation 'lighter'): c 75% → 27% → 0. */
    static func shine(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ col: CGColor, _ strength: CGFloat = 1) {
        if strength <= 0.002 || r <= 0 { return }
        g.saveGState(); g.setBlendMode(.plusLighter); g.setAlpha(min(1, max(0, strength)))
        g.draw(quang(col), in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
        g.restoreGState()
    }
    /** Quầng tròn màu col vẽ sẵn (hình đối xứng nên không cần lật trục): dán ảnh nhẹ hơn tô dải màu tròn mỗi khung hình. */
    private static var qcache = [UInt32: CGImage]()
    private static func quang(_ col: CGColor) -> CGImage {
        let q = col.components ?? [1, 1, 1, 1]
        let k = q.prefix(3).reduce(UInt32(0)) { $0 << 8 | UInt32(min(255, max(0, ($1 * 255).rounded()))) }
        if let i = qcache[k] { return i }
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = false; f.preferredRange = .standard
        let i = UIGraphicsImageRenderer(size: CGSize(width: 128, height: 128), format: f).image { r in
            let o = CGPoint(x: 64, y: 64)
            r.cgContext.drawRadialGradient(grad([alpha(col, 0xbf / 255.0), alpha(col, 0x45 / 255.0), alpha(col, 0)]), startCenter: o, startRadius: 0, endCenter: o, endRadius: 64, options: [])
        }.cgImage!
        qcache[k] = i; return i
    }
    /** Ánh loé bốn cánh. */
    static func glint(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ col: CGColor, a: CGFloat = 1) {
        if r <= 0 { return }
        g.saveGState(); g.translateBy(x: x, y: y); g.scaleBy(x: r, y: r)
        draw(g, "M0 -1.5Q.14 -.16 1 0Q.13 .17 0 1.5Q-.13 .17 -1 0Q-.14 -.16 0 -1.5", .mau(col), a: a)
        g.restoreGState()
    }

    struct Opt { var celebrate = false, look: CGFloat = 0, focus = false, low = false, calm = false, noShine = false }

    private static func q(_ x: CGFloat, _ y: CGFloat, _ dx: CGFloat, _ dy: CGFloat, _ ex: CGFloat, _ ey: CGFloat) -> CGPath {
        let p = CGMutablePath(); p.move(to: CGPoint(x: x, y: y)); p.addQuadCurve(to: CGPoint(x: x + ex, y: y + ey), control: CGPoint(x: x + dx, y: y + dy)); return p
    }

    /** Một con đom đóm màu cIdx. face: 0 thường, 1 cười tít, 2 buồn, 3 chớp mắt; fl: độ mở cánh 0..1. */
    static func firefly(_ g: CGContext, _ cIdx: Int, _ t: CGFloat, _ phase: CGFloat, _ face: Int, _ fl: CGFloat, _ o: Opt = Opt()) {
        let co = COLORS[cIdx], dark = DARK[cIdx], cel = o.celebrate
        let gl: CGFloat = o.calm ? 0.5 : 0.5 + 0.5 * sin(2.86 * t + phase)
        g.saveGState(); g.setLineJoin(.round); g.setLineCap(.round)
        if !o.noShine { shine(g, 0, 34, 43 + gl * 8, co, 0.65) }
        for d: CGFloat in [-1, 1] {
            // cánh sau
            g.saveGState(); g.scaleBy(x: d, y: 1); g.translateBy(x: 12, y: 3); g.rotate(by: 0.24 + fl * 0.32)
            draw(g, "M0 1C13 -12 37 -16 36 -3C33 10 13 9 0 1Z", lin(2, 0, 29, -2, c("#65aacdbc"), c("#dbfaf9da")), c("#abdfebce"), 1.4)
            g.restoreGState()
            // cánh trước
            g.saveGState(); g.scaleBy(x: d, y: 1); g.translateBy(x: 9, y: 2); g.rotate(by: 0.26 - fl * 0.67); g.scaleBy(x: 0.87 + 0.12 * fl, y: 0.75 + 0.18 * fl)
            draw(g, "M0 1C13 -23 40 -36 47 -23C54 -6 27 6 0 1Z", lin(3, 1, 43, -22, c("#68c4e070"), c("#b2eee8ad"), c("#fffbdfec")), c("#d2f8e7ca"), 1.65)
            draw(g, "M5 0Q24 -9 41 -21M19 -7Q31 -7 43 -12", nil, c("#8dbad1b8"), 1.3)
            g.restoreGState()
        }
        // thân, bụng sáng ở đầu đuôi
        oval(g, 0, 19, 17.5, 27, lin(-15, 4, 14, 10, c("#36204c"), c("#685380"), c("#171333")), INK, 1.45)
        draw(g, "M-16 18Q0 24 16 18C20 34 8 47 0 47C-9 47 -20 33 -16 18Z", rad(0, 42, 30, c("#fff7b8"), co, co, dark), dark, 1.4)
        shine(g, 0, 39, 21 + gl * 6, co, 0.43 + gl * 0.34)
        for d: CGFloat in [-1, 1] {
            g.saveGState(); g.scaleBy(x: d, y: 1)
            draw(g, "M6 1C21 -3 25 15 19 22Q8 19 6 1", rad(16, 7, 16, c("#9583c2"), c("#53426f"), c("#302349")), INK, 1.4)
            g.rotate(by: o.calm ? 0 : 0.067 * sin(5 * t + phase + d))
            draw(g, "M10 -26 Q12 -44 22 -42", nil, INK, 3.6)
            oval(g, 22, -42, 4, 4, .mau(c("#ffe497")), INK, 1.8)
            g.restoreGState()
        }
        // đầu, mặt
        oval(g, 0, -12, 24.5, 21, rad(-7, -29, 36, c("#9285bb"), c("#433969"), c("#21183f")), INK, 1.25)
        oval(g, 0, -10, 20, 15.3, rad(-4, -15, 23, c("#fffae4"), c("#ffe2b0"), c("#eba178")), INK, 1.2)
        for d: CGFloat in [-1, 1] {
            let x = d * 8.5 + o.look * 1.95
            oval(g, d * 13.5, -6, 3.8, 2.1, c("#ff8177ac"))
            if cel && cIdx == 0 {
                if d == 1 { draw(g, "M4 -10L12 -14M4 -10L12 -8", nil, INK, 2.7) }
                else { oval(g, x, -11, 3.65, 4.8, INK); oval(g, x - 1.2, -13, 1.45, 1.55, c("#fffaf1")) }
            } else if cel && cIdx == 3 { oval(g, x, -11.5, 4.4, 5.45, INK); glint(g, x, -11.7, 3.4, c("#fff5bc")) }
            else if cel && cIdx == 2 { draw(g, q(x - 3.6, -10, 3.7, -7.9, 7.2, 0), nil, INK, 3) }
            else if face == 1 || face == 3 { draw(g, q(x - 3.4, -10, 3.4, face == 1 ? -6 : 2, 6.8, 0), nil, INK, 2.9) }
            else { oval(g, x, -11.4, o.focus ? 3.5 : 3.15, o.focus ? 5 : 4.4, INK); oval(g, x - 1, -13, 1.24, 1.4, c("#ffffff")) }
        }
        if cel && cIdx == 0 { draw(g, "M-5 -5Q0 1 5 -6", nil, INK, 2.65) }
        else if cel && cIdx == 2 { draw(g, "M-6 -7Q0 -5 6 -7Q5 2 0 2Q-5 2 -6 -7Z", .mau(c("#792845")), INK, 1.5); draw(g, "M-3.5 -1Q0 -4.4 3.5 -1Q0 2 -3.5 -1", .mau(c("#ff8b89"))) }
        else if cel && cIdx == 3 { oval(g, 0, -4, 2.95, 3.7, .mau(c("#a13f43")), INK, 1.35); oval(g, 0, -2.9, 1.75, 1.23, c("#ffa999")) }
        else if o.low && face == 0 { draw(g, "M-3 -3Q0 -7 3 -3", nil, INK, 2) }
        else if face == 2 { oval(g, 0, -5, 2.4, 2.8, INK) }
        else if face == 1 { draw(g, "M-4 -7Q0 -5 4 -7Q3 1 0 0Q-3 1 -4 -7Z", .mau(c("#983347")), INK, 1.2) }
        else { draw(g, "M-3.4 -6Q0 -1 3.4 -6", nil, INK, 2.25) }
        g.restoreGState()
    }

    /** veDau của bản web: đom đóm cỡ z (1 = cao gần 1 ô) tại (x, y) trong hệ ô. */
    static func veDau(_ g: CGContext, _ cIdx: Int, _ x: CGFloat, _ y: CGFloat, _ z: CGFloat, _ t: CGFloat, _ face: Int, _ canh: CGFloat, _ ng: CGFloat, _ o: Opt = Opt()) {
        if z < 0.04 { return }
        g.saveGState(); g.translateBy(x: x, y: y); g.rotate(by: ng); g.scaleBy(x: 0.0109 * z, y: 0.0109 * z)
        firefly(g, cIdx, t, CGFloat(cIdx) * 1.4, face, canh, o)
        g.restoreGState()
    }
}

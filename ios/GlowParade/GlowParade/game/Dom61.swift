import UIKit

/**
 * Đom đóm vẽ bằng mã theo gói Design 22/12 (nightBug, firefly61 và bộ GP2 của bản web): thân giáp xanh đêm viền vàng, mắt vàng, bụng sáng theo màu.
 * Toạ độ theo đơn vị của bản web: thân cao khoảng 85 đơn vị, tâm ngực ở (0, 0).
 */
enum Dom61 {
    static let COLORS: [CGColor] = ["#ff4b4f", "#66ed91", "#42b8ff", "#ffdc45", "#ff902c", "#c87aff"].map { c($0) }
    private static let DARK: [CGColor] = ["#b51037", "#136643", "#0f41c5", "#ef8300", "#da4010", "#8533c3"].map { c($0) }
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
    /** Quầng mềm phủ thường (không cộng sáng): giữ đúng màu đàn trên mọi nền. */
    private static var mcache = [Int: UIImage]()
    static func quangMem(_ i: Int) -> UIImage {
        if let m = mcache[i] { return m }
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = false; f.preferredRange = .standard
        let col = COLORS[i], o = CGPoint(x: 64, y: 64)
        let m = UIGraphicsImageRenderer(size: CGSize(width: 128, height: 128), format: f).image { r in
            r.cgContext.drawRadialGradient(grad([0xe6, 0xa0, 0x45, 0].map { alpha(col, $0 / 255) }), startCenter: o, startRadius: 0, endCenter: o, endRadius: 64, options: [])
        }
        mcache[i] = m; return m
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

    /** pulse: độ sáng bụng (nil = tự nhịp); sangNen: cánh sáng hơn, dùng trên nền tối của các vườn sau; noShine: ảnh dựng sẵn, không quầng. */
    struct Opt { var celebrate = false, look: CGFloat = 0, focus = false, low = false, calm = false, noShine = false, sangNen = false, pulse: CGFloat? = nil, boCanh = false }

    /** Nhịp sáng của bụng: 0,80 tới 1, mỗi con một pha. */
    static func nhip(_ t: CGFloat, _ phase: CGFloat, _ calm: Bool) -> CGFloat {
        if calm { return 0.90 }
        let w = 0.5 + 0.5 * sin(t * 3.85 + phase), u = max(0, min(1, (w - 0.19) / 0.79))
        return 0.80 + 0.20 * u * u * (3 - 2 * u)
    }
    private static let BUNG: [CGColor] = ["#ff7162", "#8bff99", "#67d9ff", "#ffe968", "#ffaf46", "#e09aff"].map { c($0) }
    private static func bungY(_ y: CGFloat) -> CGFloat { -8 + (y + 8) * 0.88 }

    private static func canhSau(_ g: CGContext, _ sang: Bool) {
        draw(g, "M0 0C12 -4 39 -7 42 6C45 20 27 23 15 15Q4 9 0 0Z", lin(4, 0, 37, 12, c(sang ? "#92dcf8ea" : "#65aacdbc"), c(sang ? "#effffffa" : "#dbfaf9da")), c("#abdfebce"), 1.4)
        draw(g, "M7 2Q20 9 36 8", nil, c("#f7ffffb8"), 0.95)
    }
    private static func canhTruoc(_ g: CGContext, _ sang: Bool) {
        draw(g, "M0 0C10 -19 29 -32 43 -26C60 -17 49 2 28 3Q11 5 0 0Z", lin(3, 1, 43, -22, c(sang ? "#82def8ad" : "#68c4e070"), c(sang ? "#cefffbea" : "#b2eee8ad"), c(sang ? "#fffff6ff" : "#fffbdfec")), c("#d2f8e7ca"), 1.65)
        draw(g, "M3 0Q23 -17 43 -20M15 -8Q33 -8 45 -16", nil, c("#ffffffac"), 1.1)
    }

    /** Một con đom đóm ghép từ ảnh vẽ sẵn (thân, cánh sau, cánh trước), toạ độ của firefly: hình như firefly nhưng nhẹ hơn nhiều,
     *  dùng cho màn tải, cảnh thắng và phần giới thiệu. face 4 là ăn mừng (nháy mắt, mắt sao); net: số điểm ảnh cho một đơn vị ở cỡ lớn nhất. */
    static let O_THAN = CGRect(x: -34, y: -54, width: 68, height: 98), O_SAU = CGRect(x: -2, y: -9, width: 48, height: 36), O_TRUOC = CGRect(x: -3, y: -34, width: 62, height: 42)
    private static var bcache = [String: UIImage]()
    static func phan(_ k: String, _ c: Int, _ face: Int, _ net: CGFloat) -> UIImage {
        let key = "\(k)\(k == "than" ? c * 10 + face : 0)@\(Int((net * 10).rounded(.up)))"
        if let i = bcache[key] { return i }
        let r = k == "than" ? O_THAN : k == "sau" ? O_SAU : O_TRUOC
        let f = UIGraphicsImageRendererFormat(); f.scale = max(0.5, net); f.opaque = false; f.preferredRange = .standard
        let i = UIGraphicsImageRenderer(size: r.size, format: f).image { q in
            let g = q.cgContext; g.translateBy(x: -r.minX, y: -r.minY); g.setLineJoin(.round); g.setLineCap(.round)
            if k == "than" { firefly(g, c, 0, 0, face == 4 ? 0 : face, 0.6, Opt(celebrate: face == 4, noShine: true, pulse: 0.93, boCanh: true)) } else if k == "sau" { canhSau(g, false) } else { canhTruoc(g, false) }
        }
        bcache[key] = i; return i
    }
    /** Ảnh cả con có quầng sáng, ô vuông 150 đơn vị, cạnh dai điểm (hình ở đầu bảng Cài đặt). */
    static func anhCaCon(_ c: Int, _ face: Int, dai: CGFloat) -> UIImage {
        let f = UIGraphicsImageRendererFormat(); f.scale = Net.sc; f.opaque = false; f.preferredRange = .standard
        return UIGraphicsImageRenderer(size: CGSize(width: dai, height: dai), format: f).image { q in
            let g = q.cgContext; g.scaleBy(x: dai / 150, y: dai / 150); g.translateBy(x: 75, y: 66)
            firefly(g, c, 0, 0, face == 4 ? 0 : face, 0.7, Opt(celebrate: face == 4, calm: true))
        }
    }
    static func gocSau(_ fl: CGFloat) -> CGAffineTransform { CGAffineTransform(translationX: 10, y: -4).rotated(by: 0.24 + fl * 0.32) }
    static func gocTruoc(_ fl: CGFloat) -> CGAffineTransform { CGAffineTransform(translationX: 9, y: -7).rotated(by: 0.26 - fl * 0.67).scaledBy(x: 0.87 + 0.12 * fl, y: 0.75 + 0.18 * fl) }
    static func veSan(_ g: CGContext, _ c: Int, _ t: CGFloat, _ pha: CGFloat, _ face: Int, _ fl: CGFloat, net: CGFloat, calm: Bool) {
        let glow = nhip(t, pha, calm), y = bungY(30), r = (36 + 25 * glow) * 0.88
        quangMem(c).veO(g, CGRect(x: -r, y: y - r, width: 2 * r, height: 2 * r), .normal, 0.34 + 0.60 * glow)
        for d: CGFloat in [-1, 1] {
            g.saveGState(); g.scaleBy(x: d, y: 1)
            g.saveGState(); g.concatenate(gocSau(fl)); phan("sau", c, 0, net).veO(g, O_SAU); g.restoreGState()
            g.concatenate(gocTruoc(fl)); phan("truoc", c, 0, net).veO(g, O_TRUOC)
            g.restoreGState()
        }
        phan("than", c, face, net).veO(g, O_THAN)
    }

    /** Một con đom đóm màu cIdx. face: 0 thường, 1 cười tít, 2 buồn, 3 chớp mắt; fl: độ mở cánh 0..1. */
    static func firefly(_ g: CGContext, _ cIdx: Int, _ t: CGFloat, _ phase: CGFloat, _ face: Int, _ fl: CGFloat, _ o: Opt = Opt()) {
        let co = COLORS[cIdx], dark = DARK[cIdx], lum = BUNG[cIdx], sang = o.sangNen, joy = o.celebrate
        let glow = o.pulse ?? nhip(t, phase, o.calm)
        g.saveGState(); g.setLineJoin(.round); g.setLineCap(.round)
        if !o.noShine {
            let y = bungY(30), r = (36 + 25 * glow) * 0.88
            quangMem(cIdx).veO(g, CGRect(x: -r, y: y - r, width: 2 * r, height: 2 * r), .normal, 0.34 + 0.60 * glow)
        }
        // hai đôi cánh gập riêng: đôi sau xoè khi đôi trước nâng
        for d: CGFloat in [-1, 1] {
            g.saveGState(); g.scaleBy(x: d, y: 1)
            if !o.boCanh {
                g.saveGState(); g.translateBy(x: 10, y: -4); g.rotate(by: 0.24 + fl * 0.32); canhSau(g, sang); g.restoreGState()
                g.saveGState(); g.translateBy(x: 9, y: -7); g.rotate(by: 0.26 - fl * 0.67); g.scaleBy(x: 0.87 + 0.12 * fl, y: 0.75 + 0.18 * fl); canhTruoc(g, sang); g.restoreGState()
            }
            // râu có đầu phát sáng
            g.rotate(by: o.calm ? 0 : 0.067 * sin(5 * t + phase + d))
            draw(g, "M4 -24C6 -37 12 -50 22 -43", nil, c("#432743"), 2.15)
            draw(g, "M4 -24C6 -37 12 -50 22 -43", nil, c("#e8b56a"), 1.12)
            shine(g, 22, -43, 7, c("#ffbe45"), 0.62)
            oval(g, 22, -43, 3.4, 3.4, rad(22, -43, 3.6, c("#fffef1"), c("#ffe897"), c("#ee9927")), c("#fff0ab"), 0.65)
            g.restoreGState()
        }
        // bụng và vỏ
        g.saveGState(); g.translateBy(x: 0, y: -8); g.scaleBy(x: 0.85, y: 0.88); g.translateBy(x: 0, y: 8)
        draw(g, "M0 -7C25 -7 41 30 20 34H-20C-41 30 -25 -7 0 -7Z", .mau(c("#09162b")))
        oval(g, 0, 23, 23.3, 23.6, rad(0, 30, 29, co, co, dark, dark), dark, 1.35)
        oval(g, 0, 23, 23.3, 23.6, rad(0, 30, 29, lum, lum, co, dark), a: glow)
        if glow < 0.99 { oval(g, 0, 23, 23.3, 23.6, .mau(c("#0b1131")), a: 0.28 * (1 - glow)) }
        oval(g, 0, 23, 23.3, 23.6, lin(0, 0, 0, 26, c("#060e29d9"), c("#07142c55"), c("#07142c00")))
        for d: CGFloat in [-1, 1] {
            g.saveGState(); g.scaleBy(x: d, y: 1)
            draw(g, "M0 -9C-1 5 12 8 23 15C31 20 30 29 21 34C37 31 31 0 11 -9Z", lin(19, -6, 8, 11, c("#465581"), c("#1c2b55"), c("#101c3e"), c("#26365d")), c("#11162d"), 1)
            draw(g, "M14 -7Q27 2 29 16", nil, c("#f6d47c"), 0.68)
            vien(g, "M0 -8C0 5 12 8 23 15C31 20 30 29 21 34", 1.23, 0, -6, 23, 33, [c("#be7b33"), c("#fff0ad"), c("#f9c869"), c("#9e662d")])
            for (x, y, r) in [(12.6, 1.7, 1.1), (19.1, 5.6, 1.12), (24.8, 11, 0.72)] as [(CGFloat, CGFloat, CGFloat)] { oval(g, x, y, r, r, c("#ffd574")) }
            g.restoreGState()
        }
        oval(g, 0, 4, 1.06, 1.06, c("#ffdb84"))
        g.restoreGState()
        // mũ đầu
        draw(g, "M-15.6 -16C-15.6 -23 -8 -28 0 -28S15.6 -23 15.6 -16C15.6 -8 8 -7 0 -7S-15.6 -8 -15.6 -16Z", rad(-5, -31, 25, c("#536293"), c("#233157"), c("#111831"), c("#080e22")), c("#242c4d"), 0.85)
        draw(g, "M-14 -21Q-4 -33 10 -25", nil, c("#929cd67a"), 0.8)
        // mắt vàng: vẫn có chớp, liếc, buồn, vui
        g.translateBy(x: o.look * 1.8, y: 0)
        let gold = c("#ffd97e")
        for d: CGFloat in [-1, 1] {
            g.saveGState(); g.scaleBy(x: d, y: 1)
            if joy && cIdx == 3 { glint(g, 7, -16, 3.2, c("#ffe4a0")) }
            else if joy && cIdx == 0 && d == 1 { draw(g, "M10 -18L4 -16L10 -14", nil, gold, 1.8) }
            else if face == 3 { draw(g, "M4 -16Q7 -14.5 10 -16", nil, gold, 1.6) }
            else if face == 2 || o.low && face == 0 { draw(g, "M3.8 -17.5Q6 -14 10 -15", nil, gold, 1.8) }
            else if face == 1 || joy { draw(g, "M3.5 -14Q6.5 -20.6 10.5 -15", nil, gold, 1.9) }
            else { draw(g, "M3.2 -14C4 -17.7 6.8 -17.7 9.1 -17.1Q10.6 -16.7 11.8 -17.4C10 -15 6 -17.5 3.2 -14Z", lin(0, -19, 0, -13, c("#ffbd49"), c("#fff3bc"), c("#ffae33")), c("#ffe09a"), o.focus ? 1.15 : 0.55) }
            g.restoreGState()
        }
        g.restoreGState()
    }
    /** Nét viền tô bằng dải màu. */
    private static func vien(_ g: CGContext, _ d: String, _ w: CGFloat, _ x: CGFloat, _ y: CGFloat, _ u: CGFloat, _ v: CGFloat, _ cs: [CGColor]) {
        g.saveGState(); g.addPath(CaiDat.duong(d)); g.setLineWidth(w); g.replacePathWithStrokedPath(); g.clip()
        g.drawLinearGradient(grad(cs), start: CGPoint(x: x, y: y), end: CGPoint(x: u, y: v), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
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

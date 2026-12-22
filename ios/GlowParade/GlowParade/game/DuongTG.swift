// Lối đi và mặt đất theo thế giới, chuyển từ bản web (demos/ban-app-21-12/game.html: hinhDuong, path61, playPath, floorNight, nightWorld).
// Thế giới 0 (Màn 1–20): đường cát viền cỏ. Thế giới 2, 4, 6, 8: cát viền xanh ngọc, kẹo hồng sọc, phiến đá tím rừng nấm, cát cam ốc đảo.
// Không dùng ảnh gạch: hình, màu, viền và hoạ tiết đều vẽ bằng code nên 100 màn tự ghép theo đúng mê cung.
import UIKit

/** Số ngẫu nhiên giống rnd() của bản web, để hoạ tiết rải đúng chỗ như thiết kế. */
struct RndW {
    private var s: Int64
    init(_ n: Int) { s = Int64(n) * 7919 + 17 }
    mutating func f() -> CGFloat { s = (s * 16807) % 2147483647; return CGFloat(Double(s) / 2147483647) }
}

enum DuongTG {
    /** nightWorld của bản web: trời, đồi, mặt đất đêm, màu cây, hệ số nhuộm đêm của lối đi. */
    struct NW { let sky: [UIColor]; let hill: UIColor; let ground: [CGColor]; let tone: [CGFloat]; let path: [CGFloat] }
    static let NWS: [Int: NW] = [
        2: NW(sky: ["#070f30", "#11295c", "#247093"].map(ui), hill: ui("#174065"), ground: ["#0b2c41", "#082b39", "#091b30"].map(hx), tone: [0.47, 0.58, 0.70], path: [0.47, 0.43, 0.50]),
        4: NW(sky: ["#100b30", "#321957", "#692c64"].map(ui), hill: ui("#51264e"), ground: ["#46223d", "#411f3c", "#2e1b37"].map(hx), tone: [0.59, 0.43, 0.64], path: [0.54, 0.46, 0.60]),
        6: NW(sky: ["#070e29", "#16254a", "#284c67"].map(ui), hill: ui("#1a3350"), ground: ["#152e45", "#112f38", "#0c2031"].map(hx), tone: [0.48, 0.53, 0.70], path: [0.57, 0.57, 0.74]),
        8: NW(sky: ["#120c30", "#2d1c4c", "#854451"].map(ui), hill: ui("#562e49"), ground: ["#43272f", "#3f242e", "#291e2f"].map(hx), tone: [0.61, 0.53, 0.62], path: [0.55, 0.49, 0.55]),
    ]
    /** mau.dat của TGOI: [màu phủ, phủ bao nhiêu, làm sáng bao nhiêu] cho ảnh mặt đất của từng thế giới. */
    static let MAU_DAT: [Int: (String, CGFloat, CGFloat)] = [2: ("#E2C48A", 0.94, 0.46), 4: ("#EBA3C6", 0.94, 0.40), 6: ("#2E6B58", 0.60, 0), 8: ("#E0A860", 0.94, 0.40)]

    // ---------- màu ----------
    /** Màu kiểu CSS: #rrggbb hoặc #rrggbbaa (alpha ở cuối). */
    static func hx(_ s: String) -> CGColor {
        var h = s; if h.hasPrefix("#") { h.removeFirst() }
        let v = UInt32(h, radix: 16) ?? 0
        let (r, g, b, a): (UInt32, UInt32, UInt32, UInt32) = h.count == 8 ? (v >> 24 & 255, v >> 16 & 255, v >> 8 & 255, v & 255) : (v >> 16 & 255, v >> 8 & 255, v & 255, 255)
        return CGColor(srgbRed: CGFloat(r) / 255, green: CGFloat(g) / 255, blue: CGFloat(b) / 255, alpha: CGFloat(a) / 255)
    }
    static func ui(_ s: String) -> UIColor { UIColor(cgColor: hx(s)) }
    private static let SRGB = CGColorSpace(name: CGColorSpace.sRGB)!
    private static func grad(_ c: [CGColor]) -> CGGradient {
        let loc = (0..<c.count).map { CGFloat($0) / CGFloat(max(1, c.count - 1)) }
        return CGGradient(colorsSpace: SRGB, colors: c as CFArray, locations: loc)!
    }

    // ---------- hình lối đi ----------
    /** hinhDuong của bản web: các ô nối liền, góc ngoài bo tròn (R), góc trong lượn cong (r). Đơn vị: ô. */
    static func hinh(_ L: Level, m: CGFloat = 0.068, R: CGFloat = 0.418, r: CGFloat = 0.25) -> CGPath {
        let p = CGMutablePath(), h = 0.5 - m
        func o(_ x: Int, _ y: Int) -> Bool { x >= 0 && y >= 0 && x < L.W && y < L.H && !L.wall[y * L.W + x] }
        for y in 0..<L.H { for x in 0..<L.W where o(x, y) {
            let X = CGFloat(x) + 0.5, Y = CGFloat(y) + 0.5
            let u = o(x, y - 1), d = o(x, y + 1), l = o(x - 1, y), q = o(x + 1, y)
            func gc(_ a: Bool, _ b: Bool) -> CGFloat { a || b ? 0 : R }
            boGoc(p, CGRect(x: X - h, y: Y - h, width: 2 * h, height: 2 * h), gc(u, l), gc(u, q), gc(d, q), gc(d, l))
            if q { p.addRect(CGRect(x: X + h - 0.01, y: Y - h, width: 2 * m + 0.02, height: 2 * h)) }
            if d { p.addRect(CGRect(x: X - h, y: Y + h - 0.01, width: 2 * h, height: 2 * m + 0.02)) }
            if q && d && o(x + 1, y + 1) { p.addRect(CGRect(x: X + h - 0.01, y: Y + h - 0.01, width: 2 * m + 0.02, height: 2 * m + 0.02)) }
            for (a, b, s, t) in [(q, d, 1, 1), (l, d, -1, 1), (q, u, 1, -1), (l, u, -1, -1)] where a && b && !o(x + s, y + t) {
                let S = CGFloat(s), T = CGFloat(t), A = X + S * h, B = Y + T * h, e: CGFloat = 0.012
                p.move(to: CGPoint(x: A - S * e, y: B - T * e))
                if s * t > 0 {
                    p.addLine(to: CGPoint(x: A + S * r, y: B - T * e)); p.addLine(to: CGPoint(x: A + S * r, y: B))
                    p.addQuadCurve(to: CGPoint(x: A, y: B + T * r), control: CGPoint(x: A, y: B)); p.addLine(to: CGPoint(x: A - S * e, y: B + T * r))
                } else {
                    p.addLine(to: CGPoint(x: A - S * e, y: B + T * r)); p.addLine(to: CGPoint(x: A, y: B + T * r))
                    p.addQuadCurve(to: CGPoint(x: A + S * r, y: B), control: CGPoint(x: A, y: B)); p.addLine(to: CGPoint(x: A + S * r, y: B - T * e))
                }
                p.closeSubpath()
            }
        } }
        return p
    }

    /** roundRect của canvas: bo từng góc riêng (trên trái, trên phải, dưới phải, dưới trái), vẽ theo chiều kim đồng hồ. */
    private static func boGoc(_ p: CGMutablePath, _ b: CGRect, _ tl: CGFloat, _ tr: CGFloat, _ br: CGFloat, _ bl: CGFloat) {
        let x = b.minX, y = b.minY, X = b.maxX, Y = b.maxY
        p.move(to: CGPoint(x: x + tl, y: y))
        p.addLine(to: CGPoint(x: X - tr, y: y))
        if tr > 0 { p.addArc(tangent1End: CGPoint(x: X, y: y), tangent2End: CGPoint(x: X, y: y + tr), radius: tr) }
        p.addLine(to: CGPoint(x: X, y: Y - br))
        if br > 0 { p.addArc(tangent1End: CGPoint(x: X, y: Y), tangent2End: CGPoint(x: X - br, y: Y), radius: br) }
        p.addLine(to: CGPoint(x: x + bl, y: Y))
        if bl > 0 { p.addArc(tangent1End: CGPoint(x: x, y: Y), tangent2End: CGPoint(x: x, y: Y - bl), radius: bl) }
        p.addLine(to: CGPoint(x: x, y: y + tl))
        if tl > 0 { p.addArc(tangent1End: CGPoint(x: x, y: y), tangent2End: CGPoint(x: x + tl, y: y), radius: tl) }
        p.closeSubpath()
    }

    // ---------- lớp vẽ riêng (ảnh cỡ màn hình, tính bằng điểm ảnh) ----------
    /** Một lớp trong suốt cỡ cả nền; hệ toạ độ là ô (như g.setTransform(u,0,0,u,ox,oy) của bản web). */
    private final class Lop {
        let c: CGContext, sc: CGFloat
        init(_ w: Int, _ h: Int, _ sc: CGFloat, _ cs: CGFloat, _ ox: CGFloat, _ oy: CGFloat) {
            self.sc = sc
            c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: DuongTG.SRGB, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            c.translateBy(x: 0, y: CGFloat(h)); c.scaleBy(x: 1, y: -1)
            c.translateBy(x: ox * sc, y: oy * sc); c.scaleBy(x: cs * sc, y: cs * sc)
            c.setLineJoin(.round); c.setLineCap(.round)
        }
        /** Nhân màu từng kênh (nhuomLop của bản web, bản đêm). Màu đã nhân alpha sẵn nên nhân thẳng vẫn đúng ở mép mờ. */
        func nhan(_ m: [CGFloat]) {
            guard let d = c.data else { return }
            let p = d.bindMemory(to: UInt8.self, capacity: c.bytesPerRow * c.height)
            let k = m.map { Int(min(1, max(0, $0)) * 256) }
            for y in 0..<c.height {
                var i = y * c.bytesPerRow
                for _ in 0..<c.width {
                    if p[i + 3] != 0 { p[i] = UInt8((Int(p[i]) * k[0]) >> 8); p[i + 1] = UInt8((Int(p[i + 1]) * k[1]) >> 8); p[i + 2] = UInt8((Int(p[i + 2]) * k[2]) >> 8) }
                    i += 4
                }
            }
        }
        /** Biến lớp thành bóng đen cùng hình, đậm a. */
        func den(_ a: CGFloat) {
            guard let d = c.data else { return }
            let p = d.bindMemory(to: UInt8.self, capacity: c.bytesPerRow * c.height), k = Int(a * 256)
            for y in 0..<c.height {
                var i = y * c.bytesPerRow
                for _ in 0..<c.width { p[i] = 0; p[i + 1] = 0; p[i + 2] = 0; p[i + 3] = UInt8((Int(p[i + 3]) * k) >> 8); i += 4 }
            }
        }
        func anh() -> UIImage? { c.makeImage().map { UIImage(cgImage: $0, scale: sc, orientation: .up) } }
    }

    // ---------- nét vẽ nhỏ (GP2 của bản web) ----------
    private static func oval(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ col: CGColor, _ ang: CGFloat = 0) {
        g.saveGState(); g.translateBy(x: x, y: y); if ang != 0 { g.rotate(by: ang) }
        g.setFillColor(col); g.fillEllipse(in: CGRect(x: -rx, y: -ry, width: 2 * rx, height: 2 * ry))
        g.restoreGState()
    }
    private static func oval(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ col: String, _ ang: CGFloat = 0) { oval(g, x, y, rx, ry, hx(col), ang) }
    /** Hình bầu dục tô dải màu thẳng (a → b). */
    private static func ovalLin(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ a: CGPoint, _ b: CGPoint, _ cols: [String]) {
        g.saveGState(); g.addEllipse(in: CGRect(x: x - rx, y: y - ry, width: 2 * rx, height: 2 * ry)); g.clip()
        g.drawLinearGradient(grad(cols.map(hx)), start: a, end: b, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]); g.restoreGState()
    }
    /** Hình tròn tô dải màu toả từ tâm. */
    private static func ovalRad(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ cols: [String]) {
        g.saveGState(); g.addEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)); g.clip()
        g.drawRadialGradient(grad(cols.map(hx)), startCenter: CGPoint(x: x, y: y), startRadius: 0, endCenter: CGPoint(x: x, y: y), endRadius: r, options: []); g.restoreGState()
    }
    private static func line(_ g: CGContext, _ col: String, _ w: CGFloat, _ p: [CGPoint]) {
        g.setStrokeColor(hx(col)); g.setLineWidth(w); g.addLines(between: p); g.strokePath()
    }

    // ---------- mặt đất ----------
    /** anhTG('dat1', w): nhuộm ảnh mặt đất theo màu của thế giới (kiểu hoà trộn "color", rồi làm sáng kiểu "screen"). */
    static func datTG(_ im: UIImage, _ wt: Int) -> UIImage {
        guard let (h, a, s) = MAU_DAT[wt] else { return im }
        let f = UIGraphicsImageRendererFormat(); f.scale = im.scale
        return UIGraphicsImageRenderer(size: im.size, format: f).image { ctx in
            let g = ctx.cgContext, b = CGRect(origin: .zero, size: im.size)
            im.draw(in: b)
            g.setFillColor(hx(h)); g.setBlendMode(.color); g.setAlpha(a); g.fill(b)
            if s > 0 { g.setBlendMode(.screen); g.setAlpha(s); g.fill(b) }
            g.setAlpha(1); im.draw(in: b, blendMode: .destinationIn, alpha: 1)
        }
    }

    /** floorNight: phủ màu đất đêm và chi tiết nhỏ (ánh trăng gợn, đụn cát, bào tử). g đang ở hệ ô. */
    static func floorNight(_ g: CGContext, _ w: Int, _ v: CGRect, _ li: Int) {
        guard let n = NWS[w] else { return }
        var r = RndW(li * 11 + 682)
        let x0 = v.minX, x1 = v.maxX, y0 = v.minY, y1 = v.maxY
        g.saveGState()
        g.clip(to: CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0)); g.setAlpha(w == 2 ? 0.92 : 0.82)
        g.drawLinearGradient(grad(n.ground), start: .zero, end: CGPoint(x: 0, y: y1), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        g.setAlpha(1); g.setLineCap(.butt)
        let cnt = Int(ceil((x1 - x0) * y1 * 0.8))
        for _ in 0..<max(0, cnt) {
            let x = x0 + r.f() * (x1 - x0), y = 0.3 + r.f() * y1
            if w == 2 || w == 8 {
                let e = 0.3 + r.f() * 0.3
                g.move(to: CGPoint(x: x, y: y)); g.addQuadCurve(to: CGPoint(x: x + e, y: y), control: CGPoint(x: x + 0.2, y: y - (w == 2 ? 0.03 : 0.09)))
                g.setStrokeColor(hx(w == 2 ? "#72c5df25" : "#f5ba7820")); g.setLineWidth(0.013 + r.f() * 0.021); g.strokePath()
            } else { let s = 0.008 + r.f() * 0.03; oval(g, x, y, s, s, w == 6 ? "#80efcf35" : "#efbde02c") }
        }
        g.restoreGState()
    }

    // ---------- lối đi ----------
    /**
     Vẽ lối đi của màn lên g (g ở hệ điểm của UIKit, chưa đổi sang ô).
     v: khung nhìn tính bằng ô; avoid: thân đèn và chỗ đàn đứng (không rải hoạ tiết mép đường lên đó).
     */
    /** vien: phần viền dưới đường; mat: mặt đường ban ngày; matDem: đã nhân màu đêm; phuToi: lớp đen 20% đúng hình mặt đường. */
    struct LopDuong { let vien: UIImage?, mat: UIImage?, matDem: UIImage?, phuToi: UIImage? }
    static func lop(L: Level, li: Int, wt: Int, cs: CGFloat, ox: CGFloat, oy: CGFloat, size: CGSize, sc: CGFloat, v: CGRect, avoid: [CGPoint], dem: [CGFloat]) -> LopDuong {
        let mask = hinh(L), mu = mask.normalized(using: .winding)
        let W = Int(ceil(size.width * sc)), H = Int(ceil(size.height * sc))
        guard W > 0, H > 0 else { return LopDuong(vien: nil, mat: nil, matDem: nil, phuToi: nil) }
        func lop() -> Lop { Lop(W, H, sc, cs, ox, oy) }
        // hình ngược của lối đi (cả khung trừ lối đi): dùng cho bóng trong và gờ mép, liền cả ở góc trong
        let inv = CGMutablePath(); inv.addRect(v.insetBy(dx: -4, dy: -4)); inv.addPath(mu)
        let u = cs * sc
        let (b, p) = wt == 0 || NWS[wt] == nil ? veCat(L, li, mask, mu, inv, v, u, lop) : veChuDe(L, li, wt, mask, mu, inv, u, avoid, lop)
        let mat = p.anh(); p.nhan(dem)
        let matDem = p.anh(); p.den(0.20)
        return LopDuong(vien: b.anh(), mat: mat, matDem: matDem, phuToi: p.anh())
    }

    /** path61: đường cát viền cỏ (Màn 1–20). */
    private static func veCat(_ L: Level, _ li: Int, _ mask: CGPath, _ mu: CGPath, _ inv: CGPath, _ v: CGRect, _ u: CGFloat, _ lop: () -> Lop) -> (Lop, Lop) {
        var r = RndW(861 + li)
        let x0 = v.minX, y0 = v.minY, x1 = v.maxX, y1 = v.maxY
        // lớp dưới: viền cỏ sẫm quanh đường
        let b = lop(); b.c.addPath(mu); b.c.setStrokeColor(hx("#445e37")); b.c.setLineWidth(0.13); b.c.strokePath()
        // mặt cát
        let p = lop(), c = p.c
        c.saveGState(); c.addPath(mask); c.clip()
        c.drawLinearGradient(grad(["#ffdb9c", "#edbf87", "#d8a870"].map(hx)), start: CGPoint(x: 0, y: y0), end: CGPoint(x: 1, y: y1), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        let n = Int(((x1 - x0) * (y1 - y0) * 10).rounded())
        for j in 0..<max(0, n) {
            let x = x0 + (x1 - x0) * r.f(), y = y0 + (y1 - y0) * r.f(), s = pow(r.f(), 3)
            if j % 8 == 0 { oval(c, x, y, 0.1 + 0.3 * s, 0.08 + 0.17 * s, j % 16 != 0 ? "#ffc97935" : "#ffeeb932", r.f()) }
            else { oval(c, x, y, 0.011 + 0.05 * s, 0.008 + 0.022 * s, j % 3 != 0 ? "#9c5f483b" : "#fff1b56e", r.f() - 0.5) }
        }
        // bóng trong ở mép (cát lún xuống cỏ)
        c.setShadow(offset: .zero, blur: 0.2 * u, color: hx("#783e2e")); c.setFillColor(hx("#000000"))
        for _ in 0..<2 { c.addPath(inv); c.fillPath(using: .evenOdd) }
        c.restoreGState()
        // khóm cỏ và sỏi nhỏ ở mép giáp tường
        func open(_ x: Int, _ y: Int) -> Bool { x >= 0 && x < L.W && y >= 0 && y < L.H && !L.wall[x + y * L.W] }
        let co = ["#417439", "#8aa44c", "#548e46"]
        for y in 0..<L.H { for x in 0..<L.W where open(x, y) {
            for (dx, dy) in [(0, -1), (0, 1), (1, 0), (-1, 0)] where !open(x + dx, y + dy) {
                let DX = CGFloat(dx), DY = CGFloat(dy)
                for _ in 0..<2 {
                    let o = (r.f() - 0.5) * 0.68, vv = 0.40 + r.f() * 0.07
                    let X = CGFloat(x) + 0.5 + DX * vv + DY * o, Y = CGFloat(y) + 0.5 + DY * vv + DX * o
                    c.saveGState(); c.translateBy(x: X, y: Y)
                    if r.f() < 0.59 { for k in -1...1 { oval(c, CGFloat(k) * 0.042, -0.015, 0.023, 0.05 + r.f() * 0.05, co[k + 1], CGFloat(k) * 0.7) } }
                    else { oval(c, -DX * 0.073, -DY * 0.073, 0.057, 0.032, "#995e42aa"); oval(c, -DX * 0.073, -DY * 0.073 - 0.014, 0.052, 0.027, "#ffe1a0") }
                    c.restoreGState()
                }
            }
        } }
        return (b, p)
    }

    /** playPath: lối đi riêng của Bãi biển (2), Xứ kẹo (4), Rừng nấm (6), Ốc đảo (8). */
    private static func veChuDe(_ L: Level, _ li: Int, _ w: Int, _ mask: CGPath, _ mu: CGPath, _ inv: CGPath, _ u: CGFloat, _ avoid: [CGPoint], _ lop: () -> Lop) -> (Lop, Lop) {
        let Wd = L.W, H = L.H
        var seed = RndW(3724 + li * 59)
        let beach = w == 2, sugar = w == 4, forest = w == 6, oasis = w == 8
        let face: [String] = beach ? ["#ffedbc", "#ffdd9f", "#f5ce87"] : sugar ? ["#ffbfd4", "#ff98b9", "#ffbad5"] : forest ? ["#9878bf", "#7560a0", "#655599"] : ["#ffde94", "#ffc071", "#efaa5e"]
        let base = beach ? "#23585e" : sugar ? "#782b59" : forest ? "#153e3f" : "#713a29"
        let rim = beach ? "#459d9f" : sugar ? "#b6507c" : forest ? "#30665b" : "#aa622d"
        func open(_ x: Int, _ y: Int) -> Bool { x >= 0 && y >= 0 && x < Wd && y < H && !L.wall[y * Wd + x] }
        func pick(_ a: [String]) -> String { a[min(a.count - 1, Int(seed.f() * CGFloat(a.count)))] }
        func dot(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ c: String) { oval(g, x, y, r, r, c) }

        // lớp dưới: đất viền đậm có bóng, rồi gờ màu (không nhuộm đêm). Chỉ lộ ra ngoài hình lối đi nên chỗ giao không có đường nối.
        let b = lop(), bc = b.c
        bc.saveGState(); bc.setShadow(offset: CGSize(width: 0, height: -0.075 * u), blur: 0.118 * u, color: hx("#04122ca6"))
        bc.translateBy(x: 0, y: 0.043); bc.addPath(mu); bc.setStrokeColor(hx(base)); bc.setLineWidth(0.119); bc.strokePath()
        bc.restoreGState()
        bc.addPath(mu); bc.setStrokeColor(hx(rim)); bc.setLineWidth(0.1); bc.strokePath()

        // mặt đường
        let p = lop(), c = p.c
        c.saveGState(); c.addPath(mask); c.clip()
        c.drawLinearGradient(grad(face.map(hx)), start: CGPoint(x: 0, y: 1), end: CGPoint(x: 0, y: CGFloat(H)), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        if sugar {
            var a = -CGFloat(H)
            while a < CGFloat(Wd) + 1 {
                line(c, "#fff1eaa3", 0.30, [CGPoint(x: a, y: CGFloat(H)), CGPoint(x: a + CGFloat(H), y: 0)])
                line(c, "#fff6f5aa", 0.042, [CGPoint(x: a + 0.315, y: CGFloat(H)), CGPoint(x: a + CGFloat(H) + 0.315, y: 0)])
                a += 0.84
            }
        }
        if forest {
            // phiến đá bo mềm, to nhỏ không đều, chung mạch nối, bóng tím nhạt
            var jt = [[CGPoint]](repeating: [CGPoint](repeating: .zero, count: Wd + 1), count: H + 1)
            for y in 0...H { for x in 0...Wd { let a = (seed.f() - 0.5) * 0.22, b = (seed.f() - 0.5) * 0.25; jt[y][x] = CGPoint(x: a, y: b) } }
            for y in 1..<max(1, H - 1) { for x in 1..<max(1, Wd - 1) where open(x, y) {
                let co = [(0, 0), (1, 0), (1, 1), (0, 1)].map { (a, b) -> CGPoint in let j = jt[y + b][x + a]; return CGPoint(x: CGFloat(x + a) + j.x, y: CGFloat(y + b) + j.y) }
                func bl(_ a: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint { CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t) }
                let e = CGMutablePath(); e.move(to: bl(co[3], co[0], 0.5))
                for k in 0..<4 { let q = co[k], vv = 0.10 + seed.f() * 0.15; e.addLine(to: bl(q, co[(k + 3) % 4], vv)); e.addQuadCurve(to: bl(q, co[(k + 1) % 4], vv), control: q) }
                e.closeSubpath()
                let mid = pick(["#c2b0ed", "#bcb1e6", "#b8b5e9"])
                c.saveGState(); c.addPath(e); c.clip()
                c.drawLinearGradient(grad(["#e3d2f8", mid, "#9d8cca"].map(hx)), start: CGPoint(x: x, y: y), end: CGPoint(x: CGFloat(x) + 0.28, y: CGFloat(y) + 1.1), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
                c.translateBy(x: 0, y: 0.042); c.addPath(e); c.setStrokeColor(hx("#fff5ff78")); c.setLineWidth(0.031); c.strokePath()
                c.restoreGState()
                c.addPath(e); c.setStrokeColor(hx("#614881b3")); c.setLineWidth(0.029); c.strokePath()
            } }
        }
        if oasis {
            for y in 0..<H { for x in 0..<Wd where open(x, y) {
                let vt = (open(x, y - 1) || open(x, y + 1)) && !(open(x + 1, y) || open(x - 1, y))
                c.saveGState(); c.translateBy(x: CGFloat(x) + 0.5, y: CGFloat(y) + 0.5); if vt { c.rotate(by: .pi / 2) }
                if (vt ? open(x, y - 1) : open(x - 1, y)) && seed.f() < 0.74 {
                    let mk = [(-0.5, -0.5), (-0.48, -0.12), (-0.52, 0.18), (-0.5, 0.5)].map { CGPoint(x: $0.0, y: $0.1) }
                    line(c, "#af633c60", 0.028, mk); line(c, "#fff3c078", 0.016, mk.map { CGPoint(x: $0.x + 0.027, y: $0.y) })
                }
                for _ in 0..<3 { let a = seed.f() * 0.65 - 0.4, b = seed.f() * 0.86 - 0.43; line(c, "#fbebaf77", 0.014, [CGPoint(x: a, y: b), CGPoint(x: a + 0.08 + seed.f() * 0.17, y: b)]) }
                c.restoreGState()
            } }
        }
        for j in 0..<((beach ? 21 : 8) * Wd * H) {
            let x = seed.f() * CGFloat(Wd), y = seed.f() * CGFloat(H)
            if !open(Int(x), Int(y)) { continue }
            let r = pow(seed.f(), 3)
            if j % 11 == 0 { oval(c, x, y, 0.09 + 0.18 * r, 0.05 + 0.09 * r, "#fff7d52a", seed.f() * 2) }
            else { oval(c, x, y, 0.009 + r * 0.024, 0.007 + r * 0.009, j % 3 != 0 ? "#fff9e785" : "#6b34583b", seed.f() * 3) }
        }
        // bóng trong và gờ mép bám theo hình ngược của lối đi: liền mạch cả ở góc trong
        func inset(_ col: String, _ blur: CGFloat, _ dy: CGFloat = 0) {
            c.saveGState(); c.setShadow(offset: CGSize(width: 0, height: -dy * u), blur: blur * u, color: hx(col))
            c.setFillColor(hx("#000000")); c.addPath(inv); c.fillPath(using: .evenOdd); c.restoreGState()
        }
        func lip(_ width: CGFloat, _ col: String, _ dy: CGFloat = 0) {
            c.saveGState(); c.translateBy(x: 0, y: dy)
            c.setFillColor(hx(col)); c.addPath(inv); c.fillPath(using: .evenOdd)
            c.setStrokeColor(hx(col)); c.setLineWidth(2 * width); c.addPath(mu); c.strokePath()
            c.restoreGState()
        }
        if beach { inset("#9c5938df", 0.155); lip(0.049, "#a1ebdf"); lip(0.025, "#fff6d2") }
        else if sugar { inset("#cf3d78", 0.145, -0.037); lip(0.052, "#fff0d5"); lip(0.024, "#ffcbde"); inset("#fff5dc", 0.049, 0.04) }
        else if forest { inset("#362655f0", 0.166); lip(0.039, "#518b81"); lip(0.021, "#82ba92") }
        else { inset("#974621e6", 0.116, -0.036); lip(0.099, "#ffdf86"); lip(0.079, "#258988"); lip(0.032, "#ffdf86"); lip(0.012, "#d58e43") }
        c.restoreGState()

        // hoạ tiết nhỏ dọc mép đường (vỏ sò, cốm đường, rêu và nấm, ngọc). Trục y dương luôn hướng vào lòng đường.
        func shell() {
            c.saveGState(); c.translateBy(x: 0, y: 0.152); c.rotate(by: seed.f() * 1.8 - 0.9); c.scaleBy(x: 1.09, y: 1.09)
            oval(c, 0, 0.022, 0.123, 0.078, "#ad67447d")
            for j in -2...2 { let t = CGFloat(j) * 0.45; oval(c, 0.078 * sin(t), 0.056 - 0.078 * cos(t), 0.042, 0.09, j % 2 != 0 ? "#f99472" : "#fff8de", t) }
            oval(c, 0, 0.065, 0.045, 0.022, "#ffe3b5"); c.restoreGState()
        }
        func moss() {
            for k in -2...2 {
                let x = 0.063 * CGFloat(k), y = 0.019 * seed.f() - 0.033, r = 0.04 + 0.046 * seed.f()
                oval(c, x, y, r, 0.61 * r, "#214b56")
                ovalLin(c, x, y - 0.017, r, 0.57 * r, CGPoint(x: x, y: y - 0.063), CGPoint(x: x, y: y + 0.03), ["#a3d89c", "#479d8b", "#326b62"])
            }
        }
        func mushrooms() {
            for (x, h) in [(CGFloat(-0.074), CGFloat(0.153)), (0.059, 0.099)] {
                c.saveGState(); c.translateBy(x: x, y: -0.012); c.scaleBy(x: h, y: h); c.rotate(by: x * 3)
                oval(c, 0, 0.17, 0.19, 0.46, "#ffecbb")
                ovalLin(c, 0, -0.18, 0.54, 0.39, CGPoint(x: 0, y: -0.62), CGPoint(x: 0, y: 0.23), ["#ffb3b7", "#ee5171", "#ad345a"])
                oval(c, 0, 0.02, 0.48, 0.12, "#ffc7a7")
                dot(c, -0.18, -0.29, 0.092, "#fff6cd"); dot(c, 0.19, -0.2, 0.073, "#ffe3c3"); c.restoreGState()
            }
        }
        let jewel = CGMutablePath(); jewel.move(to: CGPoint(x: -0.132, y: 0.054)); jewel.addLine(to: CGPoint(x: 0, y: -0.028)); jewel.addLine(to: CGPoint(x: 0.132, y: 0.054)); jewel.addLine(to: CGPoint(x: 0, y: 0.143)); jewel.closeSubpath()
        for y in 0..<H { for x in 0..<Wd where open(x, y) {
            let idx = x + y * Wd
            if idx == L.front || L.web[idx] || L.flo[idx] != 0 || L.cong[idx] || L.nut[idx] || L.vong.contains(idx) { continue }
            for (dx, dy) in [(0, -1), (1, 0), (0, 1), (-1, 0)] where !open(x + dx, y + dy) {
                let X = CGFloat(x) + 0.5 + CGFloat(dx) * 0.428, Y = CGFloat(y) + 0.5 + CGFloat(dy) * 0.428
                if avoid.contains(where: { abs(X - $0.x) < 0.5 && abs(Y - $0.y) < 0.67 }) { continue }
                let rot = atan2(CGFloat(dx), CGFloat(-dy))
                c.saveGState(); c.translateBy(x: X, y: Y); c.rotate(by: rot)
                if beach {
                    for _ in 0..<4 { let t = seed.f() * 0.56 - 0.28, h = 0.016 + seed.f() * 0.033; dot(c, t, 0.025 + seed.f() * 0.038, h, "#fff7e2cf") }
                    if seed.f() < 0.22 { shell() }
                    else if seed.f() < 0.52 { for i in 0..<3 { let col = pick(["#cb9977", "#ffeabd", "#a8d5c5"]); oval(c, 0.078 * CGFloat(i) - 0.085, 0.103 + seed.f() * 0.055, 0.045, 0.025, col, seed.f() - 0.5) } }
                } else if sugar {
                    for j in -1...1 {
                        let t = CGFloat(j) * 0.19 + (seed.f() - 0.5) * 0.08, a = seed.f() * 3.14, bb = 0.114 + seed.f() * 0.079
                        let col = pick(["#b14e94", "#fff9d2", "#77f1ee", "#ec5573", "#ffe388"])
                        if seed.f() < 0.26 { dot(c, t, bb, 0.034, "#fffbd4"); continue }
                        let end = CGPoint(x: t + cos(a) * 0.077, y: bb + sin(a) * 0.068)
                        line(c, "#ab33624d", 0.056, [CGPoint(x: t, y: bb + 0.008), end]); line(c, col, 0.045, [CGPoint(x: t, y: bb), end])
                    }
                } else if forest {
                    if seed.f() < 0.7 {
                        moss()
                        if seed.f() < 0.22 { c.saveGState(); c.translateBy(x: 0, y: -0.058); c.rotate(by: -rot); c.scaleBy(x: 1.35, y: 1.35); mushrooms(); c.restoreGState() }
                        else { for _ in 0..<3 { let xx = seed.f() * 0.37 - 0.185, yy = seed.f() * 0.103 + 0.041; ovalRad(c, xx, yy, 0.094, ["#adfff7b0", "#7ff5e344", "#70dada00"]); dot(c, xx, yy, 0.02, "#e1fff0") } }
                    }
                } else if oasis {
                    c.setFillColor(hx("#166f79")); c.addPath(jewel); c.fillPath()
                    c.setStrokeColor(hx("#fff1b9")); c.setLineWidth(0.018); c.addPath(jewel); c.strokePath()
                    dot(c, 0, 0.055, 0.024, "#ffdb77"); for d in [CGFloat(-1), 1] { dot(c, 0.181 * d, 0.05, 0.021, "#fff2aa") }
                }
                c.restoreGState()
            }
        } }
        return (b, p)
    }
}

// Lớp hiệu ứng hạt trên bàn chơi, chuyển từ lớp WebGL2 "LOP" của bản web (demos/ban-app-21-12/game.html).
// Bộ máy hạt (them, phun, hinh, no, hen, chayHat, ghiHat) chép nguyên logic web; phần vẽ dùng Metal với shader
// dịch từ GLSL (LopShader.swift). Dữ liệu bộ hiệu ứng đọc từ assets/bom.json (30 bộ); như bản Android, bàn chơi đổi bộ
// theo nhóm 10 màn (doiBo), thắng màn theo kiểu của bộ, có vầng sáng trên trời (troi) và dải đuôi cả lúc chơi. Đơn vị toạ độ: ô của mê cung, như web.
//
// Không làm: phần làm cong cảnh (congF) vì phải chụp lại cả bàn chơi mỗi khung, độ lệch chỉ 1–4 điểm; rung và
// lệch màu (rung, ch) vì chưa tới 1 điểm. Hai việc này ghi trong demos/ios-hieu-ung/danh-sach-hieu-ung.md.

import UIKit
import Metal
import QuartzCore

final class Lop {
    typealias V3 = SIMD3<Float>
    typealias V2 = SIMD2<Float>

    // ---------- dữ liệu bộ hiệu ứng (bom.json) ----------
    struct HinhE { var k = 30; var r: Float = 1; var d: Float = 1; var m = 0; var dl: Float = 0; var dy: Float = 0; var asp: Float = 0.88; var a: Float = 1 }
    struct PhunE { var k = 0; var n0: Float = 1; var mo = "no"; var v: Float = 2.4; var s: Float = 1; var l: Float = 1; var m = 4; var tre: Float = 0 }
    struct NoE { var h: [HinhE] = []; var p: [PhunE] = []; var f: Float = 0; var r: Float = 0 }
    struct NenE { var k = 0; var hz: Float = 1; var mo = "lo"; var s: Float = 1; var a: Float = 0.5; var m = 4 }
    struct Bo {
        var ten = ""
        var p1 = V3(1, 0.81, 0.37), p2 = V3(1, 0.95, 0.76)
        var duong = 0, lap = 1, roi = 0, vk = 30
        var tron: Float = 0.25
        var denTat: Float = 0
        var diu: Float = 1
        var bl: Float = 1
        var cham = NoE(), pha = NoE(), nha = NoE(), mang = NoE()
        var denH: [Float]? = nil      // [k, r, t, a, dy, as]
        var denP: PhunE? = nil        // k, hz (ở n0), mo, s
        var nen: [NenE] = []
        var thang: [Any] = ["domsang"]
        /** Thêm theo Lop.Bo của bản Android: tam (hoa giữa lúc pha), hl (hình lớn riêng của bộ), mm/sm (cách chọn màu khi thắng), mx, troi (vầng sáng trên trời: loại, x, y, rộng, cao theo cỡ sân, độ đậm, màu, tuổi). */
        var tam = 0, hl = 0, mm = 5, sm = 5
        var mx: Int? = nil
        var troi: [[Float]] = []
        /** Dải đuôi sau đàn (v của web): chất liệu, nửa bề rộng, đời (giây), hạt rơi dọc đường [kiểu, số/giây, cỡ, màu]. */
        var v = VE()
    }
    struct VE { var m = 0; var w: Float = 0.36; var l: Float = 0.8; var r: [(k: Int, hz: Float, s: Float, m: Int)] = [] }

    private static func so(_ a: [Any], _ i: Int, _ d: Float) -> Float { i < a.count ? (a[i] as? NSNumber)?.floatValue ?? d : d }
    private static func chu(_ a: [Any], _ i: Int, _ d: String) -> String { i < a.count ? (a[i] as? String) ?? d : d }
    private static func hinhE(_ a: [Any]) -> HinhE {
        HinhE(k: Int(so(a, 0, 30)), r: so(a, 1, 1), d: so(a, 2, 1), m: Int(so(a, 3, 0)), dl: so(a, 4, 0), dy: so(a, 5, 0), asp: so(a, 6, 0.88), a: so(a, 7, 1))
    }
    private static func phunE(_ a: [Any]) -> PhunE {
        PhunE(k: Int(so(a, 0, 0)), n0: so(a, 1, 1), mo: chu(a, 2, "no"), v: so(a, 3, 2.4), s: so(a, 4, 1), l: so(a, 5, 1), m: Int(so(a, 6, 4)), tre: so(a, 7, 0))
    }
    private static func noE(_ o: Any?) -> NoE {
        guard let o = o as? [String: Any] else { return NoE() }
        var r = NoE()
        r.h = (o["h"] as? [[Any]] ?? []).map(hinhE)
        r.p = (o["p"] as? [[Any]] ?? []).map(phunE)
        r.f = (o["f"] as? NSNumber)?.floatValue ?? 0
        r.r = (o["r"] as? NSNumber)?.floatValue ?? 0
        return r
    }
    private static func mau3(_ o: Any?, _ d: V3) -> V3 {
        guard let a = o as? [NSNumber], a.count >= 3 else { return d }
        return V3(a[0].floatValue / 255, a[1].floatValue / 255, a[2].floatValue / 255)
    }
    static func docBo(_ o: [String: Any]) -> Bo {
        var b = Bo()
        b.ten = o["n"] as? String ?? ""
        b.p1 = mau3(o["p1"], b.p1); b.p2 = mau3(o["p2"], b.p2)
        b.duong = (o["duong"] as? NSNumber)?.intValue ?? 0
        b.lap = (o["lap"] as? NSNumber)?.intValue ?? 1
        b.roi = (o["roi"] as? NSNumber)?.intValue ?? 0
        b.vk = (o["vk"] as? NSNumber)?.intValue ?? 30
        b.tron = (o["tron"] as? NSNumber)?.floatValue ?? 0.25
        b.denTat = (o["denTat"] as? NSNumber)?.floatValue ?? 0
        b.diu = (o["diu"] as? NSNumber)?.floatValue ?? 1
        b.bl = (o["bl"] as? NSNumber)?.floatValue ?? 1
        b.cham = noE(o["cham"]); b.pha = noE(o["pha"]); b.nha = noE(o["nha"]); b.mang = noE(o["mang"])
        if let d = o["den"] as? [String: Any] {
            if let h = d["h"] as? [Any] { b.denH = (0..<6).map { so(h, $0, [30, 1, 0.4, 0.5, 0, 1][$0]) } }
            if let p = d["p"] as? [Any] { b.denP = PhunE(k: Int(so(p, 0, 0)), n0: so(p, 1, 1), mo: chu(p, 2, "len"), v: 1, s: so(p, 3, 0.8), l: 1, m: 4) }
        }
        b.nen = (o["nen"] as? [[Any]] ?? []).map { NenE(k: Int(so($0, 0, 0)), hz: so($0, 1, 1), mo: chu($0, 2, "lo"), s: so($0, 3, 1), a: so($0, 4, 0.5), m: Int(so($0, 5, 4))) }
        b.thang = o["thang"] as? [Any] ?? ["domsang", 0, 1]
        b.tam = (o["tam"] as? NSNumber)?.intValue ?? 0
        b.hl = (o["hl"] as? NSNumber)?.intValue ?? 0
        b.mm = (o["mm"] as? NSNumber)?.intValue ?? 5
        b.sm = (o["sm"] as? NSNumber)?.intValue ?? 5
        b.mx = (o["mx"] as? NSNumber)?.intValue
        b.troi = (o["troi"] as? [[Any]] ?? []).map { e in (0..<8).map { so(e, $0, $0 == 6 ? 1 : 0.4) } }
        if let v = o["v"] as? [String: Any] {
            b.v.m = (v["m"] as? NSNumber)?.intValue ?? 0
            b.v.w = (v["w"] as? NSNumber)?.floatValue ?? 0.36
            b.v.l = (v["l"] as? NSNumber)?.floatValue ?? 0.8
            b.v.r = (v["r"] as? [[Any]] ?? []).map { (Int(so($0, 0, 0)), so($0, 1, 1), so($0, 2, 1), Int(so($0, 3, 4))) }
        }
        return b
    }
    /** 10 thế giới × 3 bộ, như BOM của web. */
    static let BOM: [[Bo]] = (Res.json("bom.json") as? [[[String: Any]]] ?? []).map { $0.map(docBo) }

    // ---------- kiểu hạt (Z của web): s cỡ, l đời, g trọng lực, dr cản, tu lượn, vq xoay, vl lật, no nở, a đậm, h tỉ lệ cao, hg hướng theo vận tốc ----------
    private struct Zt { var s: (Float, Float); var l: (Float, Float); var g: Float; var dr: Float; var tu: Float = 0; var vq: Float = 0; var vl: Float = 0; var no: Float = 0; var a: Float = 1; var h: Float = 1; var hg = 0; var lac: Float = 0 }
    private static let Z: [Zt] = [
        Zt(s: (0.12, 0.30), l: (0.5, 1.3), g: 0.5, dr: 2.4),
        Zt(s: (0.18, 0.42), l: (0.5, 1.2), g: 0.3, dr: 2.6, vq: 1.5),
        Zt(s: (0.20, 0.42), l: (0.3, 0.75), g: 1.2, dr: 2.6, h: 0.30, hg: 1),
        Zt(s: (0.12, 0.21), l: (1.5, 3), g: 0.42, dr: 1.8, tu: 1.1, vq: 2.2, vl: 5),
        Zt(s: (0.14, 0.24), l: (1.5, 3), g: 0.55, dr: 1.8, tu: 1.3, vq: 2.4, vl: 4.5),
        Zt(s: (0.10, 0.22), l: (1.2, 2.8), g: 0.35, dr: 1.9, tu: 0.7, vq: 1.2),
        Zt(s: (0.12, 0.23), l: (0.8, 1.7), g: 1.6, dr: 1.7, vq: 4),
        Zt(s: (0.08, 0.15), l: (1.2, 2.6), g: 1.7, dr: 2, tu: 1.1, vq: 5, vl: 13),
        Zt(s: (0.12, 0.34), l: (1, 2.6), g: -0.75, dr: 2.2, tu: 0.8),
        Zt(s: (0.40, 0.8), l: (0.9, 2), g: -0.35, dr: 2.2, vq: 0.5, no: 1.5, a: 0.42),
        Zt(s: (0.20, 0.40), l: (0.35, 0.85), g: -2.4, dr: 2.6, tu: 0.5),
        Zt(s: (0.08, 0.16), l: (0.5, 1.1), g: 5, dr: 0.5, hg: 2),
        Zt(s: (0.12, 0.24), l: (1, 2.1), g: -0.75, dr: 2.1, tu: 0.9, lac: 1),
        Zt(s: (0.17, 0.30), l: (1.6, 3.4), g: -0.45, dr: 1.5, tu: 2.6, vl: 17, lac: 1),
        Zt(s: (0.15, 0.26), l: (1, 2.2), g: -0.8, dr: 2, tu: 0.9, lac: 1),
        Zt(s: (0.10, 0.19), l: (0.7, 1.5), g: 2.6, dr: 1.3, vq: 4),
        Zt(s: (0.12, 0.19), l: (0.9, 1.7), g: 5.5, dr: 0.7, vl: 11),
        Zt(s: (0.22, 0.40), l: (3, 5.2), g: -0.45, dr: 1, tu: 0.5, lac: 0.4),
        Zt(s: (0.07, 0.15), l: (0.5, 1.2), g: 2.2, dr: 1.6),
        Zt(s: (0.12, 0.32), l: (0.6, 1.5), g: 1.4, dr: 3, a: 0.9),
        Zt(s: (0.20, 0.36), l: (1.8, 3.4), g: 0.40, dr: 2, tu: 1.5, vq: 1.2, lac: 1),
        Zt(s: (0.16, 0.30), l: (1.8, 3.6), g: -0.16, dr: 1.7, tu: 1.1, lac: 0.6),
        Zt(s: (0.12, 0.22), l: (1.4, 2.8), g: 0.45, dr: 1.8, tu: 1.1, vq: 2, vl: 3),
        Zt(s: (0.20, 0.34), l: (1.4, 2.8), g: 0.6, dr: 1.7, tu: 1.1, vq: 2),
        Zt(s: (0.13, 0.22), l: (1, 1.9), g: 2.2, dr: 1.5, vq: 3),
        Zt(s: (0.15, 0.25), l: (1, 2), g: 2, dr: 1.5, vq: 3.4),
        Zt(s: (0.13, 0.21), l: (0.9, 1.8), g: 3.2, dr: 1.2, vq: 4),
        Zt(s: (0.15, 0.26), l: (1.3, 2.5), g: -0.35, dr: 1.9, tu: 0.7, lac: 1),
        Zt(s: (0.16, 0.27), l: (1.6, 3), g: -0.22, dr: 1.9, tu: 0.7, lac: 1),
        Zt(s: (0.14, 0.25), l: (1.4, 2.8), g: -0.35, dr: 1.8, tu: 0.8, lac: 1),
    ]
    /** Làm dịu ánh đèn (DIU của web). */
    private let DI = (co: Float(0.74), hinh: Float(0.46), hat: Float(0.8), loe: Float(0.3), den: Float(0.5), quang: Float(0.5))
    /** Bàn chơi của web dịu đi một nửa (soft64 = 0,5 khi chơi đêm, 1 ở khu vườn). */
    var soft: Float = 0.5

    private let MAU0: [V3] = [V3(1, 0.24, 0.20), V3(0.28, 0.90, 0.44), V3(0.27, 0.58, 1), V3(1, 0.80, 0.22), V3(1, 0.54, 0.10), V3(0.70, 0.36, 1)]
    private let TR = V3(1, 0.96, 0.88)
    private(set) var T: Bo
    /** Màn đang chơi (0..99), để chọn bộ và các ngoại lệ theo màn của bản Android. */
    private(set) var li = 0
    /** doiBo của bản Android (BOMAN của web): mỗi 10 màn một bộ, lấy bộ đầu tiên của nhóm. */
    func doiBo(_ i: Int) {
        li = i
        let w = (i / 10) % 10
        guard w < Lop.BOM.count, let t = Lop.BOM[w].first else { return }
        if t.ten != T.ten {
            T = t
            for k in tNen.indices { tNen[k] = 0 }
            for k in tichRoi.indices { tichRoi[k] = 0 }
        }
    }
    /** Màn 41–50: bộ Tiệc kẹo nhẹ hơn lúc thắng (keo41 của bản Android, anh Thực 19/12). */
    private var keo41: Bool { (40...49).contains(li) }

    // ---------- hạt, hình lớn, ảnh vẽ ngay trong khung ----------
    private struct P {
        var x, y: Float; var k: Int; var c: V3
        var vx, vy, s, m, l, g, dr, tu, r, vr, f, vf, sd, no, a, h: Float
        var hg: Int; var lac: Float
        var hx: Float = .nan, hy: Float = 0, hien: Float = 0
    }
    private struct Hinh { var x, y: Float; var k: Int; var w, h, d, t: Float; var c: V3; var a, s: Float }
    private var H: [P] = []
    private var V: [Hinh] = []
    private var I: [SIMD4<Float>] = []         // ngay: 4 vec4 một hình
    private var HEN: [(t: Float, f: () -> Void)] = []
    /** Dải đuôi: vết từng đàn (điểm mới nhất ở đầu) và các đỉnh dải của khung này (10 số một đỉnh). */
    private var TK: [Int: (p: [(x: Float, y: Float, t: Float, L: Float)], L: Float)] = [:]
    private var tichRoi: [Float] = Array(repeating: 0, count: 128)
    private var RB: [Float] = []
    private var DS: [(Int, Int)] = []
    private let MAXR = 6000
    private var tNen: [Float] = Array(repeating: 0, count: 64)
    private var tDen: [Float] = []
    private var rng = SystemRandomNumberGenerator()
    private var time: Float = 0
    private var fl = SIMD4<Float>(0, 0, 0, 0)
    private(set) var xam: Float = 0
    /** Độ sáng của cảnh thắng trên bàn chơi (fx.win của web): 0 lúc đàn cuối về nhà, 1 sau 1 giây. */
    var nang: Float = 0
    private var cap = 1400

    init?() {
        guard let dev = MTLCreateSystemDefaultDevice(), let q = dev.makeCommandQueue() else { return nil }
        self.dev = dev; self.q = q
        T = Lop.BOM.first?.first ?? Bo()
        view = LopView()
        view.metal.device = dev
        dung()
    }

    // ---------- tiện ích ----------
    private func R(_ a: Float, _ b: Float) -> Float { a + Float.random(in: 0..<1, using: &rng) * (b - a) }
    private var rnd: Float { Float.random(in: 0..<1, using: &rng) }
    private let PI2: Float = 6.2832
    private func nhe(_ c: V3, _ t: Float) -> V3 { c + (V3(1, 1, 1) - c) * t }
    private func goc(_ c: Int) -> V3 { c >= 0 && c < 6 ? MAU0[c] : c == 7 ? TR : T.p1 }
    /** Chọn màu: 0 màu của đàn, 1 và 2 màu riêng của bộ, 3 trắng ấm, 4 trộn, 5 cầu vồng, 6 vàng. */
    private func mau(_ s: Int, _ c: Int) -> V3 {
        let e = goc(c)
        switch s {
        case 0: return rnd < 0.18 ? nhe(e, 0.6) : e
        case 1: return T.p1
        case 2: return T.p2
        case 3: return TR
        case 5: return MAU0[Int(rnd * 6) % 6]
        case 6: return V3(1, 0.78, 0.30)
        default: let r = rnd; return r < 0.5 ? e : r < 0.72 ? T.p1 : r < 0.9 ? T.p2 : TR
        }
    }

    @discardableResult
    private func them(_ x: Float, _ y: Float, _ k: Int, _ c: V3, vx: Float = 0, vy: Float = 0, s sM: Float = 1, l lM: Float = 1, g gM: Float = 1, dr drM: Float = 1, a aM: Float = 1) -> Int? {
        if H.count > cap || k < 0 || k >= Lop.Z.count { return nil }
        let z = Lop.Z[k], l = R(z.l.0, z.l.1) * lM, s = R(z.s.0, z.s.1) * sM
        H.append(P(x: x, y: y, k: k, c: c, vx: vx, vy: vy, s: s, m: l, l: l, g: z.g * gM, dr: z.dr * drM, tu: z.tu,
                   r: z.hg > 0 ? 0 : z.lac > 0 ? R(-0.3, 0.3) : R(0, PI2), vr: z.vq > 0 ? R(-z.vq, z.vq) : 0,
                   f: R(0, PI2), vf: z.vl > 0 ? R(0.6, 1) * z.vl : 0, sd: rnd, no: z.no, a: z.a * aM, h: z.h, hg: z.hg, lac: z.lac))
        return H.count - 1
    }

    private func phun(_ x: Float, _ y: Float, _ c: Int, _ e: PhunE, he: Float = 1) {
        let n = Int((e.n0 * he * (e.n0 > 1 ? soft : 1)).rounded())
        guard n > 0 else { return }
        for i in 0..<n {
            let u = Float(i) / Float(n), a = R(0, PI2), q = R(0.25, 1) * e.v
            var px = x, py = y, vx: Float = 0, vy: Float = 0, lM = e.l, gM: Float = 1, hut = false
            switch e.mo {
            case "no": vx = cos(a) * q; vy = sin(a) * q * 0.88; px += vx * 0.06; py += vy * 0.06
            case "vong": let b = u * PI2; vx = cos(b) * e.v; vy = sin(b) * e.v * 0.88; px += cos(b) * 0.2; py += sin(b) * 0.2
            case "len": let b = -1.5708 + R(-0.62, 0.62); vx = cos(b) * q; vy = sin(b) * q * 1.15; px += R(-0.3, 0.3); py += R(-0.1, 0.2)
            case "phun": let b = -1.5708 + R(-0.5, 0.5); vx = cos(b) * q * 1.2; vy = sin(b) * q * 1.7
            case "xoay": let b = u * PI2 * 2, r = 0.25 + 0.7 * u; px += cos(b) * r; py += sin(b) * r * 0.88
                vx = -sin(b) * e.v + cos(b) * e.v * 0.45; vy = (cos(b) * e.v + sin(b) * e.v * 0.45) * 0.88
            case "hut": let r = R(1.1, 2.1) * min(1.5, e.v / 2); px += cos(a) * r; py += sin(a) * r * 0.88
                vx = -sin(a) * 1.6; vy = cos(a) * 1.4; lM = 0.5 * e.l; gM = 0; hut = true
            case "tan": px += cos(a) * R(0, 0.55); py += sin(a) * R(0, 0.45); vx = cos(a) * q * 0.3; vy = -R(0.2, 0.8) * e.v * 0.5
            default: break
            }
            if let j = them(px, py, e.k, mau(e.m, c), vx: vx, vy: vy, s: e.s, l: lM, g: gM), hut { H[j].hx = x; H[j].hy = y }
        }
    }

    /** Hình lớn: vòng, tia, xoáy, loé… (kiểu 30–55). */
    private func hinh(_ x: Float, _ y: Float, _ c: Int, _ e: HinhE, ph: Float = 1) {
        let ph = ph * soft.squareRoot()
        let col = e.m == 0 ? goc(c) : mau(e.m, c)
        V.append(Hinh(x: x, y: y + e.dy, k: e.k, w: e.r * ph, h: e.r * ph * e.asp, d: e.d, t: -e.dl, c: col, a: e.a, s: rnd * 7))
    }
    private func hinh(_ x: Float, _ y: Float, _ c: Int, _ a: [Float], ph: Float = 1) {
        func v(_ i: Int, _ d: Float) -> Float { i < a.count ? a[i] : d }
        hinh(x, y, c, HinhE(k: Int(v(0, 30)), r: v(1, 1), d: v(2, 1), m: Int(v(3, 0)), dl: v(4, 0), dy: v(5, 0), asp: v(6, 0.88), a: v(7, 1)), ph: ph)
    }
    private func phun(_ x: Float, _ y: Float, _ c: Int, _ k: Int, _ n: Float, _ mo: String, _ v: Float, _ s: Float, _ l: Float, _ m: Int) {
        phun(x, y, c, PhunE(k: k, n0: n, mo: mo, v: v, s: s, l: l, m: m))
    }
    private func hen(_ s: Float, _ f: @escaping () -> Void) { HEN.append((s, f)) }
    private func chop(_ a: Float, _ c: Int) { let q = goc(c); fl = SIMD4(q.x, q.y, q.z, soft * a) }

    private func no(_ x: Float, _ y: Float, _ c: Int, _ o: NoE, ph: Float = 1, he: Float = 1) {
        for e in o.h { hinh(x, y, c, e, ph: ph) }
        for e in o.p { if e.tre > 0 { hen(e.tre) { [weak self] in self?.phun(x, y, c, e, he: he) } } else { phun(x, y, c, e, he: he) } }
        if o.f > 0 { chop(o.f, c) }
    }

    // ---------- sự kiện trong màn chơi (ghi đè fx… của web) ----------
    /** Vào màn (vaoMan của bản Android): đổi bộ theo màn; F41 (6.1.3) bỏ vòng sóng lan từ nhà, chỉ còn từng đèn bung hạt theo khoảng cách tới nhà. */
    func vaoMan(li: Int, nha: CGPoint, den: [(CGPoint, Int)], cao: Int) {
        doiBo(li); daThangL = false
        let hx = Float(nha.x), hy = Float(nha.y)
        for (p, c) in den {
            let x = Float(p.x), y = Float(p.y)
            hen(0.25 + hypot(x - hx, y - hy) * 0.075) { [weak self] in
                guard let s = self else { return }
                s.phun(x, y, c, s.T.duong, 7, "no", 1.3, 0.8, 0.9, 0)
                s.hinh(x, y, c, [30, 0.95, 0.55, 0, 0, 0, 1, 0.65])
            }
        }
    }
    /** Đèn bật (on) hay tắt. */
    func den(_ p: CGPoint, _ c: Int, on: Bool, j: Int) {
        let x = Float(p.x), y = Float(p.y)
        if on {
            if j < tDen.count { tDen[j] = 0 }
            let q = H.count, v = V.count, k = T.diu
            // anh Khải 19/12 (bản Android): Màn 11–20 bật đèn bung sáng như Màn 6–10 (bộ "Bụi đom đóm"), phần khác của "Mùa gặt" giữ nguyên
            let ch = (10...19).contains(li) ? (Lop.BOM.first?.first?.cham ?? T.cham) : T.cham
            no(x, y, c, ch, ph: DI.co)
            for i in v..<V.count { V[i].a *= DI.hinh * k }
            for i in q..<H.count { H[i].a *= DI.hat * (k < 1 ? 0.85 : 1) }
            hinh(x, y, c, [41, 1.5 * DI.co, 0.28, 0, 0, 0, 1, 0.9 * DI.loe])
        } else {
            hinh(x, y, 7, [30, 0.9, 0.5, 0, 0, 0, 1, 0.5])
            phun(x, y - 0.2, 7, 9, 5, "len", 1.1, 0.55, 0.8, 3)
            phun(x, y, c, T.duong, 7, "no", 1, 0.7, 0.7, 0)
        }
    }
    /** Đàn vướng mạng nhện. */
    func mang(_ p: CGPoint, _ c: Int) { no(Float(p.x), Float(p.y), c, T.mang) }
    /** Đàn đậu ở hoa. */
    func dau(_ p: CGPoint, _ c: Int) {
        var o = NoE()
        if var h = T.cham.h.first { h.a = 0.7; o.h = [h] }
        o.p = Array(T.cham.p.prefix(2))
        no(Float(p.x), Float(p.y), c, o, ph: 0.62, he: 0.5)
    }
    /** Hoa tách một đàn thành hai màu. */
    func tach(_ p: CGPoint, _ qa: Int, _ qb: Int) {
        let x = Float(p.x), y = Float(p.y)
        hinh(x, y, 7, [45, 3.2, 0.45, 3])
        for (c, s) in [(qa, Float(-1)), (qb, Float(1))] {
            var o = NoE(); o.h = Array(T.pha.h.prefix(2))
            no(x + s * 0.45, y, c, o, ph: 0.62)
            for e in T.pha.p.prefix(2) {
                let n = H.count
                phun(x, y, c, PhunE(k: e.k, n0: e.n0 * 0.6, mo: "no", v: e.v, s: e.s, l: e.l, m: 0))
                for q in n..<H.count { H[q].vx += s * 2.4 }
            }
        }
    }
    /** Lùi lại: mỗi đàn còn trên bàn có xoáy nhỏ và hạt bị hút vào. */
    func lui(_ dan: [(CGPoint, Int)]) {
        for (p, c) in dan {
            let x = Float(p.x), y = Float(p.y)
            hinh(x, y, c, [37, 1.15, 0.6, 0, 0, 0, 0.88, 0.8])
            phun(x, y, c, T.duong, 8, "hut", 1.6, 0.8, 0.9, 0)
        }
    }
    /** Hết đốm sáng: cảnh ngả xám, khói bốc từ các đàn, bụi rơi từ trên xuống. */
    func hetDom(_ dan: [(CGPoint, Int)], rong: Int) {
        xam = 0.0001
        for (p, c) in dan { phun(Float(p.x), Float(p.y), c, 9, 4, "tan", 1, 0.9, 1.6, 0) }
        let W = Float(rong)
        for i in 0..<4 {
            hen(Float(i) * 0.35) { [weak self] in
                guard let s = self else { return }
                for _ in 0..<9 { s.them(s.R(0, W), s.R(-0.8, 0), s.T.roi, s.nhe(s.mau(4, 2), 0.1), vy: s.R(0.6, 1.4), s: 0.9, l: 1.6, g: 0.8, a: 0.6) }
            }
        }
    }
    /** Hạt nhỏ của bàn chơi (spark của web khi có lớp này). c: 0–5 màu, 6 vàng, khác là trắng. */
    func spark(_ x: CGFloat, _ y: CGFloat, _ vx: CGFloat, _ vy: CGFloat, _ life: CGFloat, _ c: Int, lap: Bool = false) {
        let k = lap ? T.lap : rnd < T.tron ? T.duong : 0
        let col = c == 6 ? V3(1, 0.80, 0.40) : mau(0, c >= 0 && c < 6 ? c : 7)
        them(Float(x), Float(y), k, col, vx: Float(vx), vy: Float(vy), s: k == 0 ? 0.85 : 0.62, l: Float(life) * 0.8)
    }
    /** Thắng màn theo bộ (thang của bản Android): domsang, phaohoa, mua, cot, xoan, dentroi, no, song, xu. den: thân đèn và màu. */
    private var daThangL = false
    private func ph(_ k: Int, _ n: Float, _ mo: String, _ v: Float, _ s: Float, _ l: Float, _ m: Int) -> PhunE { PhunE(k: k, n0: n, mo: mo, v: v, s: s, l: l, m: m) }
    func thang(nha: CGPoint, rong: Int, cao: Int, den: [(CGPoint, Int)] = []) {
        if daThangL { return }
        daThangL = true
        let t = T
        var a = t.thang.dropFirst().map { ($0 as? NSNumber)?.intValue ?? 0 }
        if a.isEmpty { a = [0] }
        let hx = Float(nha.x), hy = Float(nha.y), W = Float(rong), Hh = Float(cao)
        switch t.thang.first as? String ?? "domsang" {
        case "phaohoa":
            for i in 0..<11 {
                hen(0.1 + Float(i) * 0.27 + R(0, 0.1)) { [weak self] in
                    guard let s = self else { return }
                    let x = s.R(0.6, W - 0.6), y = s.R(0.4, Hh * 0.62), c = s.ri6(), x0 = x + s.R(-1, 1), d: Float = 0.38
                    for q in 0..<9 {
                        s.hen(Float(q) * d / 9) { [weak s] in
                            guard let s = s else { return }
                            let u = Float(q) / 9, e = 1 - (1 - u) * (1 - u)
                            s.them(x0 + (x - x0) * u, Hh * 0.95 + (y - Hh * 0.95) * e, 0, V3(1, 0.85, 0.55), vy: 0.4, s: 0.9, l: 0.5)
                        }
                    }
                    s.hen(d) { [weak s] in
                        guard let s = s else { return }
                        let k = a[i % a.count]
                        s.hinh(x, y, c, [41, 2.6, 0.35, 0, 0, 0, 1])
                        s.hinh(x, y, c, [i % 3 == 0 ? 35 : 30, 2.3, 0.95, 0, 0, 0, 1, 0.8])
                        s.phun(x, y, c, s.ph(2, 26, "vong", 4.6, 1.15, 1.2, 0))
                        s.phun(x, y, c, s.ph(k, 24, "no", 3.7, 1, 1.15, i % 2 == 1 ? 0 : 4))
                        s.phun(x, y, c, s.ph(1, 12, "no", 2.4, 1, 1.5, 3))
                        s.chop(0.10, c)
                    }
                }
            }
        case "mua":
            for i in 0..<30 {
                hen(Float(i) * 0.12) { [weak self] in
                    guard let s = self else { return }
                    for _ in 0..<6 {
                        let k = a[s.ri(a.count)]
                        s.them(s.R(-0.5, W + 0.5), s.R(-1.4, -0.4), k, s.mau(t.mm, s.ri6()), vx: s.R(-0.8, 0.8), vy: s.R(1.4, 3), s: 1.25, l: 1.7, g: Lop.Z[k].g < 0 ? -1.2 : 1, dr: 0.6)
                    }
                }
            }
            for i in 0..<5 {
                hen(0.1 + Float(i) * 0.4) { [weak self] in
                    guard let s = self else { return }
                    let x: Float = i % 2 == 1 ? 0.2 : W - 0.2
                    s.phun(x, Hh * 0.8, i, s.ph(a[0], 26, "phun", 5.4, 1.15, 1.3, 5))
                    s.phun(x, Hh * 0.8, i, s.ph(2, 12, "phun", 5.5, 1, 1, 0))
                }
            }
        case "cot":
            // anh Khải 19/12 (bản Android): Màn 11–20 bỏ loang sáng lúc thắng (chùm tia trắng phủ cả màn và 9 vòng sáng loang từ nhà) vì nhìn như lag
            let loang = !(10...19).contains(li)
            hinh(hx, hy - 1.2, 6, [36, 2.1, 3.2, 1, 0, 1.9, 3.2, 1])
            if loang { hinh(hx, hy, 6, [35, Hh * 0.85, 3.4, 1, 0, 0, 1, 0.9]) }
            for i in 0..<9 {
                hen(0.2 + Float(i) * 0.3) { [weak self] in
                    guard let s = self else { return }
                    if loang { s.hinh(hx, hy + 0.3, i % 6, [Float(t.vk), 3 + Float(i) * 0.8, 1.3, i % 2 == 1 ? 2 : 0]) }
                    s.phun(hx, hy, i % 6, s.ph(a[i % a.count], 22, "phun", 5.2, 1.2, 1.5, 5))
                }
            }
            for (j, d) in den.enumerated() {
                let x = Float(d.0.x), y = Float(d.0.y)
                hen(0.5 + Float(j) * 0.13) { [weak self] in
                    guard let s = self else { return }
                    s.hinh(x, y, d.1, [36, 0.75, 1.8, 0, 0, -0.9, 2.4, 0.9])
                    s.phun(x, y, d.1, s.ph(a[0], 8, "len", 2.6, 1, 1.2, 0))
                }
            }
        case "xoan":
            let x = W / 2, y = Hh * 0.45
            hinh(x, y, 6, [37, W * 0.72, 3.6, 1, 0, 0, 1, 0.5]); hinh(x, y, 6, [37, W * 0.5, 3.2, 2, 0.3, 0, 1, 0.42])
            for i in 0..<24 {
                hen(Float(i) * 0.1) { [weak self] in
                    guard let s = self else { return }
                    for q in 0..<3 {
                        let b = Float(i) * 0.62 + Float(q) * 2.094, r = 0.5 + Float(i) * 0.17
                        s.them(x + cos(b) * r, y + sin(b) * r, a[(i + q) % a.count], s.mau(5, 0), vx: -sin(b) * 3.4, vy: cos(b) * 3.1, s: 1.2, l: 1.5, g: 0.1, dr: 0.6)
                        s.them(x + cos(b) * r, y + sin(b) * r, 1, s.TR)
                    }
                }
            }
            hen(2.1) { [weak self] in
                guard let s = self else { return }
                s.hinh(x, y, 6, [41, W * 0.7, 0.6, 3, 0, 0, 1]); s.hinh(x, y, 6, [30, W * 0.9, 1.2, 1, 0, 0, 1])
                s.phun(x, y, 3, s.ph(a[0], 60, "no", 6, 1.2, 1.5, 5)); s.chop(0.3, 7)
            }
        case "dentroi":
            for i in 0..<34 {
                hen(Float(i) * 0.085) { [weak self] in
                    guard let s = self else { return }
                    let k = i % 3 != 0 ? a[0] : a[a.count - 1]
                    s.them(s.R(0, W), Hh * s.R(0.55, 1.02), k, s.mau(t.mm, 0), vx: s.R(-0.25, 0.25), vy: -s.R(1.2, 2.6), s: s.R(0.9, 1.6), l: 1.2, g: 1, dr: 0.15)
                }
            }
            for (j, d) in den.enumerated() {
                let x = Float(d.0.x), y = Float(d.0.y)
                hen(0.2 + Float(j) * 0.1) { [weak self] in
                    guard let s = self else { return }
                    s.phun(x, y, d.1, s.ph(0, 10, "len", 2.2, 1, 1.3, 0)); s.hinh(x, y, d.1, [30, 1.4, 0.9])
                }
            }
            hinh(W / 2, Hh * 0.2, 6, [46, W * 0.75, 4, 1, 0, 0, 0.5, a[0] == 0 ? 0.7 : 0.3])
        case "no":
            // F45 (6.1.3): hoa nở nhẹ đi — bỏ quầng sen, vòng trắng, sóng; ít hạt, màu chủ đạo
            let x = W / 2, y = Hh * 0.46, k = t.hl > 0 ? t.hl : 34
            phun(x, y, 6, ph(a[0], 24, "hut", 5, 1.1, 1.6, 4))
            hen(0.55) { [weak self] in guard let s = self else { return }; s.chop(0.12, 7); s.phun(x, y, 6, s.ph(a[0], 32, "no", 5.2, 1.1, 1.4, 4)) }
            for i in 0..<4 {
                hen(0.95 + Float(i) * 0.4) { [weak self] in
                    guard let s = self else { return }
                    let u = s.R(0.6, W - 0.6), v = s.R(0.3, Hh * 0.75)
                    s.hinh(u, v, 6, [Float(k), s.R(1, 1.4), 1.6, 5, 0, 0, 1, 0.6]); s.phun(u, v, 6, s.ph(a[i % a.count], 8, "no", 2.4, 1, 1.2, 4))
                }
            }
        case "song":
            for i in 0..<5 {
                hen(Float(i) * 0.42) { [weak self] in
                    guard let s = self else { return }
                    let od = i % 2 == 1
                    s.hinh(hx, hy, i, [Float(od ? (t.hl > 0 ? t.hl : 30) : 30), Hh * 1.15, 1.9, Float(od ? 1 : t.sm), 0, 0, 1, od && t.hl > 0 && t.hl != 30 ? 0.34 : 0.5])
                }
            }
            for i in 0..<46 {
                let u = R(-0.2, W + 0.2), v = R(-0.3, Hh)
                hen(0.15 + hypot(u - hx, v - hy) * 0.12 + R(0, 0.12) + Float(i % 2) * 0.8) { [weak self] in
                    guard let s = self else { return }
                    s.phun(u, v, s.ri6(), s.ph(a[i % a.count], 5, "len", 2, 1.1, 1.3, i % 3 != 0 ? 0 : 4))
                    if i % 3 == 0 { s.hinh(u, v, i % 6, [30, 0.9, 0.6]) }
                }
            }
        case "xu":
            // MAN41_50 (anh Thực 19/12, bản Android): Tiệc kẹo nhẹ hơn ở Màn 41–50
            let x = hx, y = hy + 0.4, k5 = keo41
            if !k5 {
                for i in 0..<18 {
                    hen(Float(i) * 0.13) { [weak self] in
                        guard let s = self else { return }
                        s.phun(x, y, 3, s.ph(a[0], 9, "phun", 4.9, 1.25, 1.5, t.mx ?? 6))
                        if i % 3 == 0 { s.phun(x, y, 3, s.ph(a[i % a.count], 9, "phun", 4.6, 1.1, 1.4, 5)) }
                    }
                }
                hinh(x, y, 3, [35, Hh * 0.75, 3.4, t.mx != nil ? 1 : 6, 0, 0, 1, t.mx != nil ? 0.5 : 0.9])
            }
            if t.mx != nil {
                if !k5 { hinh(W / 2, Hh * 0.45, 3, [Float(t.hl > 0 ? t.hl : 30), W * 0.34, 2.2, 1, 0.3, 0, 1, 0.5]) }
                for i in 0..<(k5 ? 6 : 14) {
                    hen(0.2 + Float(i) * (k5 ? 0.3 : 0.16)) { [weak self] in
                        guard let s = self else { return }
                        let u: Float = i % 2 == 1 ? W * 0.12 : W * 0.88
                        s.phun(u, Hh * 0.95, 3, s.ph(a[i % 2 % a.count], k5 ? 5 : 10, "phun", 7.4, 1.35, 1.8, 5))
                    }
                }
            }
            for i in 0..<(k5 ? 5 : 14) {
                hen(0.9 + Float(i) * (k5 ? 0.3 : 0.12)) { [weak self] in
                    guard let s = self else { return }
                    s.phun(s.R(0.3, W - 0.3), s.R(0.5, Hh * 0.9), 3, s.ph(1, 4, "no", 0.8, 1.3, 1.2, 6))
                }
            }
        default:   // domsang: bụi vàng bay lên theo sóng sáng lan từ cửa
            hinh(hx, hy, 6, [35, 2.3, 0.96, 6, 0, 0, 1, 0.64])
            let n = Int(44 * soft)
            for _ in 0..<n {
                let x = R(0.12, W - 0.12), y = R(0.25, Hh - 0.12)
                hen(0.07 + hypot(x - hx, y - hy) * 0.105 + R(0, 0.24)) { [weak self] in
                    guard let s = self else { return }
                    for j in 0..<4 {
                        if let i = s.them(x + s.R(-0.21, 0.21), y, j == 0 ? 1 : 0, j == 1 ? s.TR : s.T.p1, vx: s.R(-0.28, 0.28), vy: -s.R(0.6, 1.75), s: s.R(0.48, 0.94), l: 1.6, g: -0.38, dr: 0.42, a: 0.8) {
                            s.H[i].hien = 0.19
                        }
                    }
                }
            }
        }
        if !keo41 { chop(0.16, 6) }   // MAN41_50: bỏ cú chớp màn màu hồng
    }
    private func ri6() -> Int { Int(rnd * 6) % 6 }
    private func ri(_ n: Int) -> Int { Int(rnd * Float(n)) % max(1, n) }

    /** Xoá hết hạt khi vào màn mới. */
    func xoa() {
        H.removeAll(keepingCapacity: true); V.removeAll(keepingCapacity: true); HEN.removeAll(); I.removeAll(keepingCapacity: true)
        TK.removeAll(); RB.removeAll(keepingCapacity: true); DS.removeAll()
        for i in tichRoi.indices { tichRoi[i] = 0 }
        xam = 0; fl.w = 0; nang = 0; daThangL = false
        for i in tNen.indices { tNen[i] = 0 }
        tDen.removeAll()
        daXoa = false
    }

    // ---------- dải đuôi (duoi + dai của web) ----------
    /** Gọi mỗi khung trước buoc. dan: số đàn, vị trí đầu đàn (ô), còn trên bàn không, màu, đang bay theo đường không.
        Như bản Android: dải đuôi chạy cả lúc chơi (web chỉ chạy khi thắng màn). */
    func duoi(_ dt: Float, _ dan: [(k: Int, p: CGPoint, song: Bool, q: Int, chay: Bool)]) {
        RB.removeAll(keepingCapacity: true); DS.removeAll(keepingCapacity: true)
        let v = T.v
        for d in dan {
            var t = TK[d.k] ?? ([], R(0, 9))
            if !d.song { t.p.removeAll(); TK[d.k] = t; continue }
            let x = Float(d.p.x), y = Float(d.p.y)
            let q0 = t.p.first
            let dx = q0.map { x - $0.x } ?? 0, dy = q0.map { y - $0.y } ?? 0, l = q0 == nil ? 9 : hypot(dx, dy)
            if l > 1.4 { t.p.removeAll() }
            if l > 0.045 && (d.chay || l > 0.12) { t.L += min(l, 1); t.p.insert((x, y + 0.06, time, t.L), at: 0) }
            let len = v.l * (daThangL ? 1.25 : 1)
            while let z = t.p.last, time - z.t > len { t.p.removeLast() }
            if t.p.count > 2 {
                let L0 = t.p[0].L
                dai(t.p.map { ($0.x, $0.y, (time - $0.t) / len, -$0.L, 1, max(0, min(1, (L0 - $0.L - 0.1) / 0.45))) }, w: v.w * 1.22, m: v.m, c: MAU0[max(0, min(5, d.q))], a: 1.3)
            }
            // hạt rơi dọc đường bay
            for (i, r) in v.r.enumerated() where d.chay {
                let id = d.k * 8 + i
                if id >= tichRoi.count { continue }
                tichRoi[id] += dt * r.hz * (daThangL ? 0.5 : 1) * soft
                while tichRoi[id] > 1 {
                    tichRoi[id] -= 1
                    let g = rnd < 0.5 && t.p.count > 2 ? (t.p[2].x, t.p[2].y) : (x + R(-0.22, 0.22), y + R(-0.12, 0.18))
                    them(g.0 + R(-0.14, 0.14), g.1 + R(-0.14, 0.14), r.k, mau(r.m, d.q), vx: R(-0.3, 0.3) - dx * 2, vy: R(-0.3, 0.2) - dy * 2, s: r.s, l: 0.8)
                }
            }
            TK[d.k] = t
        }
    }
    /** p: [x, y, u, quãng, hệ số rộng, độ đậm]; w nửa bề rộng; m chất liệu. Mỗi điểm thành hai đỉnh của dải tam giác. */
    private func dai(_ p: [(Float, Float, Float, Float, Float, Float)], w: Float, m: Int, c: V3, a: Float, thon: Float = 0.35) {
        let n = p.count
        if n < 3 || RB.count / 10 + n * 2 > MAXR { return }
        let st = RB.count / 10
        for i in 0..<n {
            let q = p[i], A = p[max(0, i - 1)], B = p[min(n - 1, i + 1)]
            var dx = B.0 - A.0, dy = B.1 - A.1
            let l = hypot(dx, dy); let ll = l > 0 ? l : 1; dx /= ll; dy /= ll
            let W = w * (1 - thon * q.2) * q.4, al = a * q.5
            for s: Float in [-1, 1] { RB.append(contentsOf: [q.0 - dy * s * W, q.1 + dx * s * W, q.2, s, Float(m), q.3, c.x, c.y, c.z, al]) }
        }
        DS.append((st, n * 2))
    }

    // ---------- mỗi khung ----------
    /** den: thân đèn, màu, độ sáng (glow 0..1). */
    func buoc(_ dt: Float, rong: Int, cao: Int, den: [(CGPoint, Int, CGFloat)]) {
        time += dt
        for i in stride(from: HEN.count - 1, through: 0, by: -1) where i < HEN.count {
            HEN[i].t -= dt
            if HEN[i].t <= 0 { let f = HEN[i].f; HEN.remove(at: i); f() }
        }
        I.removeAll(keepingCapacity: true)
        let W = Float(rong), Hh = Float(cao)
        // không khí: hạt nền bay lơ lửng
        for (i, e) in T.nen.enumerated() where i < 32 {
            tNen[i] += dt * e.hz * soft
            while tNen[i] > 1 {
                tNen[i] -= 1
                let x = R(-0.5, W + 0.5); var y = R(-0.5, Hh), vx: Float, vy: Float
                if e.mo == "roi" { y = R(-1.5, Hh * 0.3); vy = R(0.35, 0.8); vx = R(-0.25, 0.25) }
                else if e.mo == "bay" { y = R(Hh * 0.4, Hh + 0.6); vy = -R(0.3, 0.8); vx = R(-0.2, 0.2) }
                else { vx = R(-0.15, 0.15); vy = R(-0.12, 0.12) }
                if let j = them(x, y, e.k, mau(e.m, Int(rnd * 6) % 6), vx: vx, vy: vy, s: e.s, l: e.mo == "lo" ? 1.3 : 2.4,
                                g: e.mo == "roi" ? 0.25 : e.mo == "bay" ? -0.2 : 0, dr: 0.25, a: e.a) { H[j].hien = 0.5 }
            }
        }
        // đèn đang sáng: quầng tia và hạt bay lên
        if tDen.count != den.count { tDen = Array(repeating: 0, count: den.count) }
        for (j, d) in den.enumerated() {
            let g = Float(d.2) * (nang > 0 ? max(0, 1 - nang) : 1)
            if g < 0.08 { tDen[j] = 0; continue }
            tDen[j] += dt
            let hd: Float = T.denTat > 0 ? max(0, min(1, (T.denTat - tDen[j]) / 0.4)) : 1
            let x = Float(d.0.x), y = Float(d.0.y), c = goc(d.1)
            if let h = T.denH, hd > 0 {
                ngay(Int(h[0]), x, y + h[4], h[1] * (0.8 + 0.2 * g), h[1] * h[5] * (0.8 + 0.2 * g), h[2], c, h[3] * g * hd * DI.den * soft, 0, 0, Float(j))
            }
            if let p = T.denP {
                let id = 40 + j
                if id < tNen.count {
                    tNen[id] += dt * p.n0 * g * soft
                    while tNen[id] > 1 { tNen[id] -= 1; phun(x, y, d.1, PhunE(k: p.k, n0: 1, mo: p.mo, v: 1, s: p.s, l: 1, m: 4)) }
                }
            }
        }
        // vầng sáng trên trời của bộ (troi); anh Khải 19/12 (bản Android): Màn 21–29 và 90–99 bỏ vì đang vẽ lỗi, Màn 30 và 100 giữ
        if !(20...28).contains(li) && !(89...98).contains(li) {
            for (i, e) in T.troi.enumerated() {
                let m = Int(e[6])
                ngay(Int(e[0]), W * e[1], Hh * e[2], W * e[3], Hh * e[4], e[7], m == 1 ? T.p1 : m == 2 ? T.p2 : MAU0[i % 6], e[5], 0, 0, Float(i) * 3.1)
            }
        }
        chayHat(dt)
    }

    private func ngay(_ k: Int, _ x: Float, _ y: Float, _ w: Float, _ h: Float, _ t: Float, _ c: V3, _ a: Float, _ r: Float, _ f: Float, _ s: Float) {
        I.append(SIMD4(x, y, w, h)); I.append(SIMD4(r, Float(k), 0, 0)); I.append(SIMD4(c.x, c.y, c.z, a)); I.append(SIMD4(t, 0, s, f))
    }

    private func chayHat(_ dt: Float) {
        var i = H.count - 1
        while i >= 0 {
            H[i].l -= dt
            if H[i].l <= 0 { H.swapAt(i, H.count - 1); H.removeLast(); i -= 1; continue }
            var p = H[i]
            if !p.hx.isNaN {
                let u = 1 - p.l / p.m, q = 7 + 30 * u * u
                p.vx += ((p.hx - p.x) * q - p.vx * 3.4) * dt; p.vy += ((p.hy - p.y) * q - p.vy * 3.4) * dt
            } else {
                let d = exp(-p.dr * dt)
                p.vx *= d; p.vy = p.vy * d + p.g * dt
                if p.tu != 0 { p.vx += sin(time * 2.3 + p.sd * 40) * p.tu * dt * 1.5; p.vy += cos(time * 1.9 + p.sd * 61) * p.tu * dt * 0.7 }
            }
            p.x += p.vx * dt; p.y += p.vy * dt; p.r += p.vr * dt; p.f += p.vf * dt
            H[i] = p
            i -= 1
        }
        var j = V.count - 1
        while j >= 0 { V[j].t += dt; if V[j].t >= V[j].d { V.remove(at: j) }; j -= 1 }
        fl.w *= exp(-dt * 7)
        if xam > 0 { xam = min(1, xam + dt * 0.9) }
    }

    /** Ghi các hình ra bộ đệm cho GPU (ghiHat của web): hình lớn, ảnh vẽ ngay, rồi hạt. */
    private func ghiHat(_ b: UnsafeMutablePointer<SIMD4<Float>>, _ maxN: Int) -> Int {
        var n = 0
        func w(_ a: SIMD4<Float>, _ bb: SIMD4<Float>, _ c: SIMD4<Float>, _ d: SIMD4<Float>) {
            if n >= maxN { return }
            b[n * 4] = a; b[n * 4 + 1] = bb; b[n * 4 + 2] = c; b[n * 4 + 3] = d; n += 1
        }
        for v in V where v.t >= 0 && v.k >= 30 {
            w(SIMD4(v.x, v.y, v.w, v.h), SIMD4(0, Float(v.k), 0, 0), SIMD4(v.c.x, v.c.y, v.c.z, v.a), SIMD4(max(0, v.t / v.d), 0, v.s, 0))
        }
        var q = 0
        while q + 3 < I.count { w(I[q], I[q + 1], I[q + 2], I[q + 3]); q += 4 }
        for p in H {
            let u = 1 - p.l / p.m, hi = p.hien > 0 ? p.hien : 0.06
            let a = min(1, u * p.m / hi) * (u > 0.6 ? (1 - u) / 0.4 : 1) * p.a
            let s = p.s * (1 + p.no * u) * (u < 0.12 && p.hien == 0 ? 0.45 + 4.6 * u : 1)
            var r = p.r, sx = s
            let sy = s * p.h
            if p.hg == 1 { r = atan2(p.vy, p.vx); sx = s * (0.7 + min(1.6, hypot(p.vx, p.vy) * 0.28)) }
            else if p.hg == 2 { r = atan2(p.vy, p.vx) - 1.5708 }
            else if p.lac > 0 { r = p.r * 0.4 + sin(time * 2 + p.sd * 30) * 0.28 * p.lac + max(-0.6, min(0.6, p.vx * 0.15)) }
            if p.k == 18 {
                w(SIMD4((p.x * 14).rounded() / 14, (p.y * 14).rounded() / 14, s, s), SIMD4(0, 18, 0, 0), SIMD4(p.c.x, p.c.y, p.c.z, a > 0.4 ? 1 : a * 2), SIMD4(u, 0, p.sd, 0))
                continue
            }
            w(SIMD4(p.x, p.y, sx, sy), SIMD4(r, Float(p.k), 0, 0), SIMD4(p.c.x, p.c.y, p.c.z, a), SIMD4(u, 0, p.sd, p.f))
        }
        return n
    }

    // ---------- vẽ bằng Metal ----------
    let view: LopView
    private let dev: MTLDevice
    private let q: MTLCommandQueue
    private var psDai: MTLRenderPipelineState?
    private var rbufs: [MTLBuffer] = []
    private var psHat: MTLRenderPipelineState?, psXuong: MTLRenderPipelineState?, psLen: MTLRenderPipelineState?, psGhep: MTLRenderPipelineState?
    private(set) var ok = false
    private let MAXH = 3600
    private var bufs: [MTLBuffer] = []
    private var bi = 0
    private let cho = DispatchSemaphore(value: 3)
    private var E: MTLTexture?
    private var M: [MTLTexture] = []
    private var co = CGSize.zero
    private var daXoa = true

    private func dung() {
        for _ in 0..<3 { if let b = dev.makeBuffer(length: MAXH * 64, options: .storageModeShared) { bufs.append(b) } }
        for _ in 0..<3 { if let b = dev.makeBuffer(length: MAXR * 40, options: .storageModeShared) { rbufs.append(b) } }
        let opt = MTLCompileOptions()
        dev.makeLibrary(source: LOP_MSL, options: opt) { [weak self] lib, err in
            guard let self = self else { return }
            guard let lib = lib else { print("LOP shader lỗi:", err ?? "?"); return }
            // Dựng đường vẽ ở luồng khác (xem AnhSang): trong hàm báo xong của trình dịch, lần đầu cài sẽ văng app.
            DispatchQueue.global(qos: .userInitiated).async {
            func ps(_ v: String, _ f: String, _ fmt: MTLPixelFormat, _ blend: Int) -> MTLRenderPipelineState? {
                let d = MTLRenderPipelineDescriptor()
                d.vertexFunction = lib.makeFunction(name: v); d.fragmentFunction = lib.makeFunction(name: f)
                let c = d.colorAttachments[0]!
                c.pixelFormat = fmt
                if blend > 0 {
                    c.isBlendingEnabled = true
                    c.rgbBlendOperation = .add; c.alphaBlendOperation = .add
                    c.sourceRGBBlendFactor = .one; c.sourceAlphaBlendFactor = .one
                    c.destinationRGBBlendFactor = blend == 1 ? .oneMinusSourceAlpha : .one
                    c.destinationAlphaBlendFactor = blend == 1 ? .oneMinusSourceAlpha : .one
                }
                do { return try self.dev.makeRenderPipelineState(descriptor: d) } catch { print("LOP pipeline lỗi:", v, f, error); return nil }
            }
            let a = ps("hatV", "hatF", .rgba16Float, 1), b = ps("toanV", "xuongF", .rgba16Float, 0)
            let c = ps("toanV", "lenF", .rgba16Float, 2), d = ps("toanV", "ghepF", .bgra8Unorm, 0)
            let e = ps("daiV", "daiF", .rgba16Float, 1)
            DispatchQueue.main.async {
                self.psHat = a; self.psXuong = b; self.psLen = c; self.psGhep = d; self.psDai = e
                self.ok = a != nil && b != nil && c != nil && d != nil
                print("LOP shader xong, ok =", self.ok)
            }
            }
        }
    }

    private func tex(_ w: Int, _ h: Int) -> MTLTexture? {
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba16Float, width: max(2, w), height: max(2, h), mipmapped: false)
        d.usage = [.renderTarget, .shaderRead]; d.storageMode = .private
        return dev.makeTexture(descriptor: d)
    }

    /** Còn gì để vẽ không (không thì khỏi chạy GPU). */
    var conHat: Bool { !H.isEmpty || !V.isEmpty || !I.isEmpty || !DS.isEmpty || fl.w > 0.003 }

    /** Vẽ khung: cs điểm một ô, (ox, oy) góc mê cung trong view. */
    func ve(cs: CGFloat, ox: CGFloat, oy: CGFloat) {
        guard ok, let psHat = psHat, let psXuong = psXuong, let psLen = psLen, let psGhep = psGhep else { return }
        let ml = view.metal
        let sc = view.contentScaleFactor
        let size = CGSize(width: (view.bounds.width * sc).rounded(), height: (view.bounds.height * sc).rounded())
        guard size.width >= 8, size.height >= 8 else { return }
        if !conHat {
            if daXoa { return }
            daXoa = true
        } else { daXoa = false }
        if size != co || E == nil {
            co = size; ml.drawableSize = size
            let w = Int(size.width), h = Int(size.height)
            E = tex(w, h)
            M = (1...6).compactMap { tex(w >> $0, h >> $0) }
        }
        guard let E = E, M.count == 6 else { return }
        if cho.wait(timeout: .now()) == .timedOut { boQua += 1; return }
        guard let drw = ml.nextDrawable(), let cb = q.makeCommandBuffer() else { cho.signal(); boQua += 1; return }
        daVe += 1
        let buf = bufs[bi], rbuf = rbufs.count == bufs.count ? rbufs[bi] : nil; bi = (bi + 1) % bufs.count
        let nr = rbuf == nil ? 0 : min(RB.count, MAXR * 10)
        if let rb = rbuf, nr > 0 { RB.withUnsafeBytes { rb.contents().copyMemory(from: $0.baseAddress!, byteCount: nr * 4) } }
        let n = ghiHat(buf.contents().bindMemory(to: SIMD4<Float>.self, capacity: MAXH * 4), MAXH)
        nhieuNhat = max(nhieuNhat, n)
        struct Chung { var U: SIMD4<Float>; var R: SIMD2<Float>; var T: Float; var pad: Float }
        var u = Chung(U: SIMD4(Float(cs * sc), Float(ox * sc), Float(oy * sc), 0), R: SIMD2(Float(size.width), Float(size.height)), T: time.truncatingRemainder(dividingBy: 600), pad: 0)
        // 1. hạt và hình lớn
        let p1 = MTLRenderPassDescriptor()
        p1.colorAttachments[0].texture = E; p1.colorAttachments[0].loadAction = .clear; p1.colorAttachments[0].storeAction = .store
        p1.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        if let en = cb.makeRenderCommandEncoder(descriptor: p1) {
            if nr > 0, let psDai = psDai, let rb = rbuf {
                var du = [SIMD4<Float>(T.p1.x, T.p1.y, T.p1.z, u.T), SIMD4<Float>(T.p2.x, T.p2.y, T.p2.z, 0)]
                en.setRenderPipelineState(psDai)
                en.setVertexBuffer(rb, offset: 0, index: 0)
                en.setVertexBytes(&u, length: MemoryLayout<Chung>.stride, index: 1)
                en.setFragmentBytes(&du, length: 32, index: 0)
                for (a, b) in DS where (a + b) * 10 <= nr { en.drawPrimitives(type: .triangleStrip, vertexStart: a, vertexCount: b) }
            }
            if n > 0 {
                en.setRenderPipelineState(psHat)
                en.setVertexBuffer(buf, offset: 0, index: 0)
                en.setVertexBytes(&u, length: MemoryLayout<Chung>.stride, index: 1)
                en.setFragmentBytes(&u, length: MemoryLayout<Chung>.stride, index: 1)
                en.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4, instanceCount: n)
            }
            en.endEncoding()
        }
        // 2. quầng nhiều tầng: thu nhỏ dần rồi cộng ngược lên
        struct Buoc { var h: SIMD2<Float>; var g: Float; var pad: Float }
        var src: MTLTexture = E
        for m in M {
            let pd = MTLRenderPassDescriptor()
            pd.colorAttachments[0].texture = m; pd.colorAttachments[0].loadAction = .dontCare; pd.colorAttachments[0].storeAction = .store
            if let en = cb.makeRenderCommandEncoder(descriptor: pd) {
                var b = Buoc(h: SIMD2(0.5 / Float(m.width), 0.5 / Float(m.height)), g: 1, pad: 0)
                en.setRenderPipelineState(psXuong); en.setFragmentTexture(src, index: 0)
                en.setFragmentBytes(&b, length: MemoryLayout<Buoc>.stride, index: 0)
                en.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
                en.endEncoding()
            }
            src = m
        }
        var lo = M[5]
        for i in stride(from: 4, through: 0, by: -1) {
            let m = M[i]
            let pd = MTLRenderPassDescriptor()
            pd.colorAttachments[0].texture = m; pd.colorAttachments[0].loadAction = .load; pd.colorAttachments[0].storeAction = .store
            if let en = cb.makeRenderCommandEncoder(descriptor: pd) {
                var b = Buoc(h: SIMD2(0.5 / Float(lo.width), 0.5 / Float(lo.height)), g: 0.62, pad: 0)
                en.setRenderPipelineState(psLen); en.setFragmentTexture(lo, index: 0)
                en.setFragmentBytes(&b, length: MemoryLayout<Buoc>.stride, index: 0)
                en.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
                en.endEncoding()
            }
            lo = m
        }
        // 3. ghép lên màn hình (trong suốt, nhân sẵn alpha)
        struct Ghep { var fl: SIMD4<Float>; var bl: Float; var ep: Float; var T: Float; var pad: Float; var R: SIMD2<Float>; var pad2: SIMD2<Float> }
        let nangK = min(1, max(0, nang))
        var g = Ghep(fl: fl, bl: DI.quang * soft * T.bl * 0.55 * (1 - 0.45 * nangK), ep: 1 - 0.28 * nangK, T: time.truncatingRemainder(dividingBy: 97), pad: 0, R: SIMD2(Float(size.width), Float(size.height)), pad2: .zero)
        let pg = MTLRenderPassDescriptor()
        pg.colorAttachments[0].texture = drw.texture; pg.colorAttachments[0].loadAction = .clear; pg.colorAttachments[0].storeAction = .store
        pg.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        if let en = cb.makeRenderCommandEncoder(descriptor: pg) {
            if !daXoa || conHat {
                en.setRenderPipelineState(psGhep)
                en.setFragmentTexture(E, index: 0); en.setFragmentTexture(M[0], index: 1); en.setFragmentTexture(M[3], index: 2)
                en.setFragmentBytes(&g, length: MemoryLayout<Ghep>.stride, index: 0)
                en.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
            }
            en.endEncoding()
        }
        cb.addCompletedHandler { [cho] _ in cho.signal() }
        cb.present(drw)
        cb.commit()
    }

    /** Số hạt đang bay, số khung đã vẽ và số khung GPU chưa xong phải bỏ (để đo). */
    var soHat: Int { H.count }
    private(set) var daVe = 0, boQua = 0, nhieuNhat = 0
}

/** View chứa lớp Metal, trong suốt, không nhận chạm. */
final class LopView: UIView {
    override class var layerClass: AnyClass { CAMetalLayer.self }
    var metal: CAMetalLayer { layer as! CAMetalLayer }
    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false; backgroundColor = .clear; isUserInteractionEnabled = false
        metal.pixelFormat = .bgra8Unorm
        metal.isOpaque = false
        metal.framebufferOnly = true
        metal.maximumDrawableCount = 3
        contentScaleFactor = min(UIScreen.main.scale, 2)
    }
    required init?(coder: NSCoder) { fatalError() }
    override func didMoveToWindow() {
        super.didMoveToWindow()
        let s = min(UIScreen.main.scale, 2)
        if contentScaleFactor != s { contentScaleFactor = s }
    }
}

// ---------- lớp hiệu ứng của khu vườn (ui/LopVuon.kt của bản Android, phần "gv" của LOP ở bản web) ----------
// Dùng chung bộ máy hạt và phần vẽ Metal của bàn chơi; toạ độ là ô vườn (rộng 10), đồng hồ riêng. Máy bật Giảm chuyển động
// thì bỏ các đợt bung và hạt bay nền như bản web. Màn đã thắng có quầng (den.h) và hạt (den.p) của bộ; nhà có hạt bay lên.
extension Lop {
    /** Mở vườn hoặc đổi khu p: xoá hạt, đổi sang bộ của khu (BOMAN(p·20)), độ dịu 1 như web ở vườn. */
    func datKhuVuon(_ p: Int, vm: Int) {
        xoa()
        doiBo(p * vm)
        soft = 1
    }
    private func thangA() -> [Int] {
        let a = T.thang.dropFirst().map { ($0 as? NSNumber)?.intValue ?? 0 }
        return a.isEmpty ? [0] : a
    }
    /** chaoKhu: 30 chùm hạt bay lên khắp phần vườn đang nhìn, lan dần ra từ giữa (6.1.3 bỏ vòng sáng lớn). */
    func chaoKhu(y0: CGFloat, y1: CGFloat, calm: Bool) {
        if calm { return }
        let v0 = Float(y0), v1 = Float(y1), y = (v0 + v1) / 2, a = thangA()
        for i in 0..<30 {
            let x = R(0.3, 9.7), v = R(v0 + 0.4, max(v0 + 0.5, v1 - 0.4))
            hen(0.1 + hypot(x - 5, v - y) * 0.09) { [weak self] in
                guard let s = self else { return }
                s.phun(x, v, Int(s.rnd * 6) % 6, PhunE(k: a[i % a.count], n0: 4, mo: "len", v: 2, s: 1.25, l: 1.3, m: i % 3 != 0 ? 1 : 4))
            }
        }
    }
    /** trongGocVe: góc vườn vừa sáng trọn. y: tung độ góc (ô); den: năm đèn của góc (thân đèn, màu). */
    func trongGocVe(y: CGFloat, den: [(CGPoint, Int)], calm: Bool) {
        let yy = Float(y)
        hinh(5, yy, 6, [Float(T.hl == 34 || T.hl == 55 ? 30 : T.hl > 0 ? T.hl : 30), 4.2, 2, 1, 0, 0, 0.8, 0.5])
        for e in T.pha.p { for x: Float in [2, 5, 8] { phun(x, yy, 6, PhunE(k: e.k, n0: e.n0 * 0.4, mo: e.mo, v: e.v, s: e.s, l: e.l, m: 4)) } }
        var nho = NoE(); nho.h = Array(T.cham.h.prefix(1)); nho.p = Array(T.cham.p.prefix(1))
        for (i, d) in den.enumerated() {
            let x = Float(d.0.x), v = Float(d.0.y)
            hen(Float(i) * 0.12) { [weak self] in self?.no(x, v, d.1, nho, ph: 0.66, he: 0.7) }
        }
        chop(calm ? 0.03 : 0.10, 6)
    }
    /** caVuonVe: cả khu vườn sáng trọn — mưa hạt của bộ thắng từ mép trên (hoặc bay lên từ mép dưới). */
    func caVuonVe(y0: CGFloat, y1: CGFloat) {
        let a = thangA(), v0 = Float(y0), v1 = Float(y1)
        for i in 0..<34 {
            hen(Float(i) * 0.11) { [weak self] in
                guard let s = self else { return }
                for _ in 0..<5 {
                    let k = a[Int(s.rnd * Float(a.count)) % a.count], len = Lop.Z[k].g < 0
                    s.them(s.R(0, 10), len ? v1 + s.R(0, 0.6) : v0 - s.R(0, 0.6), k, s.mau(s.T.mm, 0),
                           vx: s.R(-0.6, 0.6), vy: len ? -s.R(1.6, 3) : s.R(1.4, 2.8), s: 1.35, l: 2, g: 0.6, dr: 0.5)
                }
            }
        }
    }
    /** tia của vườn khi lớp bật: đèn bật (n ≥ 30) bung như đèn trên bàn chơi; 12 tia ở góc vừa sáng; còn lại một chùm hạt đường bay. */
    func tiaVuon(_ x: CGFloat, _ y: CGFloat, _ n: Int, _ c: Int) {
        let xx = Float(x), yy = Float(y)
        if n >= 30 {
            let q = H.count, v = V.count, k = T.diu
            no(xx, yy, c, T.cham, ph: DI.co)
            for i in v..<V.count { V[i].a *= DI.hinh * k }
            for i in q..<H.count { H[i].a *= DI.hat * (k < 1 ? 0.85 : 1) }
        } else if n == 12 {
            var o = NoE(); o.h = Array(T.cham.h.prefix(1)); o.p = Array(T.cham.p.prefix(2))
            no(xx, yy, c, o, ph: 0.85, he: 0.5)
        } else {
            phun(xx, yy, c, PhunE(k: T.duong, n0: n >= 18 ? 14 : 4, mo: "no", v: 2.2, s: 1, l: 1, m: 4))
        }
    }
    /** frameV: hạt bay nền, hạt bay lên từ nhà, vầng sáng trên trời, quầng và hạt ở đèn đã sáng; rồi chạy hẹn giờ và hạt.
        y0, y1: phần khu đang nhìn (ô); nha: cửa nhà (ô); den: đèn đã thắng đang nhìn thấy (thân đèn, màu, số màn). */
    func buocVuon(_ dt: Float, y0: CGFloat, y1: CGFloat, nha: CGPoint, den: [(CGPoint, Int, Int)], calm: Bool) {
        time += dt
        for i in stride(from: HEN.count - 1, through: 0, by: -1) where i < HEN.count {
            HEN[i].t -= dt
            if HEN[i].t <= 0 { let f = HEN[i].f; HEN.remove(at: i); f() }
        }
        I.removeAll(keepingCapacity: true); RB.removeAll(keepingCapacity: true); DS.removeAll(keepingCapacity: true)
        let v0 = Float(y0), v1 = Float(y1), h = v1 - v0
        if !calm {
            for (i, e) in T.nen.enumerated() where i < 20 {
                tNen[i] += dt * e.hz * 1.5
                while tNen[i] > 1 {
                    tNen[i] -= 1
                    let x = R(0, 10); var y = R(v0, v1), vx: Float, vy: Float
                    if e.mo == "roi" { y = R(v0 - 0.8, v0 + h * 0.5); vy = R(0.35, 0.8); vx = R(-0.25, 0.25) }
                    else if e.mo == "bay" { y = R(v0 + h * 0.4, v1 + 0.6); vy = -R(0.3, 0.8); vx = R(-0.2, 0.2) }
                    else { vx = R(-0.15, 0.15); vy = R(-0.12, 0.12) }
                    if let j = them(x, y, e.k, mau(e.m, Int(rnd * 6) % 6), vx: vx, vy: vy, s: e.s * 1.15, l: e.mo == "lo" ? 1.3 : 2.4,
                                    g: e.mo == "roi" ? 0.25 : e.mo == "bay" ? -0.2 : 0, dr: 0.25, a: min(1, e.a * 1.15)) { H[j].hien = 0.5 }
                }
            }
            let nx = Float(nha.x), ny = Float(nha.y) + 0.30
            if ny > v0 - 1 && ny < v1 + 1 {
                tNen[20] += dt * 1.6
                while tNen[20] > 1 { tNen[20] -= 1; phun(nx, ny - 1.1, 6, PhunE(k: T.nha.p.first?.k ?? 0, n0: 1, mo: "len", v: 1.5, s: 0.85, l: 1.1, m: 1)) }
            }
        }
        for (i, e) in T.troi.enumerated() {
            let m = Int(e[6])
            ngay(Int(e[0]), 10 * e[1], v0 + h * e[2], 10 * e[3], h * e[4], e[7], m == 1 ? T.p1 : m == 2 ? T.p2 : MAU0[i % 6], e[5], 0, 0, Float(i) * 3.1)
        }
        for d in den {
            let x = Float(d.0.x), y = Float(d.0.y), c = goc(d.1)
            if let dh = T.denH, T.denTat <= 0 { ngay(Int(dh[0]), x, y, dh[1] * 0.62, dh[1] * 0.62, dh[2], c, dh[3] * 0.55, 0, 0, Float(d.2)) }
            if let dp = T.denP, !calm {
                let id = 30 + d.2 % 20
                if id < tNen.count {
                    tNen[id] += dt * min(0.5, dp.n0 * 0.12)
                    while tNen[id] > 1 { tNen[id] -= 1; phun(x, y, d.1, PhunE(k: dp.k, n0: 1, mo: dp.mo, v: 1, s: dp.s * 0.9, l: 1, m: 4)) }
                }
            }
        }
        chayHat(dt)
    }
}

// Ảnh và số liệu của khu vườn lớn (chuyển từ ui/GardenArt.kt của bản Android).
// Bản 22/12: nền mỗi khu ghép từ tranh đêm của trong màn chơi (nen/nen{0,2,4,6,8}.webp) và lớp đường, ô đất, cây (vuon/duong{p}.webp);
// lớp ánh đèn (lộ ra quanh đèn đã thắp) dựng từ chính lớp đường, sáng lên. Ảnh giữ lại giữa các lần mở vườn.
import UIKit
import CoreImage

/** Bố cục khu vườn (vuon/vuon.json): rộng w, cao h (ô), nhà, chỗ đèn của 20 màn, 12 ô đất, điểm hoạt hình của từng món. */
struct GardenData {
    let w: CGFloat
    let h: CGFloat
    let nha: CGPoint
    let cho: [CGPoint]
    /** Tâm 12 ô đất. */
    let oDat: [CGPoint]
    let doo: [String: Any]

    init() {
        let o = Res.json("vuon/vuon.json") as? [String: Any] ?? [:]
        w = GardenData.so(o["w"], 10)
        h = GardenData.so(o["h"], 23.8)
        nha = GardenData.pt(o["nha"])
        var c = (o["cho"] as? [Any] ?? []).map { GardenData.pt($0) }
        if c.isEmpty { c = [CGPoint(x: 5, y: 20)] }
        cho = c
        var d = (o["o"] as? [Any] ?? []).map { GardenData.pt($0) }
        while d.count < 12 { d.append(CGPoint(x: 5, y: 12)) }
        oDat = d
        doo = o["do"] as? [String: Any] ?? [:]
    }
    static func so(_ v: Any?, _ d: CGFloat = 0) -> CGFloat { (v as? NSNumber).map { CGFloat($0.doubleValue) } ?? d }
    static func pt(_ v: Any?) -> CGPoint { let a = v as? [Any] ?? []; return CGPoint(x: so(a[safe: 0]), y: so(a[safe: 1])) }
    /** Chỗ đèn thứ j (0..19) của một khu. */
    func choJ(_ j: Int) -> CGPoint { cho[j % cho.count] }
    /** Số liệu hoạt hình của món k (chỉ các món khu 1 có). */
    func mon(_ k: String) -> [String: Any]? { doo[k] as? [String: Any] }
}

final class GardenArt {
    static let GOLD = 6
    static let WHITE = 7
    /** Màu ánh sáng 6 màu (LIT), thêm vàng ấm (GOLD) và trắng (WHITE) như PC của bản web. */
    static let GLIT: [UIColor] = [UIColor(255, 58, 44), UIColor(70, 226, 110), UIColor(60, 140, 255), UIColor(255, 204, 56),
                                  UIColor(255, 132, 20), UIColor(176, 84, 255), UIColor(255, 206, 120), UIColor(222, 233, 255)]

    private static var cache: GardenArt?
    /** Bộ ảnh vườn dùng chung (giữ qua các lần mở vườn). */
    static func lay(_ kit: Kit, _ levels: [LevelData]) -> GardenArt {
        if let c = cache, c.kit === kit, c.levels.count == levels.count { return c }
        let a = GardenArt(kit, levels); cache = a; return a
    }

    let V = GardenData()
    let kit: Kit
    let levels: [LevelData]
    /** Chấm sáng tròn theo từng màu (cộng sáng). */
    let dot: [CGImage]
    /** Quầng lớn quanh đèn theo màu. */
    let halo: [CGImage]
    /** Lõi sáng trắng ấm của đèn. */
    let loi: CGImage
    /** Quầng vàng ấm. */
    let warm: CGImage
    /** Bóng tối dưới chân món đồ. */
    let bong: CGImage
    /** Mặt nạ tròn mờ (trắng) cho các chỗ sáng: vườn ban ngày lộ qua đây. */
    let matNa: CGImage
    /** Quầng xanh quanh giọt sương bay. */
    let quangGiot: CGImage
    let giot: UIImage?

    private init(_ kit: Kit, _ levels: [LevelData]) {
        self.kit = kit; self.levels = levels
        dot = GardenArt.GLIT.map { GardenArt.radial($0, 64, [(0, 1), (0.14, 0.8), (0.36, 0.24), (0.65, 0.06), (1, 0)]) }
        halo = GardenArt.GLIT.map { GardenArt.radial($0, 160, [(0, 0.40), (0.3, 0.16), (0.65, 0.045), (1, 0)]) }
        loi = GardenArt.radial(UIColor(255, 250, 228), 96, [(0, 1), (0.22, 0.78), (0.5, 0.26), (1, 0)])
        warm = GardenArt.radial(UIColor(255, 196, 110), 160, [(0, 0.7), (0.35, 0.28), (0.7, 0.07), (1, 0)])
        bong = GardenArt.radial(UIColor(4, 9, 20), 96, [(0, 0.75), (0.55, 0.5), (1, 0)])
        matNa = GardenArt.radial(.white, 128, [(0, 1), (0.35, 0.72), (0.65, 0.28), (1, 0)])
        quangGiot = GardenArt.radial(UIColor(127, 208, 255), 64, [(0, 0.9), (0.4, 0.35), (1, 0)])
        giot = Res.image("vuon/giot.webp")?.decoded() ?? kit.img("giot")
    }

    // ---------- tiện ích màu, ảnh tròn mờ ----------
    static func rgb(_ c: UIColor) -> (CGFloat, CGFloat, CGFloat) {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        c.getRed(&r, green: &g, blue: &b, alpha: &a)
        return (r, g, b)
    }
    static func mix(_ a: UIColor, _ b: UIColor, _ t: CGFloat) -> UIColor {
        let x = rgb(a), y = rgb(b)
        return UIColor(red: x.0 + (y.0 - x.0) * t, green: x.1 + (y.1 - x.1) * t, blue: x.2 + (y.2 - x.2) * t, alpha: 1)
    }
    static func ease(_ x: CGFloat) -> CGFloat { let q = 1 - x.clamped(0, 1); return 1 - q * q * q }

    /** Ảnh tròn mờ (hàm radial của bản web): stops là [vị trí, độ đục]. */
    static func radial(_ c: UIColor, _ size: Int, _ stops: [(CGFloat, CGFloat)]) -> CGImage {
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = false; f.preferredRange = .standard
        let s = CGFloat(size)
        let (r, g, b) = rgb(c)
        let img = UIGraphicsImageRenderer(size: CGSize(width: s, height: s), format: f).image { ctx in
            let cols = stops.map { UIColor(red: r, green: g, blue: b, alpha: $0.1).cgColor }
            guard let gr = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: cols as CFArray, locations: stops.map { $0.0 }) else { return }
            let h = s / 2
            ctx.cgContext.drawRadialGradient(gr, startCenter: CGPoint(x: h, y: h), startRadius: 0, endCenter: CGPoint(x: h, y: h), endRadius: h, options: [])
        }
        return img.cgImage!
    }

    // ---------- nền vườn (nenVuon của web 22/12) ----------
    /** Số đo trang vườn: bề ngang W, điểm một ô vu, mép trái và mép trên bản đồ, chiều cao trang, phần nút che ở đáy, tỉ lệ điểm ảnh. */
    struct Khung: Equatable { var W: CGFloat = 0, vu: CGFloat = 0, vox: CGFloat = 0, voy: CGFloat = 0, vH: CGFloat = 0, foot: CGFloat = 0, sc: CGFloat = 1 }
    private var nenC = [Int: (k: Khung, dem: CGImage, ngay: CGImage)]()
    private var dangNap = [Int: Khung]()
    private var choNap = [Int: [(CGImage, CGImage) -> Void]]()
    private static let hang = DispatchQueue(label: "glowparade.vuon.nen", qos: .userInitiated)
    private static let ci = CIContext(options: [.workingColorSpace: NSNull(), .outputColorSpace: NSNull()])
    /** Màu trời, màu đất dưới ánh đèn, độ sáng thêm của tranh, độ tối của lớp đường (chia lại để ra bản sáng) của năm khu. */
    static let TROI = ["#061336", "#061139", "#200a30", "#031331", "#20112a"]
    private static let DAT = ["#8edd93", "#e5bb84", "#f4a3c5", "#6fd5c5", "#f2b16b"]
    private static let THEM: [CGFloat] = [0.54, 0.58, 0.47, 0.54, 0.43]
    private static let TOI: [(CGFloat, CGFloat, CGFloat)] = [(0.90, 0.875, 0.92), (0.84, 0.78, 0.84), (0.83, 0.73, 0.86), (0.88, 0.88, 0.98), (0.85, 0.77, 0.82)]

    /** Nền đêm và lớp ánh đèn của khu p nếu đã dựng đúng cỡ k. */
    func nen(_ p: Int, _ k: Khung) -> (dem: CGImage, ngay: CGImage)? { nenC[p].flatMap { $0.k == k ? ($0.dem, $0.ngay) : nil } }

    /** Dựng nền khu p. ngay: dựng luôn trên luồng chính (khu đang mở, khung đầu tiên đã có vườn); không thì ở luồng phụ. */
    func nap(_ p: Int, _ k: Khung, luon: Bool = false, _ f: @escaping (CGImage, CGImage) -> Void) {
        if let n = nen(p, k) { f(n.dem, n.ngay); return }
        if luon, let n = GardenArt.dung(p, k) { nenC[p] = (k, n.0, n.1); f(n.0, n.1); return }
        if dangNap[p] == k { choNap[p, default: []].append(f); return }
        dangNap[p] = k; choNap[p] = [f]
        GardenArt.hang.async {
            let n = GardenArt.dung(p, k)
            DispatchQueue.main.async {
                guard self.dangNap[p] == k else { return }
                self.dangNap[p] = nil
                let fs = self.choNap[p] ?? []; self.choNap[p] = nil
                guard let n = n else { return }
                self.nenC[p] = (k, n.0, n.1)
                for g in fs { g(n.0, n.1) }
            }
        }
    }
    /** Chỉ giữ nền của các khu trong ds (mỗi khu chừng 20–40 MB). */
    func giuNen(_ ds: Set<Int>) { for p in nenC.keys where !ds.contains(p) { nenC[p] = nil } }

    private static func dung(_ p: Int, _ k: Khung) -> (CGImage, CGImage)? {
        guard k.W > 1, k.vH > 1, let duong = Res.image("vuon/duong\(p).webp")?.cgImage else { return nil }
        let tranh = Res.image("nen/nen\(p * 2 % 10).webp")
        let W = k.W, vu = k.vu, co = CGSize(width: W, height: k.vH)
        let f = UIGraphicsImageRendererFormat(); f.scale = k.sc; f.opaque = true; f.preferredRange = .standard
        let troi = UIColor(hex: TROI[p % 5]), dat = k.voy + 2.95 * vu
        let khungD = CGRect(x: k.vox - vu, y: k.voy + 2 * vu, width: 12 * vu, height: 24 * vu)
        let cs = CGColorSpaceCreateDeviceRGB()
        func doc(_ g: CGContext, _ a: UIColor, _ b: UIColor, _ y0: CGFloat, _ y1: CGFloat, tran: Bool = false) {
            guard let gr = CGGradient(colorsSpace: cs, colors: [a.cgColor, b.cgColor] as CFArray, locations: [0, 1]) else { return }
            g.drawLinearGradient(gr, start: CGPoint(x: 0, y: y0), end: CGPoint(x: 0, y: y1), options: tran ? [.drawsBeforeStartLocation, .drawsAfterEndLocation] : [])
        }
        let nen = UIGraphicsImageRenderer(size: co, format: f).image { c in
            let g = c.cgContext
            g.interpolationQuality = .high
            troi.setFill(); g.fill(CGRect(origin: .zero, size: co))
            guard let t = tranh else { return }
            let bien = p == 1, cat: CGFloat = bien ? 274 : 202
            let top = k.voy + 0.52 * vu - 0.15 * W, cao = W * cat / 1024, day = bien ? k.vH - (k.foot - 25) : k.vH, d4 = 4 * vu
            // bốn dải của tranh 1024 × 1536: trời, chân trời, mặt đất, mép dưới
            for (a, b, y, h) in [(0, cat, top, cao), (cat, 461, top + cao, dat - top - cao), (461, 1224, dat, day - dat - d4), (1224, 1536, day - d4, d4)] as [(CGFloat, CGFloat, CGFloat, CGFloat)] where h > 0.5 {
                let z = h / (b - a)
                g.saveGState(); g.clip(to: CGRect(x: 0, y: y - 0.25, width: W, height: h + 0.5))
                t.draw(in: CGRect(x: 0, y: y - a * z, width: W, height: 1536 * z)); g.restoreGState()
            }
            if bien, k.vH > day, let cg = t.cgImage, let hang = cg.cropping(to: CGRect(x: 0, y: cg.height - 2, width: cg.width, height: 2)) {
                UIImage(cgImage: hang).draw(in: CGRect(x: 0, y: day - 0.5, width: W, height: k.vH - day + 0.5))
                doc(g, DuongTG.ui("#04112a00"), DuongTG.ui("#04112a"), day - 0.55 * vu, k.vH)
            }
            doc(g, troi, troi.withAlphaComponent(0), top, top + vu)
        }
        let dem = UIGraphicsImageRenderer(size: co, format: f).image { c in
            let r = CGRect(origin: .zero, size: co)
            nen.draw(in: r)
            nen.draw(in: r, blendMode: .screen, alpha: THEM[p % 5])
            c.cgContext.interpolationQuality = .high
            UIImage(cgImage: duong).draw(in: khungD)
        }
        // lớp ánh đèn chỉ thêm sáng nên dựng thưa hơn cho nhẹ máy
        let f2 = UIGraphicsImageRendererFormat(); f2.scale = min(k.sc, 1.5); f2.opaque = true; f2.preferredRange = .standard
        let ngay = UIGraphicsImageRenderer(size: co, format: f2).image { c in
            doc(c.cgContext, UIColor(hex: "#050d24"), UIColor(hex: DAT[p % 5]), dat - vu, dat + vu, tran: true)
            UIImage(cgImage: sangLen(duong, TOI[p % 5]) ?? duong).draw(in: khungD)
        }
        guard let a = dem.cgImage, let b = ngay.cgImage else { return nil }
        return (a, b)
    }
    /** Lớp đường chưa tối: chia lại từng kênh (trên giá trị sRGB, không đổi hệ màu). */
    private static func sangLen(_ cg: CGImage, _ t: (CGFloat, CGFloat, CGFloat)) -> CGImage? {
        guard let f = CIFilter(name: "CIColorMatrix") else { return nil }
        let src = CIImage(cgImage: cg)
        f.setValue(src, forKey: kCIInputImageKey)
        f.setValue(CIVector(x: 1 / t.0, y: 0, z: 0, w: 0), forKey: "inputRVector")
        f.setValue(CIVector(x: 0, y: 1 / t.1, z: 0, w: 0), forKey: "inputGVector")
        f.setValue(CIVector(x: 0, y: 0, z: 1 / t.2, w: 0), forKey: "inputBVector")
        guard let out = f.outputImage?.cropped(to: src.extent) else { return nil }
        return ci.createCGImage(out, from: src.extent)
    }

    // ---------- huy hiệu, mặt ô đất (22/12) ----------
    /** Hai màu mặt huy hiệu của khu (T.hh). */
    static let HH: [(String, String)] = [("#8FD08C", "#2F7A5C"), ("#8FDDE0", "#2A7E96"), ("#FFC3DC", "#B8558F"), ("#9CC8A0", "#4C4B8E"), ("#F7D08A", "#B06A34")]
    private var vongC: CGImage?
    /** Quầng vàng hình vành quanh huy hiệu màn tới lượt; bán kính ngoài của ảnh = r + .13. r: bán kính huy hiệu. */
    func vanh(_ r: CGFloat) -> CGImage {
        if let v = vongC { return v }
        let n: CGFloat = 256, h = n / 2, k = h / (r + 0.13)
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = false; f.preferredRange = .standard
        let v = UIGraphicsImageRenderer(size: CGSize(width: n, height: n), format: f).image { c in
            guard let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: ["#ffc13400", "#ffb02abb", "#ff942000"].map { DuongTG.hx($0) } as CFArray, locations: [0, 0.61, 1]) else { return }
            c.cgContext.drawRadialGradient(g, startCenter: CGPoint(x: h, y: h), startRadius: 0.58 * r * k, endCenter: CGPoint(x: h, y: h), endRadius: h, options: [])
        }.cgImage!
        vongC = v; return v
    }
    private var matC = [String: CGImage]()
    /** Mặt ô đất dưới món trang trí (plotSurface8): cỏ, nước, gỗ, đá, cát theo món. Khung 1,50 × .91 ô. */
    func matO(_ k: String) -> CGImage {
        let loai = ["phun": "nuoc", "ghe": "go", "ban": "go", "denda": "da", "leu": "cat", "khinh": "cat"][k] ?? "co"
        if let i = matC[loai] { return i }
        let m = ["co": ["#99bd65", "#528651", "#345745"], "nuoc": ["#7cdbdd", "#3a9cae", "#285675"], "go": ["#ddb17c", "#af714a", "#714139"],
                 "da": ["#c5c4aa", "#8a9290", "#565b70"], "cat": ["#f1c27b", "#cb874b", "#904c37"]][loai]!
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = false; f.preferredRange = .standard
        let cs = CGColorSpaceCreateDeviceRGB()
        let i = UIGraphicsImageRenderer(size: CGSize(width: 192, height: 120), format: f).image { c in
            let g = c.cgContext
            g.translateBy(x: 96, y: 60); g.scaleBy(x: 96, y: 60)
            if let a = CGGradient(colorsSpace: cs, colors: m.map { UIColor(hex: $0).cgColor } as CFArray, locations: [0, 0.62, 1]) {
                g.drawRadialGradient(a, startCenter: CGPoint(x: -0.12, y: 0.62), startRadius: 0.03, endCenter: CGPoint(x: 0, y: 0.06), endRadius: 1.08, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            }
            g.setBlendMode(.destinationIn)
            if let a = CGGradient(colorsSpace: cs, colors: [UIColor.white.cgColor, UIColor.white.cgColor, UIColor(white: 1, alpha: 0).cgColor] as CFArray, locations: [0, 0.76, 1]) {
                g.drawRadialGradient(a, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 1, options: [.drawsAfterEndLocation])
            }
        }.cgImage!
        matC[loai] = i; return i
    }

    // ---------- nhà, đèn lồng ----------
    private var anhC = [String: UIImage]()
    private func nhoAnh(_ key: String, _ f: () -> UIImage?) -> UIImage? {
        if let i = anhC[key] { return i }
        guard let i = f() else { return nil }
        anhC[key] = i; return i
    }
    /** Tên ảnh nhà của khu p (nhà theo chủ đề: thế giới 0, 2, 4, 6, 8). */
    func tenNha(_ p: Int) -> String { p == 0 ? "nha" : "nha\(p * 2 % 10)" }
    /** Nhà khu p: bản tối (nhaToi) hoặc bản sáng (nhaSang). */
    func nha(_ p: Int, sang: Bool) -> UIImage? {
        let k = tenNha(p)
        return nhoAnh("\(k)|\(sang)") {
            kit.img(k)?.multiplied(sang ? UIColor(red: 0.92, green: 0.90, blue: 1, alpha: 1) : UIColor(red: 0.60, green: 0.62, blue: 0.86, alpha: 1))
        }
    }
    /** Tên ảnh đèn lồng màu c (bản 22/12): 0 tắt, 1 thắp, 2 kính sáng lên lúc tới lượt. */
    static func den(_ c: Int, _ kieu: Int) -> String { "den\(COL[c % COL.count])\(kieu)" }

    // ---------- màu đàn, màu đèn của từng màn ----------
    private var mauC = [Int: [Int]]()
    /** Màu các đàn sau khi đã về nhà (hai đàn đã pha thì tính là một đàn màu mới). */
    func mauMan(_ i: Int) -> [Int] {
        if let m = mauC[i] { return m }
        var a = [Int]()
        if i >= 0, i < levels.count, !levels[i].map.isEmpty {
            let Q = Engine.parse(levels[i].map)
            a = Q.swarms.filter { !$0.an }.map { $0.c }
            func bot(_ c: Int) -> Bool { if let k = a.firstIndex(of: c) { a.remove(at: k); return true }; return false }
            for f in Q.flo.filter({ $0 > 0 }).sorted(by: >) {
                guard let m = Engine.MIX[f > 3 ? f - 3 : f] else { continue }
                if f > 3 { if bot(m[2]) { a.insert(m[1], at: 0); a.insert(m[0], at: 0) } }
                else if a.contains(m[0]) && a.contains(m[1]) { _ = bot(m[0]); _ = bot(m[1]); a.insert(m[2], at: 0) }
            }
        }
        if a.isEmpty { a.append(3) }
        mauC[i] = a
        return a
    }
    func mauDen(_ i: Int) -> Int { let a = mauMan(i); return a[(i * 2 + i / 5) % a.count] }

    // ---------- đồ trang trí ----------
    /** Ảnh món k (bản ngày). */
    func mon(_ k: String) -> UIImage? { nhoAnh("do|\(k)") { Res.image("vuon/do/\(k).webp")?.decoded() } }
    /** Bản đêm của món (nhân #4C62B4 rồi #8C92BC của web). */
    func monDem(_ k: String) -> UIImage? { nhoAnh("dem|\(k)") { mon(k)?.multiplied(UIColor(42, 56, 133)) } }

    /** Ảnh nhỏ trong cửa hàng: món ban ngày, ghép sẵn phần quay (anhNho). */
    func anhNho(_ k: String) -> UIImage? {
        nhoAnh("nho|\(k)") {
            guard let h = mon(k) else { return nil }
            let n: CGFloat = 200, z = n / 2 * 1.04
            let f = UIGraphicsImageRendererFormat(); f.scale = 3; f.opaque = false
            return UIGraphicsImageRenderer(size: CGSize(width: n, height: n), format: f).image { ctx in
                let g = ctx.cgContext
                g.translateBy(x: n / 2, y: n / 2 + 2)
                let r = CGRect(x: -z, y: -z, width: 2 * z, height: 2 * z)
                h.draw(in: r)
                let d = V.mon(k)
                if d?["du"] != nil, let x = mon("xich_v") { x.draw(in: r) }
                for e in (d?["quay"] as? [[Any]] ?? []) {
                    guard let b = mon(e[safe: 3] as? String ?? "") else { continue }
                    let R = GardenData.so(e[safe: 2]) / 0.97 * z
                    g.saveGState()
                    g.translateBy(x: GardenData.so(e[safe: 0]) * z, y: GardenData.so(e[safe: 1]) * z)
                    g.rotate(by: 0.4)
                    b.draw(in: CGRect(x: -R, y: -R, width: 2 * R, height: 2 * R))
                    g.restoreGState()
                }
            }
        }
    }

    /** Ảnh co giãn chín mảnh từ ảnh kit k (đã nhuộm nếu có tint): s mép cắt trong ảnh (điểm ảnh), b mép khi vẽ (dp). */
    func cat9(_ k: String, _ s: CGFloat, _ b: CGFloat, tint: UIColor? = nil) -> UIImage? {
        guard var i = kit.img(k) else { return nil }
        if let t = tint { i = i.multiplied(t) }
        guard let cg = i.cgImage else { return nil }
        let e = dp(b)
        return UIImage(cgImage: cg, scale: s / e, orientation: .up).resizableImage(withCapInsets: UIEdgeInsets(top: e, left: e, bottom: e, right: e), resizingMode: .stretch)
    }

    /** Tia loé trên kính đèn chưa thắp (glassStar8): quầng #fff4d0 và sao bốn cánh trắng ngà; bán kính ảnh = 1,78 lần cỡ sao. */
    private(set) lazy var saoKinh: CGImage = {
        let n: CGFloat = 96, f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = false; f.preferredRange = .standard
        let q = sang("#fff4d0")
        return UIGraphicsImageRenderer(size: CGSize(width: n, height: n), format: f).image { ctx in
            let g = ctx.cgContext
            UIImage(cgImage: q).draw(in: CGRect(x: 0, y: 0, width: n, height: n), blendMode: .normal, alpha: 0.54)
            g.translateBy(x: n / 2, y: n / 2); g.scaleBy(x: n / 2 / 1.78, y: n / 2 / 1.78)
            g.setFillColor(DuongTG.hx("#fffef0")); g.addPath(GameView.SAO_KINH); g.fillPath()
        }.cgImage!
    }()

    // ---------- ánh sáng của cảnh thắng 21/12 (GP2.shine, glint62 của web) ----------
    private var sangC = [String: CGImage]()
    private var loeC = [String: CGImage]()
    /** Quầng shine màu c (75% → 27% → 0, vẽ cộng sáng): ảnh vuông, khung = tâm ± bán kính. */
    func sang(_ c: UIColor) -> CGImage {
        let (r, g, b) = GardenArt.rgb(c)
        let key = "\(Int(r * 255))-\(Int(g * 255))-\(Int(b * 255))"
        if let i = sangC[key] { return i }
        let i = GardenArt.radial(c, 128, [(0, 0.75), (0.5, 0.27), (1, 0)])
        sangC[key] = i; return i
    }
    func sang(_ h: String) -> CGImage { sang(UIColor(hex: h)) }
    /** Sao loé bốn cánh (glint62) màu h: cánh dọc dài 1,5 bán kính, ảnh vuông cạnh 3 bán kính (khung = tâm ± 1,5r). */
    func loe(_ h: String) -> CGImage {
        if let i = loeC[h] { return i }
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = false; f.preferredRange = .standard
        let i = UIGraphicsImageRenderer(size: CGSize(width: 96, height: 96), format: f).image { ctx in
            Dom61.glint(ctx.cgContext, 48, 48, 32, UIColor(hex: h).cgColor)
        }.cgImage!
        loeC[h] = i; return i
    }
}

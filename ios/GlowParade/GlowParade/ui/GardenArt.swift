// Ảnh và số liệu của khu vườn lớn (chuyển từ ui/GardenArt.kt của bản Android).
// Ảnh nền vuon/nen{k}.jpg đã là vườn ban đêm; bản ban ngày (lộ ra quanh đèn đã thắp) sáng và ấm hơn, dựng một lần bằng CoreImage.
// Ảnh giữ lại giữa các lần mở vườn (giải mã ảnh nền tốn thời gian), như artCache của bản Android.
import UIKit
import CoreImage

/** Bố cục khu vườn (vuon/vuon.json): rộng w, cao h (ô), nhà, chỗ đèn của 20 màn, 12 ô đất, điểm hoạt hình của từng món. */
struct GardenData {
    let w: CGFloat
    let h: CGFloat
    let nha: CGPoint
    let cho: [CGPoint]
    /** Hố đất trong ảnh nền nằm thấp hơn toạ độ "o" của bản web .42 ô: dời tâm ô xuống giữa lòng hố để đế món ngồi khớp. */
    let oDat: [CGPoint]
    let doo: [String: Any]
    static let HO_DY: CGFloat = 0.42

    init() {
        let o = Res.json("vuon/vuon.json") as? [String: Any] ?? [:]
        w = GardenData.so(o["w"], 10)
        h = GardenData.so(o["h"], 28.538)
        nha = GardenData.pt(o["nha"])
        var c = (o["cho"] as? [Any] ?? []).map { GardenData.pt($0) }
        if c.isEmpty { c = [CGPoint(x: 5, y: 20)] }
        cho = c
        var d = (o["o"] as? [Any] ?? []).map { v -> CGPoint in let p = GardenData.pt(v); return CGPoint(x: p.x, y: p.y + GardenData.HO_DY) }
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
        halo = GardenArt.GLIT.map { GardenArt.radial($0, 160, [(0, 0.55), (0.3, 0.22), (0.65, 0.06), (1, 0)]) }
        loi = GardenArt.radial(UIColor(255, 250, 228), 96, [(0, 1), (0.22, 0.78), (0.5, 0.26), (1, 0)])
        warm = GardenArt.radial(UIColor(255, 196, 110), 160, [(0, 0.7), (0.35, 0.28), (0.7, 0.07), (1, 0)])
        bong = GardenArt.radial(UIColor(4, 9, 20), 96, [(0, 0.75), (0.55, 0.5), (1, 0)])
        matNa = GardenArt.radial(.white, 128, [(0, 1), (0.35, 0.72), (0.65, 0.28), (1, 0)])
        quangGiot = GardenArt.radial(UIColor(127, 208, 255), 64, [(0, 0.9), (0.4, 0.35), (1, 0)])
        giot = Res.image("vuon/giot.webp")?.decoded() ?? kit.img("giot")
    }

    // ---------- hoa, đàn quanh đèn (veDenVuon / veDanVuon của web) ----------
    private var hoaC = [Int: CGImage]()
    /** Bông hoa nhuộm màu c (nhạt đi: LIT·0,86 + 30), nhuỵ giữ màu gốc (flower() của web). */
    func hoa(_ c: Int) -> CGImage? {
        if let i = hoaC[c] { return i }
        guard let m = kit.img("bong") else { return nil }
        let q = LIT[c % LIT.count].rgbArray
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = false; f.preferredRange = .standard
        let r = CGRect(x: 0, y: 0, width: 128, height: 128)
        let i = UIGraphicsImageRenderer(size: r.size, format: f).image { ctx in
            let g = ctx.cgContext
            m.draw(in: r)
            g.setBlendMode(.multiply); g.setFillColor(UIColor(red: q[0], green: q[1], blue: q[2], alpha: 1).cgColor); g.fill(r)
            g.setBlendMode(.normal); g.saveGState(); g.addEllipse(in: CGRect(x: 47, y: 48, width: 34, height: 34)); g.clip(); m.draw(in: r); g.restoreGState()
            m.draw(in: r, blendMode: .destinationIn, alpha: 1)
        }.cgImage
        hoaC[c] = i; return i
    }
    /** Đầu đàn mặt vui (dd*1 của bộ kit). */
    func dau(_ c: Int) -> CGImage? { kit.img("dd\(COL[c % COL.count])1")?.cgImage }
    private var chamC = [Int: CGImage]()
    /** Chấm theo đàn: quầng màu c có lõi trắng kem #FFFDF0 (vDot + chấm 0,03 ô của web; quầng bán kính 0,19 ô). */
    func cham(_ c: Int) -> CGImage {
        if let i = chamC[c] { return i }
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = false; f.preferredRange = .standard
        let i = UIGraphicsImageRenderer(size: CGSize(width: 64, height: 64), format: f).image { ctx in
            let g = ctx.cgContext
            g.draw(dot[c], in: CGRect(x: 0, y: 0, width: 64, height: 64))
            g.setFillColor(UIColor(255, 253, 240).cgColor)
            let k: CGFloat = 32 * 0.03 / 0.19
            g.fillEllipse(in: CGRect(x: 32 - k, y: 32 - k, width: 2 * k, height: 2 * k))
        }.cgImage!
        chamC[c] = i; return i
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

    private var warmC = [String: CGImage]()
    /** Quầng ấm nhuộm màu col (warm nhân col, như LightingColorFilter của bản Android). */
    func warmMau(_ col: UIColor) -> CGImage {
        let (r, g, b) = GardenArt.rgb(col)
        let key = "\(Int(r * 255))-\(Int(g * 255))-\(Int(b * 255))"
        if let i = warmC[key] { return i }
        let i = GardenArt.radial(UIColor(red: r * 255 / 255, green: g * 196 / 255, blue: b * 110 / 255, alpha: 1), 128, [(0, 0.7), (0.35, 0.28), (0.7, 0.07), (1, 0)])
        warmC[key] = i; return i
    }

    // ---------- nền vườn ----------
    private var dem = [Int: UIImage]()
    private var ngay = [Int: UIImage]()
    private var choNap = [Int: [(UIImage?, UIImage?) -> Void]]()
    private static let hang = DispatchQueue(label: "glowparade.vuon.nen", qos: .userInitiated)
    private static let ci = CIContext(options: [.workingColorSpace: NSNull(), .outputColorSpace: NSNull()])

    func nenDem(_ p: Int) -> UIImage? { dem[p] }
    func nenNgay(_ p: Int) -> UIImage? { ngay[p] }

    /** Ảnh đêm của khu p, giải mã ngay trên luồng chính (khu đang mở: khung đầu tiên đã có vườn). */
    func napDemNgay(_ p: Int) -> UIImage? {
        if let d = dem[p] { return d }
        let d = GardenArt.docNen(p)
        dem[p] = d
        return d
    }

    /** Nạp ở luồng phụ ảnh đêm và ảnh ngày của khu p; xong gọi f trên luồng chính. */
    func nap(_ p: Int, _ f: @escaping (UIImage?, UIImage?) -> Void) {
        if let d = dem[p], let n = ngay[p] { f(d, n); return }
        if choNap[p] != nil { choNap[p]!.append(f); return }
        choNap[p] = [f]
        let co = dem[p]
        GardenArt.hang.async {
            let d = co ?? GardenArt.docNen(p)
            let n = d.flatMap { GardenArt.lamNgay($0) }
            DispatchQueue.main.async {
                if self.dem[p] == nil { self.dem[p] = d }
                if let n = n { self.ngay[p] = n }
                let fs = self.choNap[p] ?? []
                self.choNap[p] = nil
                for g in fs { g(self.dem[p], n) }
            }
        }
    }

    private static func docNen(_ p: Int) -> UIImage? { (Res.image("vuon/nen\(p).jpg") ?? Res.image("vuon/nen0.jpg"))?.decoded() }

    /** Bản ngày: nhân (1.45, 1.38, 1.22) từng kênh như ColorMatrix.setScale của bản Android (làm trên giá trị sRGB, không đổi hệ màu). */
    private static func lamNgay(_ img: UIImage) -> UIImage? {
        guard let cg = img.cgImage, let f = CIFilter(name: "CIColorMatrix") else { return nil }
        let src = CIImage(cgImage: cg)
        f.setValue(src, forKey: kCIInputImageKey)
        f.setValue(CIVector(x: 1.45, y: 0, z: 0, w: 0), forKey: "inputRVector")
        f.setValue(CIVector(x: 0, y: 1.38, z: 0, w: 0), forKey: "inputGVector")
        f.setValue(CIVector(x: 0, y: 0, z: 1.22, w: 0), forKey: "inputBVector")
        guard let out = f.outputImage?.cropped(to: src.extent), let r = ci.createCGImage(out, from: src.extent) else { return nil }
        return UIImage(cgImage: r, scale: 1, orientation: .up)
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
    /** Đèn lồng màu c: sang = ảnh đèn sáng; còn lại ảnh đèn tắt nhuộm tối (vua: màn đã thắng / tới lượt thì đỡ tối hơn). */
    func den(_ c: Int, sang: Bool, vua: Bool = false) -> UIImage? {
        let k = "den\(COL[c % COL.count])\(sang ? 1 : 0)"
        if sang { return kit.img(k) }
        return nhoAnh("\(k)|\(vua)") {
            kit.img(k)?.multiplied(vua ? UIColor(red: 0.80, green: 0.82, blue: 0.95, alpha: 1) : UIColor(red: 0.56, green: 0.58, blue: 0.76, alpha: 1))
        }
    }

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
    /** Bản đêm của món (nhân #2A3885, DEM_MON của bản Android). */
    func monDem(_ k: String) -> UIImage? { nhoAnh("dem|\(k)") { mon(k)?.multiplied(UIColor(42, 56, 133)) } }

    /** Ảnh nhỏ trong cửa hàng: món ban ngày, ghép sẵn phần quay (anhNho). */
    func anhNho(_ k: String) -> UIImage? {
        nhoAnh("nho|\(k)") {
            guard let h = mon(k) else { return nil }
            let n: CGFloat = 200, z = n / 2 * 1.04
            let f = UIGraphicsImageRendererFormat(); f.scale = 2; f.opaque = false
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

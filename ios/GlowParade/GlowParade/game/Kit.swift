// Ảnh (assets/kit, assets/vuon...), âm thanh (assets/am) và danh sách màn (assets/levels.json).
import UIKit

/** Độ phân giải vẽ chung của cả app: đúng số điểm ảnh thật của máy (iPhone 3x thì vẽ 3x). Trước 22/12 chặn ở 2x nên hình bị kéo giãn, trông mờ. */
enum Net {
    static let sc: CGFloat = {
        #if DEBUG
        let n = UserDefaults.standard.double(forKey: "net")   // -net 2: vẽ ở 2x để so sánh độ nét và hiệu năng
        if n > 0 { return min(UIScreen.main.scale, CGFloat(n)) }
        #endif
        return UIScreen.main.scale
    }()
    /** Độ phân giải của lớp chuyển động trong màn chơi (đèn, đàn, hạt): vẽ lại mỗi khung hình nên tốn nhất.
        Máy từ iPhone 11 trở về trước vẽ ở 2x: XS chơi 30 phút ở 3x nóng máy tụt còn 45–50 khung/giây (đo 22/12). Nền và giao diện vẫn 3x. */
    static let dong: CGFloat = {
        #if DEBUG
        let n = UserDefaults.standard.double(forKey: "netDong")   // -netDong 2 hoặc 3: ép để so sánh
        if n > 0 { return min(sc, CGFloat(n)) }
        #endif
        return mayCu ? min(sc, 2) : sc
    }()
    /** iPhone 11 (iPhone12,x) trở về trước. Máy ảo và iPad tính là máy mới. */
    private static let mayCu: Bool = {
        var u = utsname(); uname(&u)
        let ten = withUnsafeBytes(of: &u.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
        guard ten.hasPrefix("iPhone"), let doi = Int(ten.dropFirst(6).prefix { $0.isNumber }) else { return false }
        return doi <= 12
    }()
}
import AVFoundation

/** Một màn trong levels.json. tay: màn dạy luật (không giới hạn lượt chạm). */
struct LevelData {
    let par: Int
    let map: [String]
    let tay: Bool, dinh: Bool, nghi: Bool, ket: Bool
    let tip: String?
}

func loadLevels() -> [LevelData] {
    let a = Res.json("levels.json") as? [[String: Any]] ?? []
    func flag(_ o: [String: Any], _ k: String) -> Bool {
        if let n = o[k] as? NSNumber { return n.intValue == 1 || n.boolValue }
        return false
    }
    return a.map { o in
        LevelData(par: (o["par"] as? NSNumber)?.intValue ?? 1, map: o["map"] as? [String] ?? [],
                  tay: o["tay"] != nil && !(o["tay"] is NSNull), dinh: flag(o, "dinh"), nghi: flag(o, "nghi"), ket: flag(o, "ket"),
                  tip: (o["tip"] as? String).flatMap { $0.isEmpty ? nil : $0 })
    }
}

/** Bộ ảnh kit/: mỗi ảnh có [rộng, cao, tâm chân theo chiều ngang 0..1] trong kit.json. */
final class Kit {
    private let meta: [String: [Double]]
    private var cache = [String: UIImage]()
    private var miss = Set<String>()
    private let lock = NSLock()

    init() {
        let o = Res.json("kit/kit.json") as? [String: Any] ?? [:]
        var m = [String: [Double]]()
        for (k, v) in o { if let a = v as? [NSNumber] { m[k] = a.map { $0.doubleValue } } }
        meta = m
    }

    /** Ảnh kit/k.webp. Một số tên là biến thể của bản Android: "_t" (cắt sát), "ff?m" (đom đóm nhạt), "xnha"/"xchoi". */
    func img(_ k: String) -> UIImage? {
        lock.lock(); defer { lock.unlock() }
        if let i = cache[k] { return i }
        if miss.contains(k) { return nil }
        // badges61() / Assets.veDd của bản Android: ảnh đom đóm dd{màu}{mặt} vẽ lại bằng Dom61 (cánh xoè 0,65), khung 210×204
        var i = Kit.laDd(k) ? Kit.veDd(k) : Res.image("kit/\(k).webp")
        if i == nil {
            if k.hasSuffix("_t") { i = Res.image("kit/\(k.dropLast(2)).webp") }
            else if k == "xnha" { i = Res.image("kit/inha.webp") }
            else if k == "xchoi" { i = Res.image("kit/ichoi.webp") }
            else if k.count == 4 && k.hasPrefix("ff") && k.hasSuffix("m") { i = Res.image("kit/\(k.prefix(3)).webp")?.faded(0.6) }
            else if k.count == 4 && k.hasPrefix("dd"), let m = k.last, "3LR".contains(m) { i = Res.image("kit/\(k.prefix(3))0.webp")?.matMoi(m) }
        }
        // giải nén sẵn để lúc vẽ không phải giải mã lại
        if let x = i { i = x.decoded() }
        if let x = i { cache[k] = x } else { miss.insert(k) }
        return i
    }

    static func laDd(_ k: String) -> Bool {
        let a = Array(k); return a.count == 4 && a[0] == "d" && a[1] == "d" && "rgbyop".contains(a[2]) && "0123LR".contains(a[3])
    }
    /** dd?0 thường, 1 cười, 2 buồn, 3 chớp mắt, L/R liếc trái/phải. Vẽ gấp đôi cho nét. */
    private static func veDd(_ k: String) -> UIImage? {
        let a = Array(k), c = Array("rgbyop").firstIndex(of: a[2]) ?? 0, m = a[3]
        var o = Dom61.Opt()
        if m == "L" { o.look = -1 } else if m == "R" { o.look = 1 }
        let face = Int(String(m)) ?? 0
        let f = UIGraphicsImageRendererFormat(); f.scale = 2; f.opaque = false
        return UIGraphicsImageRenderer(size: CGSize(width: 210, height: 204), format: f).image { ctx in
            let g = ctx.cgContext; g.translateBy(x: 105, y: 102); g.scaleBy(x: 1.92, y: 1.92)
            Dom61.firefly(g, c, 0, 0, face, 0.65, o)
        }
    }

    /** Tỉ lệ rộng / cao. */
    func ratio(_ k: String) -> CGFloat {
        if Kit.laDd(k) { return 210.0 / 204.0 }
        if let m = meta[k], m.count >= 2, m[1] > 0 { return CGFloat(m[0] / m[1]) }
        if let i = img(k), i.size.height > 0 { return i.size.width / i.size.height }
        return 1
    }
    /** Tâm chân theo chiều ngang (0..1). */
    /** Cỡ ảnh gốc (điểm ảnh) ghi trong kit.json. */
    func px(_ k: String) -> CGSize { if Kit.laDd(k) { return CGSize(width: 210, height: 204) }; return meta[k].flatMap { $0.count >= 2 ? CGSize(width: $0[0], height: $0[1]) : nil } ?? img(k)?.size ?? CGSize(width: 1, height: 1) }
    func anchorX(_ k: String) -> CGFloat { meta[k].flatMap { $0.count > 2 ? CGFloat($0[2]) : nil } ?? 0.5 }
}

extension UIImage {
    /** Mặt mới dựng từ ảnh dd?0 (ảnh chỉ có mặt thường và mặt vui): phủ màu da lấy hai bên lên mắt, rồi
        "3" vẽ mi nhắm cong xuống (face 3 của firefly61), "L"/"R" vẽ lại con ngươi lệch trái/phải (look ±1 của web). */
    func matMoi(_ kieu: Character) -> UIImage? {
        guard let cg = cgImage else { return nil }
        let w = cg.width, h = cg.height
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue), let raw = ctx.data else { return nil }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        ctx.translateBy(x: 0, y: CGFloat(h)); ctx.scaleBy(x: 1, y: -1)
        let d = raw.assumingMemoryBound(to: UInt8.self), bpr = ctx.bytesPerRow
        func px(_ x: CGFloat, _ y: CGFloat) -> CGColor {
            let o = max(0, min(h - 1, Int(y))) * bpr + max(0, min(w - 1, Int(x))) * 4
            let a = max(1, CGFloat(d[o + 3])) / 255
            return CGColor(red: CGFloat(d[o]) / 255 / a, green: CGFloat(d[o + 1]) / 255 / a, blue: CGFloat(d[o + 2]) / 255 / a, alpha: 1)
        }
        // mắt trong ảnh dd?0 (131–132 × 231–232 điểm ảnh): tâm (42,5 | 89; 94), tròn bán kính ~8, đo trên cả 6 màu
        let k = CGFloat(w) / 132, ey = 94 * k, rx = 10.5 * k, ry = 11.5 * k
        for x in [42.5 * k, 89 * k] {
            let con = px(x, ey + 3 * k)
            let gr = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [px(x - rx - 2, ey), px(x + rx + 2, ey)] as CFArray, locations: [0, 1])!
            ctx.saveGState(); ctx.addEllipse(in: CGRect(x: x - rx, y: ey - ry, width: rx * 2, height: ry * 2)); ctx.clip()
            ctx.drawLinearGradient(gr, start: CGPoint(x: x - rx, y: ey), end: CGPoint(x: x + rx, y: ey), options: [])
            ctx.restoreGState()
            if kieu == "3" {
                ctx.setStrokeColor(CGColor(red: 0.13, green: 0.10, blue: 0.16, alpha: 1)); ctx.setLineWidth(3.4 * k); ctx.setLineCap(.round)
                ctx.move(to: CGPoint(x: x - 7.2 * k, y: ey + 0.5 * k)); ctx.addQuadCurve(to: CGPoint(x: x + 7.2 * k, y: ey + 0.5 * k), control: CGPoint(x: x, y: ey + 7 * k))
                ctx.strokePath()
            } else {
                let hg: CGFloat = kieu == "L" ? -1 : 1, cx = x + hg * 4.6 * k, r = 8.4 * k, hr = 2.1 * k
                ctx.setFillColor(con); ctx.fillEllipse(in: CGRect(x: cx - r, y: ey - r, width: 2 * r, height: 2 * r))
                ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.95))
                ctx.fillEllipse(in: CGRect(x: cx - 0.6 * k + hg * 1.2 * k - hr, y: ey - 4 * k - hr, width: 2 * hr, height: 2 * hr))
            }
        }
        return ctx.makeImage().map { UIImage(cgImage: $0) }
    }
    /** Vẽ lại vào bộ nhớ (ảnh đã giải nén, scale 1 điểm ảnh = 1 điểm ảnh gốc). */
    func decoded() -> UIImage {
        guard let cg = cgImage else { return self }
        let w = cg.width, h = cg.height
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { return self }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        guard let out = ctx.makeImage() else { return self }
        return UIImage(cgImage: out, scale: 1, orientation: .up)
    }
    /** Bản mờ đi (alpha a). */
    func faded(_ a: CGFloat) -> UIImage {
        let r = UIGraphicsImageRenderer(size: size, format: { let f = UIGraphicsImageRendererFormat(); f.scale = scale; return f }())
        return r.image { _ in draw(at: .zero, blendMode: .normal, alpha: a) }
    }
    /** Nhuộm theo kiểu LightingColorFilter(mul, 0): nhân từng kênh màu. */
    func multiplied(_ c: UIColor) -> UIImage {
        let r = UIGraphicsImageRenderer(size: size, format: { let f = UIGraphicsImageRendererFormat(); f.scale = scale; return f }())
        return r.image { ctx in
            draw(at: .zero)
            c.setFill()
            ctx.cgContext.setBlendMode(.multiply)
            ctx.cgContext.fill(CGRect(origin: .zero, size: size))
            draw(at: .zero, blendMode: .destinationIn, alpha: 1)
        }
    }
}

/** Tiếng động ngắn và nhạc nền. */
final class Sfx {
    private var pools = [String: [AVAudioPlayer]]()
    private var music: AVAudioPlayer?
    /** Hiệu ứng âm thanh. */
    var on = true
    /** Nhạc nền. */
    var nhacOn = true
    var amBat: Bool {
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "hienLoa") { return true }   // -hienLoa 1: vẽ loa bật để chụp ảnh store, tiếng vẫn tắt
        #endif
        return on || nhacOn
    }

    /** Tạo 57 trình phát trên luồng chính mất hơn 1 giây lúc mở app (đo trên máy ảo), nên nạp ở luồng nền:
     tiếng của màn tải (sương, chuông) trước, mỗi tiếng xong là dùng được ngay; tiếng chưa nạp xong thì bỏ qua lần phát đó. */
    init() {
        let ds = Res.list("am").filter { $0.hasSuffix(".m4a") && $0 != "nhac.m4a" }
        let truoc = ["suong.m4a", "chuong.m4a"]
        let thuTu = ds.filter { truoc.contains($0) } + ds.filter { !truoc.contains($0) }.sorted()
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            for f in thuTu {
                let url = Res.url("am/\(f)")
                let pool: [AVAudioPlayer] = (0..<3).compactMap { _ in
                    let p = try? AVAudioPlayer(contentsOf: url); p?.enableRate = true; p?.prepareToPlay(); return p
                }
                DispatchQueue.main.async { self?.pools[String(f.dropLast(4))] = pool }
            }
        }
    }

    /** pan: -1 trái .. 1 phải, rate: cao độ. */
    func play(_ k: String, pan: Float = 0, rate: Float = 1, vol: Float = 0.9) {
        guard on, let pool = pools[k], !pool.isEmpty else { return }
        let p = pool.first { !$0.isPlaying } ?? pool[0]
        p.currentTime = 0
        p.pan = pan.clamped(-1, 1)
        p.rate = rate.clamped(0.5, 2)
        p.volume = vol
        p.play()
    }

    func startMusic() {
        guard nhacOn else { return }
        if music == nil {
            music = try? AVAudioPlayer(contentsOf: Res.url("am/nhac.m4a"))
            music?.numberOfLoops = -1; music?.volume = 0.58; music?.prepareToPlay()
        }
        if music?.isPlaying == false { music?.play() }
    }
    func pauseMusic() { if music?.isPlaying == true { music?.pause() } }
}

/** Rung (thay Vibrator / HapticFeedback của Android). Kiểu: light, medium, heavy, soft, rigid, canh, mang, thang. */
enum Rung {
    static var on = true
    private static let gens: [String: UIImpactFeedbackGenerator] = [
        "light": .init(style: .light), "medium": .init(style: .medium), "heavy": .init(style: .heavy),
        "soft": .init(style: .soft), "rigid": .init(style: .rigid)]
    private static let note = UINotificationFeedbackGenerator()
    static func buzz(_ s: String) {
        guard on else { return }
        switch s {
        case "canh", "mang": note.notificationOccurred(.warning)
        case "thang", "win": note.notificationOccurred(.success)
        case "loi", "lose": note.notificationOccurred(.error)
        default: (gens[s] ?? gens["light"])?.impactOccurred()
        }
    }
}

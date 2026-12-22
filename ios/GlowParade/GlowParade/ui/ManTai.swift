// Màn tải khi mở app (playSplash của bản web, 2,48 giây), rồi lớp phủ ấm chuyển vào màn chơi (drawBloom64, dùng lại ToaNang).
// Toạ độ theo khung Figma 390 × 844 như web. Ảnh nền, dải vườn, logo, ngôi sao thanh tải ở assets/mo (trùng từng byte với bản web 21/12).
// Phần lớn và ít đổi (nền, hai quạt tia, quầng mặt trời, vườn, logo) là lớp GPU; mỗi khung chỉ vẽ lại các phần nhỏ:
// hạt quanh quầng sáng, sao lấp lánh, chùm tia, ba đom đóm bay lên thành đội hình, ánh loé trên chữ, thanh tải.
import UIKit

final class ManTai: UIView {
    private let kit: Kit
    private let calm = UIAccessibility.isReduceMotionEnabled
    private var dai: CGFloat { calm ? 0.72 : 2.48 }
    private let nenBen = [CALayer(), CALayer()], vuonBen = [CALayer(), CALayer()]
    private let nenL = CALayer(), vuonL = CALayer(), logoL = CALayer(), nang = CALayer()
    private let quat = [CALayer(), CALayer()]
    private let sau = Ve(), truoc = Ve(), loe = Ve(), dongHo = Ve()
    private var link: CADisplayLink?
    private var t: CGFloat = 0, last: CFTimeInterval = 0, prevT: CGFloat = -1
    private var R: CGFloat = 1, offX: CGFloat = 0, offY: CGFloat = 0, key = ""
    private var anh: [String: UIImage] = [:]
    /** Ảnh của màn tải, giải nén sẵn (preparingForDisplay). AppDelegate gọi ở luồng nền ngay lúc mở; static let khởi tạo một lần, luồng khác cần thì chờ. */
    static let ANH: [String: UIImage] = {
        var d = [String: UIImage]()
        for (k, p) in [("nen", "mo/tai_nen.webp"), ("vuon", "mo/tai_vuon.webp"), ("logo", "mo/oblogo.webp"), ("sao", "mo/tai_sao.png")] {
            if let i = Res.image(p) { d[k] = i.preparingForDisplay() ?? i }
        }
        return d
    }()
    /** Sao ở đầu thanh tải = sao thưởng trong game (litAward, SaoVe) thay ảnh tai_sao riêng của màn tải (21/12). Vẽ sẵn ở cỡ 2·20 điểm, cắt bỏ lề. */
    private let saoAnh: UIImage? = {
        let S: CGFloat = 40, img = SaoVe.anh(S, 1), P = SaoVe.le(S) * img.scale
        guard let cg = img.cgImage?.cropping(to: CGRect(x: P, y: P, width: S * img.scale, height: S * img.scale)) else { return ManTai.ANH["sao"] }
        return UIImage(cgImage: cg, scale: img.scale, orientation: .up)
    }()
    private var daPhu = false
    /** Gọi 0,28 s trước khi hết, với tâm cửa nhà trong cảnh (toạ độ của view): bắt đầu lớp phủ ấm. */
    var phuAm: ((CGPoint) -> Void)?
    /** Gọi một lần sau khung đầu: việc nặng (dựng khu vườn phía dưới) làm lúc này để khung đầu hiện sớm.
     Nhịp của màn tải giới hạn mỗi bước 0,08 s nên lần khựng đó chỉ như dừng ở khung đầu thêm một chút. */
    var daHien: (() -> Void)?
    /** Gọi khi hết màn tải: gỡ màn tải (lớp phủ ấm đang che kín). */
    var xong: (() -> Void)?
    /** Phát tiếng: tên, tốc độ, độ to. */
    var tieng: ((String, Float, Float) -> Void)?

    private static let SAO: [(CGFloat, CGFloat, CGFloat)] = [(27, 97, 3), (112, 51, 2.5), (278, 53, 4), (346, 72, 1.7), (361, 240, 4), (41, 312, 4), (322, 324, 2.6), (21, 528, 3.8), (254, 541, 2.5), (110, 616, 3), (282, 645, 4), (345, 685, 2.3)]
    private static let COLS = ["#ff4b4f", "#66ed91", "#42b8ff", "#ffdc45", "#ff902c", "#c87aff"]
    private let flies = [0, 2, 3]

    #if DEBUG
    /** -lapTai 1: chạy lại màn tải mãi (không chuyển cảnh) để đo; ghi Documents/fps-tai.txt sau 6 giây. */
    private let lap = UserDefaults.standard.bool(forKey: "lapTai")
    /** -dungTai 1.2: đứng yên ở giây 1,2 của màn tải (để so với bản web cùng thời điểm). */
    private let dung = CGFloat(UserDefaults.standard.double(forKey: "dungTai"))
    private var doN = 0, doT0: CFTimeInterval = 0, doMax: CFTimeInterval = 0, daGhi = false
    private lazy var batDauDo = CACurrentMediaTime()
    #endif

    init(kit: Kit) {
        self.kit = kit
        super.init(frame: .zero)
        backgroundColor = UIColor(hex: "#0B1420")
        isAccessibilityElement = true; accessibilityLabel = Chu.T("dangtai"); accessibilityTraits = .updatesFrequently
        nenL.contents = ManTai.ANH["nen"]?.cgImage; nenL.contentsGravity = .resize
        layer.addSublayer(nenL)
        for l in nenBen { l.contents = nenL.contents; l.contentsGravity = .resize; l.isHidden = true; layer.addSublayer(l) }
        for q in quat { q.compositingFilter = "screenBlendMode"; q.opacity = 0; layer.addSublayer(q) }
        // hai quạt tia tính từng điểm ảnh: làm ở luồng nền để khung đầu hiện ngay, xong thì gắn vào (lúc đó mặt trời còn mờ)
        if !calm {
            DispatchQueue.global(qos: .userInteractive).async { [weak self] in
                let a = CanhThang.quat0, b = CanhThang.quat1
                DispatchQueue.main.async { self?.quat[0].contents = a; self?.quat[1].contents = b }
            }
        }
        nang.contents = CanhThang.quang("#ffad55", 256); nang.compositingFilter = "plusL"; nang.opacity = 0
        layer.addSublayer(nang)
        let sc = Net.sc
        for v in [sau, truoc, loe, dongHo] {
            v.isOpaque = false; v.backgroundColor = .clear; v.tiLe = sc; v.isUserInteractionEnabled = false
            v.layer.contentsFormat = .RGBA8Uint
        }
        sau.tiLe = min(sc, 2)
        addSubview(sau)
        vuonL.contents = ManTai.ANH["vuon"]?.cgImage; vuonL.contentsGravity = .resize
        layer.addSublayer(vuonL)
        for l in vuonBen { l.contents = vuonL.contents; l.contentsGravity = .resize; l.isHidden = true; layer.addSublayer(l) }
        addSubview(truoc)
        logoL.contents = ManTai.ANH["logo"]?.cgImage; logoL.contentsGravity = .resize; logoL.minificationFilter = .trilinear
        layer.addSublayer(logoL)
        addSubview(loe); addSubview(dongHo)
        sau.ve = { [weak self] g in self?.veSau(g) }
        truoc.ve = { [weak self] g in self?.veTruoc(g) }
        loe.ve = { [weak self] g in self?.veLoe(g) }
        dongHo.ve = { [weak self] g in self?.veDongHo(g) }
        if calm { t = 0 }
    }
    required init?(coder: NSCoder) { fatalError() }

    // ---------- toạ độ ----------
    private func P(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: offX + x * R, y: offY + y * R) }
    private func khung(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect { CGRect(x: offX + x * R, y: offY + y * R, width: w * R, height: h * R) }
    /** Mép trên thanh tải (theo khung 390 × 844): thanh trôi xuống theo phần màn hình dài hơn 844. */
    private var dhY: CGFloat { 731 + (bounds.height / R - 844) * 0.32 }
    /** Đưa ngữ cảnh của một lớp vẽ về toạ độ thiết kế. */
    private func vaoKhung(_ g: CGContext, _ v: UIView) { g.translateBy(x: offX - v.frame.minX, y: offY - v.frame.minY); g.scaleBy(x: R, y: R) }

    override func layoutSubviews() {
        super.layoutSubviews()
        let W = bounds.width, H = bounds.height
        guard W > 10, H > 10 else { return }
        let k = "\(W)x\(H)"
        if k == key { return }
        key = k
        R = min(W / 390, H / 844); offX = (W - 390 * R) / 2; offY = (H - 844 * R) / 2
        CATransaction.begin(); CATransaction.setDisableActions(true)
        let W0 = Dp.rongCanh(bounds.size), X0 = (W - W0) / 2   // iPad: ảnh giữ đúng dáng, hai bên nối ảnh lật gương
        nenL.frame = CGRect(x: X0, y: 0, width: W0, height: H)
        let gy = H * 1547 / 2532
        vuonL.frame = CGRect(x: X0, y: gy, width: W0, height: H - gy)
        for (goc, ben) in [(nenL, nenBen), (vuonL, vuonBen)] {
            for (i, l) in ben.enumerated() {
                l.isHidden = X0 < 1; l.transform = CATransform3DIdentity
                l.frame = CGRect(x: i == 0 ? X0 - W0 * Dp.GIAN + 0.5 : X0 + W0 - 0.5, y: goc.frame.minY, width: W0 * Dp.GIAN, height: goc.frame.height); l.transform = CATransform3DMakeScale(-1, 1, 1)
            }
        }
        sau.frame = khung(0, 380, 390, 360)
        truoc.frame = CGRect(x: 0, y: 0, width: W, height: min(H, P(0, 712).y))
        loe.frame = khung(5, 40, 380, 280)
        dongHo.frame = khung(20, dhY - 30, 350, 120)
        logoL.bounds = CGRect(x: 0, y: 0, width: 354 * R, height: 236 * R)
        CATransaction.commit()
        capNhat()
    }

    // ---------- nhịp ----------
    private final class Nhip { weak var c: ManTai?; init(_ c: ManTai) { self.c = c }
        @objc func tick(_ l: CADisplayLink) { c?.tick(l) } }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        link?.invalidate(); link = nil
        guard window != nil else { return }
        let l = CADisplayLink(target: Nhip(self), selector: #selector(Nhip.tick(_:)))
        l.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
        l.add(to: .main, forMode: .common); link = l
    }
    deinit { link?.invalidate() }

    fileprivate func tick(_ l: CADisplayLink) {
        #if DEBUG
        if last == 0 { ghiMo(); _ = batDauDo }
        #endif
        if let f = daHien { daHien = nil; DispatchQueue.main.async(execute: f) }
        if last > 0 { t += CGFloat(min(0.08, max(0, l.timestamp - last))) }
        #if DEBUG
        // đo sau giây đầu: lúc đó khu vườn đã dựng xong ở dưới (lần khựng đó là cố ý, để khung đầu hiện sớm)
        if lap && last > 0 && !daGhi && l.timestamp - batDauDo > 1 {
            if doT0 == 0 { doT0 = l.timestamp } else { doN += 1; doMax = max(doMax, l.timestamp - last) }
            if l.timestamp - doT0 >= 6 { ghiDo(l.timestamp - doT0) }
        }
        #endif
        last = l.timestamp
        #if DEBUG
        if dung > 0 { t = dung; prevT = t; capNhat(); return }
        #endif
        cue()
        prevT = t
        #if DEBUG
        if lap && t >= dai { t = 0; prevT = -1 }
        #endif
        if !calm && !daPhu && t >= dai - 0.28 && !lapDo { daPhu = true; phuAm?(CGPoint(x: bounds.midX, y: bounds.height * 641 / 844)) }
        if t >= dai && !lapDo {
            link?.invalidate(); link = nil
            xong?(); xong = nil
            return
        }
        capNhat()
    }
    private var lapDo: Bool {
        #if DEBUG
        return lap
        #else
        return false
        #endif
    }

    /** Tiếng (cue của web): 3 tiếng sương lúc 0,15/0,25/0,35 s, chuông 0,34 s trước khi hết. */
    private func cue() {
        func moc(_ a: CGFloat) -> Bool { prevT < a && t >= a && t - a < 0.24 }
        if !calm { for i in 0..<3 where moc(0.15 + CGFloat(i) * 0.1) { tieng?("suong", 1.09 + Float(i) * 0.18, 0.42) } }
        if moc(dai - 0.34) { tieng?("chuong", 1.13, 0.4) }
    }

    private func ease(_ x: CGFloat) -> CGFloat { 1 - pow(1 - min(1, max(0, x)), 3) }
    private func unit(_ a: CGFloat, _ b: CGFloat, _ x: CGFloat) -> CGFloat { ease((x - a) / (b - a)) }
    private var warmth: CGFloat { calm ? 0 : sin(min(1, max(0, (t - 0.13) / 0.58)) * .pi) }
    private var sun: CGFloat { calm ? 1 : 0.4 + 0.6 * unit(0, 0.48, t) }
    /** Tiến độ thanh tải: nhanh lúc đầu, chậm dần, đầy trước khi hết 0,33 s. */
    private var tienDo: CGFloat {
        let u = min(1, max(0, t / (dai - 0.33)))
        return min(1, max(0, 0.01 + 0.99 * (u + sin(.pi * u) * 0.11)))
    }

    private func capNhat() {
        guard R > 0, key != "" else { return }
        let w = warmth, s = sun
        CATransaction.begin(); CATransaction.setDisableActions(true)
        if !calm {   // victoryLights(ctx, rays, 390, 568, 1.09, t, sun, warmth)
            let c = P(195, 568), r = 1.09 * R
            for (i, q) in quat.enumerated() {
                let rr = (i == 1 ? 224 : 274) * r * (1 + 0.035 * sin(t * 1.4 + CGFloat(i)))
                q.bounds = CGRect(x: 0, y: 0, width: 2 * rr, height: 2 * rr); q.position = c
                q.setAffineTransform(CGAffineTransform(rotationAngle: i == 1 ? 0.35 - t * 0.127 : t * 0.265))
                q.opacity = Float(s * (i == 1 ? 0.13 : 0.275) * (0.94 + 0.06 * sin(t * 2) + w * 0.38))
            }
            let rn = (188 + 32 * w) * r
            nang.bounds = CGRect(x: 0, y: 0, width: 2 * rn, height: 2 * rn); nang.position = c; nang.opacity = Float(min(1, s * (0.42 + 0.23 * w)))
        }
        // logo nảy nhẹ khi hiện, nhấp nhô 1,7 điểm
        let grow = calm ? 1 : 1 - 0.055 * exp(-5 * t) * cos(9 * t)
        logoL.position = P(195, 181 + (calm ? 0 : 1.7 * sin(3 * t)))
        logoL.setAffineTransform(CGAffineTransform(scaleX: grow, y: grow))
        CATransaction.commit()
        for v in [sau, truoc, loe, dongHo] { v.setNeedsDisplay() }
    }

    // ---------- công cụ vẽ (GP2 của web) ----------
    private func shine(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ c: String, _ a: CGFloat) {
        if a <= 0.004 || r <= 0 { return }
        guard let im = CanhThang.quang(c, r * R > 24 ? 128 : 48) else { return }
        g.saveGState(); g.setAlpha(min(1, a)); g.setBlendMode(.plusLighter)
        g.draw(im, in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
        g.restoreGState()
    }
    private func oval(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ c: String, _ a: CGFloat) {
        if a <= 0.004 { return }
        g.saveGState(); g.setAlpha(min(1, a)); g.setFillColor(DuongTG.hx(c))
        g.fillEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
        g.restoreGState()
    }
    private func glint(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ c: String, _ a: CGFloat = 1) {
        if a <= 0.004 || r <= 0 { return }
        g.saveGState(); g.setAlpha(min(1, a)); g.translateBy(x: x, y: y); g.scaleBy(x: r, y: r)
        g.addPath(CanhThang.GLINT); g.setFillColor(DuongTG.hx(c)); g.fillPath()
        g.restoreGState()
    }
    /** gleam của web: quầng vàng + sao bốn cánh. */
    private func gleam(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ c: String = "#ffe19b") {
        if r < 0.1 { return }
        shine(g, x, y, r * 3.7, c, 0.52); glint(g, x, y, r, "#fffbe0")
    }

    // ---------- các lớp vẽ lại mỗi khung ----------
    /** 27 hạt sáng quay quanh quầng mặt trời (nằm sau dải vườn). */
    private func veSau(_ g: CGContext) {
        if calm { return }
        vaoKhung(g, sau)
        let s = sun
        g.translateBy(x: 195, y: 568); g.scaleBy(x: 1.09, y: 1.09)
        for i in 0..<27 {
            let fi = CGFloat(i)
            let a = fi * 2.4 + t * (0.16 + 0.05 * CGFloat(i % 3)), r = 124 + 42 * sin(23 * fi + t * 0.55)
            let X = r * cos(a), Y = r * sin(a) * 0.9
            let p = 0.5 + 0.5 * sin(t * 2.8 - fi * 7), al = s * p * 0.87
            shine(g, X, Y, 6, "#ffcf61", 0.5 * al)
            if i % 4 == 0 { glint(g, X, Y, 2.5, "#ffedb3", al) } else { oval(g, X, Y, 1, "#fff7b2", al) }
        }
    }

    /** Chùm tia, 12 sao, quầng ở cửa nhà, ba đom đóm bay lên thành đội hình. */
    private func veTruoc(_ g: CGContext) {
        vaoKhung(g, truoc)
        let u = calm ? 1.4 : t
        if !calm {
            let w = warmth
            if t > 0.32 && t < 0.88 {   // victoryBurst(ctx, 390, 533, .94, v)
                let v = (t - 0.32) / 0.56
                for i in 0..<13 {
                    let fi = CGFloat(i), a = -3.23 + fi * 0.271, r = 0.94 * (64 + 142 * ease(v)) * (1 + 0.11 * sin(fi * 37))
                    glint(g, 195 + cos(a) * r, 533 + r * sin(a) + 35 * v * v, sin(v * .pi) * (i % 2 == 1 ? 3.5 : 6), "#ffdf85")
                }
            }
            for (i, s) in ManTai.SAO.enumerated() { gleam(g, s.0, s.1, s.2 * (0.4 + pow(sin(t * 2.8 + CGFloat(i)), 6))) }
            let ky = bounds.height / (844 * R)
            shine(g, 195, 422 + 219 * ky, 32 + 9 * w, "#ffbd55", 0.21 + 0.48 * w + 0.036 * sin(t * 3) + 0.48 * unit(1.95, 2.27, t))
        }
        veDom(g, u)
    }

    /** victoryPose(i, 3, t, 390, 420, 1): chỉ lấy độ nghiêng. */
    private func pose(_ i: Int, _ t: CGFloat) -> CGFloat {
        let phase = (CGFloat(i) - 1) * 2 * .pi / 3, el = t - 1.15
        let q = phase + el * 0.77 + 0.083 * sin(el * 1.6 + phase) + 0.036 * sin(t * 2.1 + CGFloat(i))
        return cos(q) * 0.237 - 0.058 * sin(q * 2)
    }
    /** formation của web: ba đom đóm bay lên từ cửa nhà, đứng thành hình chữ V dưới chữ, con giữa to nhất. */
    private func doiHinh(_ i: Int, _ clock: CGFloat) -> (X: CGFloat, Y: CGFloat, size: CGFloat, bank: CGFloat) {
        let t = calm ? 1.4 : clock
        let mid = i == 2, side: CGFloat = i == 0 ? -1 : 1, fi = CGFloat(i)
        let a = calm ? 1 : unit(0.04 + fi * 0.09, 0.79 + fi * 0.1, t), b = 1 - a
        let pulse = calm ? 0 : sin((t - 1) * 3.8 + fi * 2)
        let x = mid ? 195 + 16 * sin((t - 1.36) * 3) : 195 + side * (121 + 9 * cos((t - 1.41) * 3.3 + fi * 0.4))
        let y = mid ? 438 + 11 * pulse : 372 + 10 * pulse + side * 5
        let X = mid ? 195 + sin(a * .pi) * 16 + (x - 195) * a : 195 + side * (72 * b + 48 * sin(a * .pi)) + a * (x - 195)
        let Y = (mid ? 527 : 582) * b + y * a - (mid ? 26 : 15) * sin(a * .pi)
        let size = (mid ? 0.67 : 0.46) * b + a * (mid ? 1.74 + 0.055 * pulse : 0.93 + 0.035 * pulse)
        let ob = pose(i, t)
        let bank = mid ? -0.09 + ob * 0.38 : side * (0.18 + 0.31 * sin(a * .pi)) + ob * 0.28
        // 21/12: đom đóm nhỏ lại: con giữa ×.80, hai bên ×.86
        return (X, Y, size * (mid ? 0.80 : 0.86), bank)
    }

    private lazy var canh: UIImage? = {
        guard let cb = kit.img("canh"), let cg = cb.cgImage, let half = cg.cropping(to: CGRect(x: cg.width / 2, y: 0, width: cg.width - cg.width / 2, height: cg.height)) else { return nil }
        return UIImage(cgImage: half)
    }()
    /** Ảnh vẽ sẵn ở cỡ w × h điểm (8 bit), giữ trong bộ nhớ của màn tải. */
    private func sprite(_ k: String, _ src: UIImage?, _ w: CGFloat, _ h: CGFloat) -> UIImage? {
        let key = "\(k)@\(Int(w * 10))x\(Int(h * 10))"
        if let i = anh[key] { return i }
        guard let src = src, w >= 1, h >= 1 else { return nil }
        let f = UIGraphicsImageRendererFormat(); f.scale = Net.sc; f.opaque = false; f.preferredRange = .standard
        let i = UIGraphicsImageRenderer(size: CGSize(width: w, height: h), format: f).image { _ in src.draw(in: CGRect(x: 0, y: 0, width: w, height: h)) }
        anh[key] = i; return i
    }

    /** drawVictoryFlights với đội hình riêng: bụng rắc vệt sáng, con nhỏ vẽ trước. */
    private func veDom(_ g: CGContext, _ t: CGFloat) {
        struct Con { let i: Int, c: Int, X: CGFloat, Y: CGFloat, size: CGFloat, bank: CGFloat }
        var cons: [Con] = []
        for (i, c) in flies.enumerated() {
            let p = doiHinh(i, t)
            cons.append(Con(i: i, c: c, X: p.X, Y: p.Y, size: p.size, bank: p.bank))
            if calm { continue }
            let col = ManTai.COLS[c % 6]
            for j in 0..<10 {
                let fj = CGFloat(j)
                let age = (t * 1.62 + fj * 0.1 + CGFloat(i) * 0.37).truncatingRemainder(dividingBy: 1)
                let then = t - age * 0.58
                if then < 0 { continue }
                let pa = doiHinh(i, then)
                let px = pa.X - 34 * pa.size * sin(pa.bank) + sin(fj * 35) * age * 9
                let py = pa.Y + 36 * pa.size + age * (14 + 9 * cos(fj * 7))
                let power = pow(1 - age, 1.5), sz = 0.82 + 1.22 * power
                shine(g, px, py, sz * 4.5, col, 0.85 * power)
                if j % 3 == 0 { glint(g, px, py, sz * 1.3, "#fffae2", power) } else { oval(g, px, py, sz * 0.67, "#fff4cf", power) }
            }
        }
        UIGraphicsPushContext(g)
        g.interpolationQuality = .medium
        for o in cons.sorted(by: { $0.size < $1.size }) {
            let h = 100 * o.size, hMax = 100 * (o.i == 2 ? 1.8 : 0.97)
            let beat = calm ? 0.56 : 0.55 + 0.37 * sin((20.6 + CGFloat(o.i) * 0.73) * t + CGFloat(o.i) * 2)
            let ph = (t * 1.2 + (o.i == 2 ? 1.92 : CGFloat(o.i) * 1.71)).truncatingRemainder(dividingBy: 4.2)
            let glow = calm ? 0.5 : 0.5 + 0.5 * sin(2.86 * t + CGFloat(o.i))
            g.saveGState(); g.translateBy(x: o.X, y: o.Y); g.rotate(by: o.bank)
            shine(g, 0, 34 * o.size, (43 + glow * 8) * o.size, ManTai.COLS[o.c % 6], 0.65)
            if let wing = sprite("canh\(o.i)", canh, hMax * 1.22 * 0.5 * R, hMax * 1.22 * 0.34 * R) {
                let Wd = h * 1.22
                for sd: CGFloat in [-1, 1] {
                    g.saveGState(); g.translateBy(x: 0, y: -h * 0.03); g.scaleBy(x: sd, y: 1); g.rotate(by: -0.30 - 0.30 * beat)
                    wing.veO(g, CGRect(x: 0, y: -Wd * 0.17, width: Wd * 0.5, height: Wd * 0.34), .normal, 0.68)
                    g.restoreGState()
                }
            }
            let kk = "dd\(COL[o.c % COL.count])\(calm ? 1 : ph > 4 ? 3 : ph > 2.4 ? 0 : 1)"  // web: phase>4 chớp mắt
            if let im = sprite(kk + "\(o.i)", kit.img(kk), hMax * kit.ratio(kk) * R, hMax * R) {
                let w = h * kit.ratio(kk)
                im.veO(g, CGRect(x: -w * kit.anchorX(kk), y: -h / 2, width: w, height: h))
            }
            g.restoreGState()
        }
        UIGraphicsPopContext()
    }

    /** Ánh loé trên chữ: một chấm nhịp đều và 5 ánh lướt qua theo thứ tự. */
    private func veLoe(_ g: CGContext) {
        if calm { return }
        vaoKhung(g, loe)
        let grow = 1 - 0.055 * exp(-5 * t) * cos(9 * t)
        g.translateBy(x: 195, y: 181 + 1.7 * sin(3 * t)); g.scaleBy(x: grow, y: grow)
        gleam(g, 16.6, -45.6, 4 + 6 * pow(0.5 + 0.5 * cos(5 * t), 6))
        for (x, y, at): (CGFloat, CGFloat, CGFloat) in [(-135, -26, 0.19), (-50, -91, 0.42), (40, -89, 0.65), (134, -19, 0.79), (38, 69, 1.71)] {
            let q = (t - at) * 8
            gleam(g, x, y, 8 * exp(-q * q))
        }
    }

    /** Thanh tải: khung vàng, ruột kem cam, ngôi sao lắc ở đầu, vệt tia sau sao, chữ "Đang tải…". */
    private func veDongHo(_ g: CGContext) {
        vaoKhung(g, dongHo)
        let p = tienDo
        g.translateBy(x: 63, y: dhY)
        func tron(_ r: CGRect, _ rad: CGFloat) -> CGPath { CGPath(roundedRect: r, cornerWidth: rad, cornerHeight: rad, transform: nil) }
        g.saveGState(); g.setShadow(offset: CGSize(width: 0, height: 4 * R), blur: 8 * R, color: DuongTG.hx("#030718"))
        g.addPath(tron(CGRect(x: 0, y: 0, width: 264, height: 20), 10)); g.setFillColor(DuongTG.hx("#efb354")); g.fillPath()
        g.restoreGState()
        g.addPath(tron(CGRect(x: 1.55, y: 1.55, width: 260.9, height: 16.9), 8.45)); g.setFillColor(DuongTG.hx("#111c40")); g.fillPath()
        let w = 255 * p, x = 4.5 + w
        let ruot = CGRect(x: 4.5, y: 4.5, width: max(1, w), height: 11)
        g.saveGState(); g.setShadow(offset: .zero, blur: 12 * R, color: DuongTG.hx("#ffa44199"))
        g.beginTransparencyLayer(auxiliaryInfo: nil)
        g.addPath(tron(ruot, min(5.5, ruot.width / 2))); g.clip()
        let gr = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: ["#fffdd7", "#ffdc69", "#ff941e"].map { DuongTG.hx($0) } as CFArray, locations: [0, 0.35, 1])!
        g.drawLinearGradient(gr, start: CGPoint(x: 0, y: 4.5), end: CGPoint(x: 0, y: 15.5), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        g.endTransparencyLayer(); g.restoreGState()
        shine(g, x, 10, 26, "#ffc43d", 0.68)
        if let sao = saoAnh {
            g.saveGState(); g.translateBy(x: x, y: 10); g.rotate(by: calm ? 0 : 0.12 * sin(t * 7))
            let z = calm ? 16 : 16 + 1.2 * sin(t * 5.5) + 3.8 * sin(.pi * unit(0.86, 1, p))
            sao.veO(g, CGRect(x: -z, y: -z, width: 2 * z, height: 2 * z))
            g.restoreGState()
        }
        if !calm {
            gleam(g, x - 4, 5, 2 + 2 * sin(t * 11))
            for i in 0..<12 {
                let v = (t * 1.95 + CGFloat(i) * 0.376).truncatingRemainder(dividingBy: 1), dx = x - v * (26 + CGFloat(i) * 2)
                if dx > 0 { gleam(g, dx, 10 + (i % 2 == 1 ? 1 : -1) * (5 + v * 17), 2.65 * sin(v * .pi)) }
            }
        }
        let chu = Chu.T("dangtai") as NSString
        let f = UIFont.systemFont(ofSize: 17, weight: .black)
        let sz = chu.size(withAttributes: [.font: f])
        g.saveGState(); g.setShadow(offset: CGSize(width: 0, height: 3 * R), blur: 2 * R, color: DuongTG.hx("#32162f"))
        UIGraphicsPushContext(g)
        chu.draw(at: CGPoint(x: 132 - sz.width / 2, y: 54 - f.ascender), withAttributes: [.font: f, .foregroundColor: UIColor(hex: "#fff0c3")])
        UIGraphicsPopContext()
        g.restoreGState()
    }

    #if DEBUG
    /** Ghi số giây từ lúc tiến trình bắt đầu tới khung đầu của màn tải vào Documents/mo-app.txt (đo trên máy thật). */
    private func ghiMo() {
        var kp = kinfo_proc(), n = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        guard sysctl(&mib, 4, &kp, &n, nil, 0) == 0 else { return }
        let st = kp.kp_proc.p_un.__p_starttime
        let bd = Double(st.tv_sec) + Double(st.tv_usec) / 1e6
        let line = String(format: "%@ | khung đầu màn tải sau %.2f s kể từ lúc mở\n", ISO8601DateFormatter().string(from: Date()), Date().timeIntervalSince1970 - bd)
        if let d = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
            let u = d.appendingPathComponent("mo-app.txt")
            if let h = try? FileHandle(forWritingTo: u) { h.seekToEndOfFile(); h.write(line.data(using: .utf8)!); try? h.close() }
            else { try? line.write(to: u, atomically: true, encoding: .utf8) }
        }
        NSLog("MANTAI %@", line)
    }
    private func ghiDo(_ dur: CFTimeInterval) {
        daGhi = true
        let fps = Double(doN) / dur
        let line = String(format: "%@ | màn tải | %.1f khung/giây | khung chậm nhất %.1f ms\n", ISO8601DateFormatter().string(from: Date()), fps, doMax * 1000)
        if let d = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
            let u = d.appendingPathComponent("fps-tai.txt")
            if let h = try? FileHandle(forWritingTo: u) { h.seekToEndOfFile(); h.write(line.data(using: .utf8)!); try? h.close() }
            else { try? line.write(to: u, atomically: true, encoding: .utf8) }
        }
        NSLog("MANTAI %@", line)
    }
    #endif
}

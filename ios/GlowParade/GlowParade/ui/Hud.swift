// Thanh trên và thanh dưới của màn chơi (ui/Hud.kt của bản Android, base 6.1):
// trên: ← · Màn N · ? · loa; hàng đom đóm của từng đàn; thanh lượt có 3 ô sao. Dưới: Lùi lại · Gợi ý · Chơi lại (phím vuông vàng, số ở góc).
import UIKit

/** Phím vuông vàng hổ phách (bản 21/12 của anh Thiện): vùng chạm 48×48 (phím dưới 52), mặt phím vẽ bằng nét cỡ --face-size
 *  (34–42, theo bề ngang / chiều cao màn), bỏ viền chồng lớp: chỉ còn mặt vàng, gờ nâu 3 điểm và bóng mờ. Tắt thì mặt xám nâu, biểu tượng mờ. */
final class Phim: UIControl {
    let nen = MatPhim()
    let ico = UIImageView()
    let ic: String
    private let on: () -> Void
    let badge = Huy()
    private let vienMoi = CALayer()
    private var bat: Bool?
    /** Cỡ biểu tượng so với mặt phím: phím dưới .69, Gợi ý .71, loa .76 (ảnh kit có lề nên nhân thêm 1,11). */
    var tiLe: CGFloat = 0.69
    init(_ ic: String, desc: String, on: @escaping () -> Void) {
        self.ic = ic; self.on = on
        super.init(frame: .zero)
        ico.image = Ui.kit.img(ic)
        if ic == "xhint" { tiLe = 0.71 } else if ic.hasPrefix("xamo") { tiLe = 0.76 }
        nen.isUserInteractionEnabled = false; addSubview(nen)
        ico.contentMode = .scaleAspectFit; ico.isUserInteractionEnabled = false; addSubview(ico)
        vienMoi.borderColor = UIColor(hex: "#FFF4A8").cgColor; vienMoi.isHidden = true; layer.addSublayer(vienMoi)
        badge.isHidden = true; addSubview(badge)
        addTarget(self, action: #selector(bam), for: .touchUpInside)
        accessibilityLabel = desc; isAccessibilityElement = true; accessibilityTraits = .button
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func bam() { if isEnabled { on() } }
    func setIcon(_ k: String) { ico.image = Ui.kit.img(k) }
    /** --face-size: clamp(34, min(10.6% bề ngang, 5.4% chiều cao), 42). */
    static var matCo: CGFloat {
        let s = Dp.man
        return min(s.width * 0.106, s.height * 0.054).clamped(px(34), px(42))
    }
    /** Khung mặt phím (giữa vùng chạm). */
    var matKhung: CGRect {
        let f = min(Phim.matCo, bounds.width, bounds.height)
        return CGRect(x: (bounds.width - f) / 2, y: (bounds.height - f) / 2, width: f, height: f)
    }
    override func layoutSubviews() {
        super.layoutSubviews()
        let m = matKhung, lun = isHighlighted ? px(2) : 0
        let t = nen.transform; nen.transform = .identity; nen.frame = m.insetBy(dx: -MatPhim.LE, dy: -MatPhim.LE); nen.transform = t
        // ảnh biểu tượng của kit có lề trong suốt: khung ảnh = mặt × 1,11 thì phần hình bằng tiLe × mặt
        let w = m.width * 1.11 * tiLe / 0.69, h = w * 122 / 118
        let ti = ico.transform; ico.transform = .identity
        ico.frame = CGRect(x: m.midX - w / 2, y: m.midY - h / 2 + lun, width: w, height: h); ico.transform = ti
        // viền mời bấm (.prompt100 của bản 22/12): nét 2 #fff4a8 cách mặt phím 3
        vienMoi.frame = m.insetBy(dx: -px(5), dy: -px(5)); vienMoi.cornerRadius = m.width * 0.29 + px(4); vienMoi.borderWidth = px(2)
        // huy hiệu số: --badge = clamp(19, mặt × .52, 22); trên -.43 × badge, phải -.47 × badge (có giọt sương thì -17 / -12)
        let s = badge.sizeThatFits(.zero)
        let bx = badge.coGiotSuong ? m.maxX + px(17) - s.width : m.maxX + s.height * 0.47 - s.width
        let by = badge.coGiotSuong ? m.minY - px(12) : m.minY - s.height * 0.43
        badge.frame = CGRect(x: bx, y: by + lun, width: s.width, height: s.height)
    }
    override var isHighlighted: Bool { didSet { if isHighlighted != oldValue { nen.nhan = isHighlighted; setNeedsLayout() } } }
    /** Bật / tắt: tắt thì mặt phím xám nâu, chỉ biểu tượng mờ đi (opacity .65 + ảnh "…0" đã giảm màu). */
    func enable(_ v: Bool) {
        isEnabled = v
        if bat == v { return }
        bat = v
        nen.tat = !v
        ico.image = Ui.kit.img(v ? ic : ic + "0") ?? Ui.kit.img(ic)
        ico.alpha = v ? 1 : 0.65
        badge.tat = !v
    }
    /** Nhấp nháy mời bấm: phóng to nhẹ và quầng vàng toả ra. */
    var pulse = false {
        didSet {
            if pulse == oldValue { return }
            layer.removeAnimation(forKey: "nhay"); layer.removeAnimation(forKey: "quang")
            vienMoi.isHidden = !pulse; setNeedsLayout()
            if pulse {
                let a = CABasicAnimation(keyPath: "transform.scale"); a.fromValue = 1; a.toValue = 1.05; a.duration = 0.45; a.autoreverses = true; a.repeatCount = .infinity
                layer.add(a, forKey: "nhay")
                layer.shadowColor = UIColor(hex: "#FFC454").cgColor; layer.shadowOffset = .zero; layer.shadowRadius = dp(10)
                let q = CABasicAnimation(keyPath: "shadowOpacity"); q.fromValue = 0.35; q.toValue = 1; q.duration = 0.65; q.autoreverses = true; q.repeatCount = .infinity
                layer.add(q, forKey: "quang")
            } else { layer.shadowOpacity = 0 }
        }
    }
    /** Màn dạy, bước Lùi lại: bàn tay chạm vào phím (tapUndo100 của web, 1,1 s) và quầng vàng nhịp theo (undoGlow8). */
    var tayChi = false {
        didSet {
            if tayChi == oldValue { return }
            tayL?.removeFromSuperlayer(); tayL = nil
            layer.removeAnimation(forKey: "quangTay")
            if !tayChi { if !pulse { layer.shadowOpacity = 0 }; return }
            guard let img = Ui.kit.img("tay0") else { return }
            let h = dp(55), w = h * img.size.width / max(1, img.size.height)
            let t = CALayer(); t.contents = img.cgImage; t.contentsGravity = .resizeAspect
            t.bounds = CGRect(x: 0, y: 0, width: w, height: h); t.anchorPoint = CGPoint(x: 0.41, y: 0.01)
            t.position = CGPoint(x: bounds.width * 0.48, y: bounds.height * 0.49); t.zPosition = 5
            let goc = CATransform3DMakeRotation(-137 * .pi / 180, 0, 0, 1)
            let xa = CATransform3DConcat(goc, CATransform3DMakeTranslation(dp(7), -dp(9), 0)), an = CATransform3DScale(goc, 0.94, 0.94, 1)
            t.transform = xa
            layer.addSublayer(t); tayL = t
            if UIAccessibility.isReduceMotionEnabled { return }
            let a = CAKeyframeAnimation(keyPath: "transform")
            a.values = [xa, an, an, xa].map { NSValue(caTransform3D: $0) }; a.keyTimes = [0, 0.48, 0.63, 1]
            a.timingFunctions = Array(repeating: CAMediaTimingFunction(name: .easeInEaseOut), count: 3)
            a.duration = 1.1; a.repeatCount = .infinity
            t.add(a, forKey: "cham")
            layer.shadowColor = UIColor(hex: "#ffbe50").cgColor; layer.shadowOffset = .zero; layer.shadowRadius = dp(10)
            let q = CAKeyframeAnimation(keyPath: "shadowOpacity"); q.values = [0, 0.66, 0]; q.keyTimes = [0, 0.5, 1]
            q.timingFunctions = [CAMediaTimingFunction(name: .easeInEaseOut), CAMediaTimingFunction(name: .easeInEaseOut)]
            q.duration = 1.1; q.repeatCount = .infinity
            layer.add(q, forKey: "quangTay")
        }
    }
    private var tayL: CALayer?
    /** Lắc 2 giây mời bấm Gợi ý (lac của web): xoay ±12° nhỏ dần về 0, phóng 1,1 rồi thu dần về 1. */
    func lac() {
        let r: [CGFloat] = [0, -12, 12, -11, 11, -10, 10, -9, 9, -8, 8, -6, 6, -4, 4, 0], s: [CGFloat] = [1, 1.1, 1.1, 1.08, 1.08, 1.05, 1]
        let a = CAKeyframeAnimation(keyPath: "transform")
        a.values = r.enumerated().map { i, d in
            let k = s[min(s.count - 1, Int((CGFloat(i) * CGFloat(s.count - 1) / CGFloat(r.count - 1)).rounded()))]
            return NSValue(caTransform3D: CATransform3DScale(CATransform3DMakeRotation(d * .pi / 180, 0, 0, 1), k, k, 1))
        }
        a.duration = 2; a.calculationMode = .linear
        layer.add(a, forKey: "lac")
    }
    func dungLac() { layer.removeAnimation(forKey: "lac") }
    /** Rung nhẹ lặp lại: rung 0,7 giây rồi nghỉ 1,1 giây. */
    var rung = false {
        didSet {
            if rung == oldValue { return }
            layer.removeAnimation(forKey: "rung")
            if !rung { return }
            let r: [CGFloat] = [0, -10, 10, -9, 9, -7, 7, -4, 0, 0], n = r.count - 1
            let a = CAKeyframeAnimation(keyPath: "transform.rotation.z"); a.values = r.map { $0 * .pi / 180 }
            a.keyTimes = (0...n).map { NSNumber(value: $0 == n ? 1 : Double($0) / Double(n - 1) * 0.39) }
            a.duration = 1.8; a.repeatCount = .infinity; a.isRemovedOnCompletion = false; layer.add(a, forKey: "rung")
        }
    }
}

/** Mặt phím vàng vẽ bằng nét (.key8 của bản 21/12): mặt linear #ffd778 → #f9ac38 72% → #df751e + quầng #fff4b0 ở trên,
 *  bo .29 × cạnh, gờ nâu #863917 lệch 3 (nhấn: 1), bóng 0 5 8 #05081c55, ánh trong mép trên. Tắt: mặt #a99e87 → #897560, gờ #49362a lệch 2. */
final class MatPhim: UIView {
    var tat = false { didSet { if tat != oldValue { setNeedsDisplay() } } }
    var nhan = false { didSet { if nhan != oldValue { setNeedsDisplay() } } }
    /** Lề quanh mặt phím trong khung vẽ (chỗ cho gờ và bóng). */
    static var LE: CGFloat { px(12) }
    override init(frame: CGRect) { super.init(frame: frame); isOpaque = false; backgroundColor = .clear; contentMode = .redraw; clipsToBounds = false }
    required init?(coder: NSCoder) { fatalError() }
    override func draw(_ rect: CGRect) {
        // vẽ trong khung rộng hơn mặt phím để có chỗ cho gờ và bóng (layer không cắt)
        guard let g = UIGraphicsGetCurrentContext() else { return }
        let E = MatPhim.LE, f = bounds.width - 2 * E, r = f * 0.29, lun: CGFloat = nhan ? px(2) : 0
        let mat = CGRect(x: E, y: E + lun, width: f, height: f)
        let cs = CGColorSpaceCreateDeviceRGB()
        if tat {
            UIColor(hex: "#49362a").setFill(); UIBezierPath(roundedRect: mat.offsetBy(dx: 0, dy: px(nhan ? 1 : 2)), cornerRadius: r).fill()
        } else {
            // bóng mờ 0 5px 8px #05081c55 (nhấn thì bỏ) rồi gờ đáy 0 3px 1px (nhấn: 0 1px 1px)
            if !nhan {
                g.saveGState(); g.setShadow(offset: CGSize(width: 0, height: px(5)), blur: px(8), color: UIColor(hex: "#5505081c").cgColor)
                UIColor(hex: "#863917").setFill(); UIBezierPath(roundedRect: mat.offsetBy(dx: 0, dy: px(3)), cornerRadius: r).fill(); g.restoreGState()
            }
            g.saveGState(); g.setShadow(offset: .zero, blur: 1, color: UIColor(hex: "#863917").cgColor)
            UIColor(hex: "#863917").setFill(); UIBezierPath(roundedRect: mat.offsetBy(dx: 0, dy: px(nhan ? 1 : 3)), cornerRadius: r).fill(); g.restoreGState()
        }
        g.saveGState(); UIBezierPath(roundedRect: mat, cornerRadius: r).addClip()
        let mau = tat ? ["#a99e87", "#897560"] : ["#ffd778", "#f9ac38", "#df751e"]
        let gr = CGGradient(colorsSpace: cs, colors: mau.map { UIColor(hex: $0).cgColor } as CFArray, locations: tat ? [0, 1] : [0, 0.72, 1])!
        g.drawLinearGradient(gr, start: CGPoint(x: 0, y: mat.minY), end: CGPoint(x: 0, y: mat.maxY), options: [])
        if !tat {
            // radial-gradient(ellipse 62% 36% at 45% 5%, #fff4b0, transparent)
            g.saveGState(); g.translateBy(x: mat.minX + f * 0.45, y: mat.minY + f * 0.05); g.scaleBy(x: f * 0.62, y: f * 0.36)
            let q = CGGradient(colorsSpace: cs, colors: [UIColor(hex: "#fff4b0").cgColor, UIColor(hex: "#00fff4b0").cgColor] as CFArray, locations: [0, 1])!
            g.drawRadialGradient(q, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 1, options: []); g.restoreGState()
            // ánh trong: inset 0 3px 5px #fffde24d (nhấn: inset 0 3px 5px #24112038)
            let a = CGGradient(colorsSpace: cs, colors: [UIColor(hex: nhan ? "#38241120" : "#4dfffde2").cgColor, UIColor(hex: nhan ? "#00241120" : "#00fffde2").cgColor] as CFArray, locations: [0, 1])!
            g.drawLinearGradient(a, start: CGPoint(x: 0, y: mat.minY), end: CGPoint(x: 0, y: mat.minY + px(6)), options: [])
        }
        g.restoreGState()
    }
}

/** Huy hiệu số ở góc phím dưới (.hieu8 bản 21/12): cỡ clamp(19, mặt × .52, 22), viền đồng, lòng đặc #221a33 → #3c2431, chữ kem;
 *  hết (.toi) lòng #0e1530 chữ xanh xám; phím tắt thì xám đặc #45444a viền #aca89f chữ #f2f0eb. giot: có giọt sương trước số. */
final class Huy: UIView {
    private let lb = UILabel()
    private let gi = UIImageView()
    private let nenL = CAGradientLayer()
    private var coGiot = false
    var coGiotSuong: Bool { coGiot }
    private var sang = true
    /** Phím đang tắt: huy hiệu xám đặc. */
    var tat = false { didSet { if tat != oldValue { to() } } }
    private var co: CGFloat { (Phim.matCo * 0.52).clamped(px(19), px(22)) }
    override init(frame: CGRect) {
        super.init(frame: frame)
        lb.textAlignment = .center
        gi.image = Ui.kit.img("giot"); gi.contentMode = .scaleAspectFit
        layer.addSublayer(nenL)
        addSubview(gi); addSubview(lb)
        layer.borderWidth = px(1.5)
        isUserInteractionEnabled = false
    }
    required init?(coder: NSCoder) { fatalError() }
    func set(_ t: String, sang: Bool, giot: Bool) {
        lb.text = t; coGiot = giot; gi.isHidden = !giot; self.sang = sang
        lb.font = UIFont.systemFont(ofSize: (Phim.matCo * 0.31).clamped(px(11), px(12.5)), weight: .black)
        to()
        setNeedsLayout(); superview?.setNeedsLayout()
    }
    private func to() {
        CATransaction.begin(); CATransaction.setDisableActions(true)
        if tat {
            nenL.colors = [UIColor(hex: "#45444a").cgColor, UIColor(hex: "#45444a").cgColor]
            layer.borderColor = UIColor(hex: "#aca89f").cgColor; lb.textColor = UIColor(hex: "#f2f0eb")
            lb.layer.shadowOpacity = 0
        } else if sang {
            nenL.colors = [UIColor(hex: "#221a33").cgColor, UIColor(hex: "#3c2431").cgColor]
            layer.borderColor = UIColor(hex: "#d88a36").cgColor; lb.textColor = UIColor(hex: "#ffedc0")
            lb.layer.shadowColor = UIColor(hex: "#863917").cgColor; lb.layer.shadowOffset = CGSize(width: 0, height: 1.2); lb.layer.shadowRadius = 0; lb.layer.shadowOpacity = 1
        } else {
            nenL.colors = [UIColor(hex: "#0e1530").cgColor, UIColor(hex: "#0e1530").cgColor]
            layer.borderColor = UIColor(hex: "#96e2a84a").cgColor; lb.textColor = UIColor(hex: "#8e9ad0")
            lb.layer.shadowOpacity = 0
        }
        CATransaction.commit()
    }
    override func sizeThatFits(_ size: CGSize) -> CGSize {
        let w = (lb.text as NSString? ?? "").size(withAttributes: [.font: lb.font ?? UIFont.systemFont(ofSize: 12.5)]).width
        return CGSize(width: max(co, w + px(8 + 3 + (coGiot ? 13 : 0))), height: co)
    }
    override func layoutSubviews() {
        super.layoutSubviews()
        layer.cornerRadius = bounds.height / 2
        CATransaction.begin(); CATransaction.setDisableActions(true)
        nenL.frame = bounds; nenL.cornerRadius = bounds.height / 2
        CATransaction.commit()
        let g: CGFloat = coGiot ? px(12) : 0
        gi.frame = CGRect(x: px(5), y: (bounds.height - px(13)) / 2, width: px(11), height: px(13))
        lb.frame = CGRect(x: g, y: 0, width: bounds.width - g, height: bounds.height - 1)
    }
}

/** Thanh lượt: khung đồng bo góc; 3 ô đầu là sao, sau đó là các đốm tròn, hết dần từ phải sang trái: hết đốm rồi mới tới sao, như màn dạy.
 *  Số đốm = số chạm ít nhất của bản chơi, nên thắng ở đốm cuối là còn nguyên 3 sao; đi thừa thì mỗi lượt mất một sao. Ba sao luôn là 3 lượt cuối: tắt hết sao là thua.
 *  Sao mọc lên lần lượt khi vào màn, vệt sáng quét qua và lấp lánh mỗi 3,6 s, ô sắp dùng nhịp sáng (meterRise, meterSweep, meterTwinkle, meterFocus của web). */
final class Luot: UIView {
    var n = 0, c = 0, mat = 0, thang = false
    /** Số sao đang sáng (0..3). */
    var sao = 3
    /** Lượt đang bay mà không thắng thì thua: sao sáng ngoài cùng nhịp cho tới khi đàn dừng (spendingMove). */
    var sapTat = false
    /** Đang đứng chờ chạm tiếp (currentMove): ô sáng ngoài cùng nhịp và có gạch chân. */
    var cho = false
    /** Màn dạy (bản 21/12): 3 sao + một đốm cho mỗi lần chạm theo kịch bản; hết đốm từ phải sang trái. */
    var day = false
    /** Đổi màn (hoặc đổi số ô) thì sao mọc lại từ đầu. */
    var khoa = ""
    /** Số ô khi các đốm vừa mua / vừa được tặng đã hiện đủ: cỡ ô tính theo số này ngay từ đầu, để lúc đốm mới nảy ra thanh chỉ dài thêm chứ sao không co lại. */
    var cuoi = 0
    /** moiN đốm cuối hàng vừa được cộng lúc moiLuc: thanh nới ra trong 0,25 s, các đốm lần lượt nảy sáng 3 nhịp, cách nhau 0,18 s (Luot.moi của bản Android). */
    private var moiN = 0, moiLuc: CFTimeInterval = 0
    /** Tâm từng ô (toạ độ của thanh), để chấm lượt bay ra từ đúng ô. */
    private(set) var tamO: [CGPoint] = []
    private var khoaCu = "", sangTu: [CFTimeInterval] = [], tatTu: [CFTimeInterval] = []
    private var t0 = CACurrentMediaTime()
    private var link: CADisplayLink?
    override init(frame: CGRect) { super.init(frame: frame); isOpaque = false; backgroundColor = .clear; contentMode = .redraw; isUserInteractionEnabled = false }
    required init?(coder: NSCoder) { fatalError() }
    override func didMoveToWindow() {
        link?.invalidate(); link = nil
        if window != nil { let l = CADisplayLink(target: self, selector: #selector(tick)); l.preferredFramesPerSecond = 30; l.add(to: .main, forMode: .common); link = l }
    }
    @objc private func tick() { if n > 0 && !anDi { setNeedsDisplay() } }
    /** Chính nó hoặc một lớp cha đang ẩn (vd: cảnh thắng che thanh dưới) thì khỏi vẽ lại. */
    private var anDi: Bool { var v: UIView? = self; while let x = v { if x.isHidden || x.alpha < 0.01 { return true }; v = x.superview }; return false }

    /** cubic-bezier(x1, y1, x2, y2) của CSS: tìm u theo x bằng Newton rồi trả y. */
    static func bezier(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat, _ x: CGFloat) -> CGFloat {
        let x = max(0, min(1, x))
        func bx(_ u: CGFloat) -> CGFloat { 3 * (1 - u) * (1 - u) * u * x1 + 3 * (1 - u) * u * u * x2 + u * u * u }
        func by(_ u: CGFloat) -> CGFloat { 3 * (1 - u) * (1 - u) * u * y1 + 3 * (1 - u) * u * u * y2 + u * u * u }
        var u = x
        for _ in 0..<8 {
            let d = 3 * (1 - u) * (1 - u) * x1 + 6 * (1 - u) * u * (x2 - x1) + 3 * u * u * (1 - x2)
            if abs(d) < 1e-5 { break }
            u = max(0, min(1, u - (bx(u) - x) / d))
        }
        return by(u)
    }
    /** Giá trị của một keyframe CSS ở thời điểm u (0..1): mỗi khoảng giữa hai mốc có đường cong nhịp riêng. */
    private static func kf(_ u: CGFloat, _ moc: [(CGFloat, [CGFloat])], _ nhip: (CGFloat) -> CGFloat) -> [CGFloat] {
        if u <= moc[0].0 { return moc[0].1 }
        for i in 1..<moc.count where u <= moc[i].0 {
            let a = moc[i - 1], b = moc[i], v = nhip((u - a.0) / max(0.0001, b.0 - a.0))
            return zip(a.1, b.1).map { $0 + ($1 - $0) * v }
        }
        return moc[moc.count - 1].1
    }
    private static let RISE: [(CGFloat, [CGFloat])] = [(0, [0.62, 3, 0.28]), (0.56, [1.13, -1, 1]), (0.80, [0.97, 0, 1]), (1, [1, 0, 1])]
    private static let TWINKLE: [(CGFloat, [CGFloat])] = [(0.04, [0, 0.18, -16]), (0.10, [1, 1.12, 0]), (0.14, [0.8, 0.72, 12]), (0.20, [0, 0.18, -16])]
    /** Ngôi sao 4 cánh của meterTwinkle (clip-path polygon), cạnh 1, tâm ở gốc. */
    private static let LOE: CGPath = {
        let p = CGMutablePath(), q: [(CGFloat, CGFloat)] = [(50, 0), (59, 38), (100, 50), (59, 60), (50, 100), (40, 60), (0, 50), (40, 38)]
        p.addLines(between: q.map { CGPoint(x: $0.0 / 100 - 0.5, y: $0.1 / 100 - 0.5) }); p.closeSubpath(); return p
    }()
    private static let QUET = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: ["#00fffac8", "#00fffac8", "#76fffac8", "#ffffffee", "#76fffac8", "#00fffac8", "#00fffac8"].map { UIColor(hex: $0).cgColor } as CFArray, locations: [0, 0.40, 0.46, 0.50, 0.54, 0.60, 1])!

    override func draw(_ rect: CGRect) {
        guard n > 0, let g = UIGraphicsGetCurrentContext() else { return }
        let now = CACurrentMediaTime(), t = CGFloat(now - t0)
        let calm = UIAccessibility.isReduceMotionEnabled
        if khoa != khoaCu || sangTu.count > n || sangTu.isEmpty {
            khoaCu = khoa; moiN = 0; sangTu = Array(repeating: now, count: n); tatTu = Array(repeating: -9, count: n)
        } else if sangTu.count < n {
            moiN = n - sangTu.count; moiLuc = now
            sangTu += Array(repeating: now, count: moiN); tatTu += Array(repeating: -9, count: moiN)
        }
        let moi = CGFloat(now - moiLuc), dangMoi = moiN > 0 && moi < 0.18 * CGFloat(moiN) + 1.45
        let nong: CGFloat = dangMoi && !calm ? 1 - pow(1 - min(1, moi / 0.25), 3) : 1   // phần bề ngang của các đốm mới
        let nc = max(n, cuoi), compact = nc > 10, dense = nc > 6
        // bản 21/12: mọi số đo theo em, cỡ chữ = max(12, mặt phím / 3) (dense 12.8, compact 13.5) → thanh mảnh hơn, theo cỡ phím
        let F = max(px(compact ? 13.5 : dense ? 12.8 : 12), Phim.matCo / 3)
        let S = F * (compact ? 1.4375 : dense ? 1.6875 : 1.8125)
        let D = compact ? min(F * 0.6875, F * 10.125 / CGFloat(max(1, nc - 3))) : F * (dense ? 0.6875 : 0.8125)
        let dm = compact ? 0 : F * (dense ? 0.1875 : 0.28125)
        let gap = F * (compact ? 0.25 : dense ? 0.3125 : 0.4375)
        let padH = F * (compact ? 0.5 : dense ? 0.6875 : 0.8125), padV = F * 0.25, bd: CGFloat = px(1.5)
        let rB = F * 0.625   // bo góc thanh của da hổ phách
        var inner = -gap; for i in 0..<n { inner += ((i < 3 ? S : D + 2 * dm) + gap) * (i < n - moiN ? 1 : nong) }
        let W = inner + 2 * (padH + bd), H = S + 2 * (padV + bd)
        let k = min(1, (bounds.width - dp(14)) / W)
        g.saveGState()
        g.translateBy(x: bounds.midX, y: bounds.midY); g.scaleBy(x: k, y: k); g.translateBy(x: -bounds.midX, y: -bounds.midY)
        let L = (bounds.width - W) / 2, T = (bounds.height - H) / 2, cy = T + H / 2
        // bóng gờ nâu
        UIColor(hex: "#863917").setFill(); UIBezierPath(roundedRect: CGRect(x: L, y: T + px(2), width: W, height: H), cornerRadius: rB).fill()
        let dong = ["#ffefb5", "#d88a36", "#854222", "#eda84d"].map { UIColor(hex: $0).cgColor }
        let gd = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: dong as CFArray, locations: [0, 0.38, 0.74, 1])!
        g.saveGState(); UIBezierPath(roundedRect: CGRect(x: L, y: T, width: W, height: H), cornerRadius: rB).addClip()
        g.drawLinearGradient(gd, start: CGPoint(x: 0, y: T), end: CGPoint(x: 0, y: T + H), options: []); g.restoreGState()
        let inR = CGRect(x: L + bd, y: T + bd, width: W - 2 * bd, height: H - 2 * bd)
        g.saveGState(); UIBezierPath(roundedRect: inR, cornerRadius: rB - bd).addClip()
        let gk = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor(hex: "#e0191327").cgColor, UIColor(hex: "#ea3c2431").cgColor] as CFArray, locations: [0, 1])!
        g.drawLinearGradient(gk, start: CGPoint(x: 0, y: inR.minY), end: CGPoint(x: 0, y: inR.maxY), options: [])
        let gl = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor(hex: "#bf050116").cgColor, UIColor.clear.cgColor] as CFArray, locations: [0, 1])!
        g.drawLinearGradient(gl, start: CGPoint(x: 0, y: inR.minY), end: CGPoint(x: 0, y: inR.minY + F * 0.45), options: [])
        g.restoreGState()
        // hai hạt kim cương ở hai đầu: cạnh .5em, bo .125em, lòi ra .3125em
        let kc = F * 0.25
        for x in [L - F * 0.3125 + kc, L + W + F * 0.3125 - kc] {
            g.saveGState(); g.translateBy(x: x, y: cy); g.rotate(by: .pi / 4)
            let r = CGRect(x: -kc, y: -kc, width: 2 * kc, height: 2 * kc)
            UIColor(hex: "#63371c").setFill(); UIBezierPath(roundedRect: r.offsetBy(dx: 1, dy: 1), cornerRadius: F * 0.125).fill()
            g.saveGState(); UIBezierPath(roundedRect: r, cornerRadius: F * 0.125).addClip()
            g.drawLinearGradient(gd, start: CGPoint(x: 0, y: -kc), end: CGPoint(x: 0, y: kc), options: []); g.restoreGState()
            g.restoreGState()
        }
        var x = L + bd + padH
        var tam: [CGPoint] = []
        let gach = { (cx: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat) in
            g.saveGState(); g.setShadow(offset: .zero, blur: F * 0.25, color: UIColor(hex: "#ffaf38").cgColor)
            UIColor(hex: "#ffefb1").setFill(); UIBezierPath(roundedRect: CGRect(x: cx - w / 2, y: y, width: w, height: h), cornerRadius: h / 2).fill()
            g.restoreGState()
        }
        for i in 0..<n {
            let laSao = i < 3, w = laSao ? S : D + 2 * dm, no = i < n - moiN ? 1 : nong, cx = x + w * no / 2
            x += (w + gap) * no
            tam.append(CGPoint(x: bounds.midX + (cx - bounds.midX) * k, y: bounds.midY + (cy - bounds.midY) * k))
            let tieu = sapTat && !thang && laSao && i == sao - 1
            let on = i < (laSao ? sao : c)
            // ô kế tiếp có gạch chân: đốm ngoài cùng, hết đốm thì sao ngoài cùng (màn dạy: không bao giờ là sao, lessonSteps của bản 21/12)
            let chon = cho && !thang && on && (laSao ? c <= 3 && i == sao - 1 && !day : i == c - 1)
            if on && sangTu[i] < 0 { sangTu[i] = now }      // vừa sáng lại (lùi lại): mọc lại
            if !on && sangTu[i] >= 0 { sangTu[i] = -1; tatTu[i] = now }
            if laSao {
                let z = S * 0.9
                if !on { let b = SaoVe.anh(S, 0), h = z / 2 + SaoVe.le(S) * 0.9; b.draw(in: CGRect(x: cx - h, y: cy - h, width: 2 * h, height: 2 * h)) }
                // sao vừa tắt: mờ đi 0,18 s, thu về 0,65 trong 0,23 s
                let mo = on ? 1 : 1 - min(1, CGFloat(now - tatTu[i]) / 0.18)
                if mo <= 0.01 { continue }
                let rank = CGFloat(i), song = on ? CGFloat(now - sangTu[i]) : 9
                let rise = calm || !on ? [1, 0, 1] : Luot.kf((song - rank * 0.09) / 0.46, Luot.RISE) { Luot.bezier(0.26, 0.67, 0.42, 1, $0) }
                let thu: CGFloat = on ? 1 : 1 - 0.35 * pow(min(1, CGFloat(now - tatTu[i]) / 0.23), 2)
                let nhip = (chon || tieu) && on
                // quầng sau sao (star8:before); ô đang dùng thì nhịp 0,85 s (meterFocus)
                if on {
                    let f: CGFloat = nhip && !calm ? 0.5 - 0.5 * cos(.pi * t / 0.85) : nhip ? 1 : 0
                    let R = 0.773 * S * (nhip ? 0.95 + 0.28 * f : 1)
                    let gq = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor(hex: "#80ffdb53").cgColor, UIColor(hex: "#80ffdb53").cgColor, UIColor(hex: "#44ff940b").cgColor, UIColor.clear.cgColor] as CFArray, locations: [0, 0.17, 0.55, 1])!
                    g.saveGState(); g.setAlpha(nhip ? 0.64 + 0.36 * f : 1)
                    g.drawRadialGradient(gq, startCenter: CGPoint(x: cx, y: cy), startRadius: 0, endCenter: CGPoint(x: cx, y: cy), endRadius: R, options: [])
                    g.restoreGState()
                }
                g.saveGState()
                g.translateBy(x: cx, y: cy + dp(rise[1])); g.scaleBy(x: rise[0] * thu, y: rise[0] * thu); g.setAlpha(rise[2] * mo)
                // sao vẽ nét (The614.veSaoTinh của bản Android), bóng nâu 1dp + quầng vàng 3dp (đang chọn: 5dp, sáng hơn) đã vẽ sẵn vào ảnh
                let P = SaoVe.le(S)
                SaoVe.anh(S, nhip ? 2 : 1).draw(in: CGRect(x: -S / 2 - P, y: -S / 2 - P, width: S + 2 * P, height: S + 2 * P))
                g.saveGState(); g.addPath(SaoVe.hinh(S)); g.clip()
                // vệt sáng quét (meterSweep): 12% đầu của chu kỳ 3,6 s, bắt đầu sau 0,76 + 0,24 × hạng
                let pha = song - 0.76 - rank * 0.24
                if on && !calm && pha >= 0 {
                    let u = pha.truncatingRemainder(dividingBy: 3.6)
                    if u < 0.432 {
                        let bx = (-0.6 + 2.2 * u / 0.432) * S - S / 2, dx: CGFloat = 0.9135 * 1.665 * S, dy: CGFloat = 0.4067 * 1.665 * S
                        g.drawLinearGradient(Luot.QUET, start: CGPoint(x: bx - dx, y: -dy), end: CGPoint(x: bx + dx, y: dy), options: [])
                    }
                }
                g.restoreGState()
                // lấp lánh (meterTwinkle) ở góc trên phải sao
                if on && !calm && pha >= 0 {
                    let u = pha.truncatingRemainder(dividingBy: 3.6) / 3.6
                    if u > 0.04 && u < 0.20 {
                        let v = Luot.kf(u, Luot.TWINKLE) { Luot.bezier(0.42, 0, 0.58, 1, $0) }
                        g.saveGState(); g.translateBy(x: 0.265 * S, y: -0.275 * S); g.rotate(by: v[2] * .pi / 180); g.scaleBy(x: 0.41 * S * v[1], y: 0.41 * S * v[1])
                        g.setAlpha(v[0] * rise[2]); g.addPath(Luot.LOE); g.setFillColor(UIColor(hex: "#ffffec").cgColor); g.fillPath(); g.restoreGState()
                    }
                }
                g.restoreGState()
                if chon { gach(cx, cy + S / 2, F * 0.75, F * 0.125) }
            } else {
                let lost = !on && i >= n - mat
                var r = D / 2
                if dangMoi && i >= n - moiN && !calm {
                    let u = moi - 0.2 - 0.18 * CGFloat(i - (n - moiN))
                    if u < 0 { continue }
                    if u < 1.2 { r *= min(1, u / 0.12) * (1 + 0.45 * abs(sin(u * 7.85)) * (1 - u / 1.2)) }
                }
                if on {
                    let gq = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor(255, 214, 110, 200).cgColor, UIColor(255, 170, 40, 0).cgColor] as CFArray, locations: [0, 1])!
                    g.drawRadialGradient(gq, startCenter: CGPoint(x: cx, y: cy), startRadius: 0, endCenter: CGPoint(x: cx, y: cy), endRadius: r * 2.1, options: [])
                    UIColor(hex: "#FFE89A").setFill(); g.fillEllipse(in: CGRect(x: cx - r, y: cy - r, width: 2 * r, height: 2 * r))
                    UIColor(hex: "#FFFBE6").setFill(); g.fillEllipse(in: CGRect(x: cx - r * 0.45, y: cy - r * 0.55, width: r * 0.7, height: r * 0.7))
                } else {
                    (lost ? UIColor(hex: "#6B2E3A") : UIColor(hex: "#2A2240")).setFill(); g.fillEllipse(in: CGRect(x: cx - r, y: cy - r, width: 2 * r, height: 2 * r))
                    UIColor(hex: "#5A4A60").setStroke(); g.setLineWidth(dp(1)); g.strokeEllipse(in: CGRect(x: cx - r, y: cy - r, width: 2 * r, height: 2 * r))
                }
                if chon {
                    // lượt kế tiếp: viền mảnh cách 2 điểm và gạch chân (dot8.currentMove của web)
                    UIColor(hex: "#fffac8").setStroke(); g.setLineWidth(1)
                    let o = r + F * 0.125 + 0.5
                    g.strokeEllipse(in: CGRect(x: cx - o, y: cy - o, width: 2 * o, height: 2 * o))
                    gach(cx, cy + F * (dense ? 0.5625 : 0.625), F * 0.625, F * 0.1875)
                }
            }
        }
        tamO = tam
        g.restoreGState()
    }
}

/** Nhãn có lề trong (thông báo nổi). */
final class PadLabel: UILabel {
    var pad = UIEdgeInsets(top: dp(9), left: dp(18), bottom: dp(9), right: dp(18))
    override func drawText(in rect: CGRect) { super.drawText(in: rect.inset(by: pad)) }
    override var intrinsicContentSize: CGSize { let s = super.intrinsicContentSize; return CGSize(width: s.width + pad.left + pad.right, height: s.height + pad.top + pad.bottom) }
    override func sizeThatFits(_ size: CGSize) -> CGSize {
        let s = super.sizeThatFits(CGSize(width: size.width - pad.left - pad.right, height: size.height))
        return CGSize(width: s.width + pad.left + pad.right, height: s.height + pad.top + pad.bottom)
    }
}

/** Chữ khen khi một đàn về tới nhà (#praise8 của web): chữ kem viền tím nâu, bóng nâu cứng + bóng tối mờ + ánh vàng, hai ngôi sao bốn cánh hai bên, nền tối mờ hình bầu dục. */
final class KhenV: UIView {
    static var LE: CGFloat { px(10) }   // chừa chỗ cho bóng chữ
    var text = "" { didSet { setNeedsDisplay() } }
    var co: CGFloat = 20 { didSet { setNeedsDisplay() } }
    private var font: UIFont { UIFont.systemFont(ofSize: co, weight: .black) }
    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false; backgroundColor = .clear; isUserInteractionEnabled = false; contentMode = .redraw; isHidden = true
    }
    required init?(coder: NSCoder) { fatalError() }
    /** Cỡ khung (đã gồm lề cho bóng): rộng chữ + 2 × 26, cao 1,3 cỡ chữ. */
    func khung(_ t: String) -> CGSize {
        let w = ceil((t as NSString).size(withAttributes: [.font: font]).width)
        return CGSize(width: w + px(52) + 2 * KhenV.LE, height: ceil(co * 1.3) + 2 * KhenV.LE)
    }
    override func draw(_ rect: CGRect) {
        guard let g = UIGraphicsGetCurrentContext(), !text.isEmpty else { return }
        let b = bounds.insetBy(dx: KhenV.LE, dy: KhenV.LE)
        g.saveGState(); g.translateBy(x: b.midX, y: b.midY); g.scaleBy(x: b.width / 2, y: b.height / 2)
        let nen = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor(25, 21, 56, 119).cgColor, UIColor(25, 21, 56, 0).cgColor] as CFArray, locations: [0, 1])!
        g.drawRadialGradient(nen, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 1, options: [])
        g.restoreGState()
        let f = font, sz = (text as NSString).size(withAttributes: [.font: f])
        let o = CGPoint(x: b.midX - sz.width / 2, y: b.midY - sz.height / 2)
        let vien: [NSAttributedString.Key: Any] = [.font: f, .strokeColor: UIColor(83, 38, 58), .strokeWidth: 2.5 / co * 100]
        let ruot: [NSAttributedString.Key: Any] = [.font: f, .foregroundColor: UIColor(255, 243, 199)]
        for (dy, bl, c) in [(CGFloat(0), CGFloat(10), UIColor(255, 188, 70, 97)), (3, 5, UIColor(25, 12, 54, 189)), (2, 0, UIColor(117, 54, 23))] {
            g.saveGState(); g.setShadow(offset: CGSize(width: 0, height: dy), blur: bl, color: c.cgColor)
            g.beginTransparencyLayer(auxiliaryInfo: nil)
            (text as NSString).draw(at: o, withAttributes: vien); (text as NSString).draw(at: o, withAttributes: ruot)
            g.endTransparencyLayer(); g.restoreGState()
        }
        (text as NSString).draw(at: o, withAttributes: vien); (text as NSString).draw(at: o, withAttributes: ruot)
        // hai ngôi sao bốn cánh: rộng 0,56 em, cao 0,7 em, cách mép 5, cao 23% khung
        let sw = 0.56 * co, sh = 0.7 * co, sy = b.minY + 0.23 * b.height
        let sao = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor(255, 253, 228).cgColor, UIColor(255, 212, 100).cgColor, UIColor(255, 150, 56).cgColor] as CFArray, locations: [0, 0.68, 1])!
        for sx in [b.minX + px(5), b.maxX - px(5) - sw] {
            let p = CGMutablePath()
            let q: [(CGFloat, CGFloat)] = [(0.5, 0), (0.64, 0.36), (1, 0.5), (0.64, 0.64), (0.5, 1), (0.36, 0.64), (0, 0.5), (0.36, 0.36)]
            p.addLines(between: q.map { CGPoint(x: sx + $0.0 * sw, y: sy + $0.1 * sh) }); p.closeSubpath()
            g.saveGState(); g.addPath(p); g.clip()
            g.drawLinearGradient(sao, start: CGPoint(x: 0, y: sy), end: CGPoint(x: 0, y: sy + sh), options: [])
            g.restoreGState()
        }
    }
}

final class Hud {
    var onBack: () -> Void = {}
    var onHelp: () -> Void = {}
    var onSound: () -> Void = {}
    var onUndo: () -> Void = {}
    var onReset: () -> Void = {}
    var onHint: () -> Void = {}

    let top = TopBar()
    let bottom = BottomBar()
    let baoV = PadLabel()
    let khenV = KhenV()

    init() {
        top.back = Phim("xback", desc: Chu.T("a_vuon")) { [weak self] in self?.onBack() }
        top.help = Phim("xhelp", desc: Chu.T("a_luat")) { [weak self] in self?.onHelp() }
        top.snd = Phim("xamon", desc: Chu.T("a_tat")) { [weak self] in self?.onSound() }
        top.dung()
        bottom.undo = Phim("xundo", desc: Chu.T("lui")) { [weak self] in self?.onUndo() }
        bottom.hint = Phim("xhint", desc: Chu.T("goiy")) { [weak self] in self?.onHint() }
        bottom.reset = Phim("xreset", desc: Chu.T("lai")) { [weak self] in self?.onReset() }
        bottom.dung()
        baoV.font = UIFont.systemFont(ofSize: (Dp.man.width * 0.036).clamped(px(12), px(15)), weight: .black); baoV.textColor = Ui.PAPER_TEXT; baoV.textAlignment = .center; baoV.numberOfLines = 0
        baoV.backgroundColor = Hud.NEN_BAO; baoV.layer.cornerRadius = px(16); baoV.layer.masksToBounds = true
        baoV.alpha = 0; baoV.isHidden = true; baoV.isUserInteractionEnabled = false
    }

    private var tatId = 0
    /** Thông báo ngắn nổi trên sân, tự tắt sau s giây. */
    private static let NEN_BAO = UIColor(14, 21, 48, 240)
    func bao(_ text: String, _ s: Double = 2.6, kho: Bool = false, mau: UIColor = Ui.PAPER_TEXT) {
        tatId += 1; let id = tatId
        baoV.backgroundColor = kho ? UIColor(hex: "#FF9A62") : Hud.NEN_BAO; baoV.textColor = kho ? Ui.INK : mau
        baoV.text = text; baoV.isHidden = false
        baoV.superview?.bringSubviewToFront(baoV)
        baoV.superview?.setNeedsLayout(); baoV.superview?.layoutIfNeeded()
        baoV.transform = CGAffineTransform(translationX: 0, y: dp(8))
        UIView.animate(withDuration: 0.22) { self.baoV.alpha = 1; self.baoV.transform = .identity }
        after(s) { [weak self] in
            guard let self = self, self.tatId == id else { return }
            UIView.animate(withDuration: 0.25, animations: { self.baoV.alpha = 0 }) { _ in if self.tatId == id { self.baoV.isHidden = true } }
        }
    }
    func tatBaoNgay() { tatId += 1; baoV.alpha = 0; baoV.isHidden = true }

    private var khenId = 0
    /** Chữ khen bay lên 1,12 s (praiseHome8 của web; lúc thắng 1,02 s theo bản 21/12). theo: nối tiếp chữ vừa hiện thì bắt đầu gần chỗ cũ. y: mép trên chữ. */
    func khen(_ text: String, theo: Bool, giua: CGFloat, y: CGFloat, rong: CGFloat, dai: Double = 1.12) {
        khenId += 1; let id = khenId
        let v = khenV
        let noi = theo && !v.isHidden
        v.layer.removeAllAnimations()
        v.text = text
        v.co = px(20)
        var s = v.khung(text)
        if s.width - 2 * KhenV.LE > rong - 18 { v.co = floor(v.co * (rong - px(68)) / (s.width - 2 * KhenV.LE - px(52))); s = v.khung(text) }
        v.transform = .identity
        v.frame = CGRect(x: giua - s.width / 2, y: y - KhenV.LE, width: s.width, height: s.height)
        v.isHidden = false; v.superview?.bringSubviewToFront(v)
        let tf: (CGFloat, CGFloat) -> CATransform3D = { ty, k in CATransform3DScale(CATransform3DMakeTranslation(0, ty, 0), k, k, 1) }
        let op = CAKeyframeAnimation(keyPath: "opacity"); op.values = [noi ? 0.76 : 0, 1, 1, 0]
        let tr = CAKeyframeAnimation(keyPath: "transform"); tr.values = [tf(noi ? 1 : 8, 0.978), tf(0, 1), tf(-1, 1), tf(-5, 0.996)].map { NSValue(caTransform3D: $0) }
        let nhip = [CAMediaTimingFunction(controlPoints: 0.2, 0.56, 0.28, 1), CAMediaTimingFunction(name: .easeInEaseOut), CAMediaTimingFunction(name: .easeIn)]
        for a in [op, tr] { a.keyTimes = [0, 0.28, 0.74, 1]; a.timingFunctions = nhip }
        let gr = CAAnimationGroup(); gr.animations = [op, tr]; gr.duration = dai
        v.layer.opacity = 0
        #if DEBUG
        let dk = UserDefaults.standard.double(forKey: "dungKhen")
        if dk > 0 { gr.beginTime = 0.0001; v.layer.speed = 0; v.layer.timeOffset = dk; v.layer.add(gr, forKey: "khen"); return }   // -dungKhen s: đứng hình chữ khen ở giây s để chụp
        #endif
        v.layer.add(gr, forKey: "khen")
        DispatchQueue.main.asyncAfter(deadline: .now() + dai) { [weak self] in if self?.khenId == id { v.isHidden = true } }
    }
    func tatKhen() { khenId += 1; khenV.layer.removeAllAnimations(); khenV.isHidden = true }

    func say(_ text: String?, warn: Bool) {
        guard let t = text, !t.isEmpty else { return }
        bao(t, 2.6, mau: warn ? UIColor(hex: "#FFB9A8") : Ui.PAPER_TEXT)
    }

    func setSound(_ on: Bool) { top.snd.setIcon(on ? "xamon" : "xamoff"); top.snd.accessibilityLabel = Chu.T(on ? "a_tat" : "a_bat") }

    func refreshTexts() {
        bottom.undo.accessibilityLabel = Chu.T("lui"); bottom.reset.accessibilityLabel = Chu.T("lai"); bottom.hint.accessibilityLabel = Chu.T("goiy")
        top.help.accessibilityLabel = Chu.T("a_luat")
    }

    private var lacGY = 0
    /** Số màn dạy luật (chấm tiến độ ở thanh dưới). */
    static let SO_DAY = 5
    /** Số lần chạm theo kịch bản của từng màn dạy (cham +1, lui −1 như lessonSteps của web), khớp GameView.DAY. */
    static let BUOC_DAY = [1, 2, 2, 3, 3]
    static func buocDay(_ li: Int) -> Int { BUOC_DAY[safe: li] ?? 0 }
    /** Vẽ lại theo ván đang chơi. chuaVuon: chưa ra khu vườn lần nào. */
    func update(_ g: GameView, chuaVuon: Bool, progress: Progress) {
        top.lvName.text = Chu.T("man", ["n": g.li + 1])
        if top.back.isHidden != (chuaVuon && g.li < 5) { top.back.isHidden = chuaVuon && g.li < 5; top.setNeedsLayout() }
        top.help.isHidden = chuaVuon && g.li == 0   // F30: Màn 1 lần đầu ẩn ?
        top.back.accessibilityLabel = Chu.T(chuaVuon ? "a_mantruoc" : "a_vuon")
        top.setChips(g.danMau(), day: g.isTutorial)
        let day = g.isTutorial
        let n = g.han
        // bản 21/12: màn dạy cũng có thanh sao — 3 sao + một đốm cho mỗi lần chạm theo kịch bản (lessonSteps), hết dần từ phải sang trái
        top.luot.isHidden = !(n > 0 || day)
        top.luot.day = day
        if day {
            let tong = 3 + Hud.buocDay(g.li), dung = max(0, min(tong - 3, g.taps))
            top.luot.thang = g.winning; top.luot.n = tong; top.luot.cuoi = tong; top.luot.sao = 3; top.luot.sapTat = false; top.luot.mat = 0
            top.luot.cho = !g.winning && !g.over
            top.luot.khoa = "\(g.loadId)|\(tong)"
            top.luot.c = g.winning ? 3 : tong - dung
            top.luot.accessibilityLabel = Chu.T("day_luot", ["a": dung, "b": tong - 3])
            top.luot.setNeedsDisplay()
        } else if n > 0 {
            let con = max(0, min(n, g.sparks))
            top.luot.thang = g.winning; top.luot.n = 3 + g.domTong - g.domAn; top.luot.cuoi = 3 + g.domTong; top.luot.sao = g.saoHien(); top.luot.sapTat = g.saoSapTat; top.luot.cho = g.luotCho; top.luot.khoa = "\(g.loadId)|\(n)"
            top.luot.c = 3 + g.domHien - g.domAn; top.luot.mat = g.lostTaps
            top.luot.accessibilityLabel = g.winning ? Chu.T("a_sao", ["n": top.luot.sao]) : Chu.T("a_con", ["a": con, "b": n])
            top.luot.setNeedsDisplay()
        }
        // từ Level 2: Lùi lại, Gợi ý, Chơi lại hiện sẵn (mờ khi chưa dùng được); chỉ Level 1 còn hàng chấm
        let day1 = day && g.li == 0
        bottom.day = day1
        // 5 chấm, mỗi màn dạy một chấm: màn đang chơi vàng (thắng rồi thì xanh), màn đã có sao xanh, còn lại viền tối
        if day { bottom.dots.dots = (0..<Hud.SO_DAY).map { $0 == g.li ? (g.winning ? 0 : 1) : progress.stars($0) > 0 ? 0 : 2 } }
        let b = bottom
        b.undo.pulse = g.undoPulse(); b.reset.pulse = g.resetPulse(); let nhac = g.hintPulse(), rung = nhac && g.bietGoiY && !UIAccessibility.isReduceMotionEnabled   // đã biết nút Gợi ý: vừa nhấp nháy vừa rung, không hiện lời (user 27/12); Giảm chuyển động: chỉ nhấp nháy
        b.hint.pulse = nhac; b.hint.rung = rung
        if g.lacGY != lacGY {
            lacGY = g.lacGY
            // không lắc khi Reduce Motion, màn dạy, nút đang tắt, hoặc hết gợi ý mà không đủ sương đổi
            let gc0 = g.goiCon, het = gc0 >= 0 && gc0 < 1 && progress.suong < Progress.GIA_GY
            if g.lacGY > 0 && !day && !g.dangChi && g.canHint() && !het && !g.winning && !g.over && !UIAccessibility.isReduceMotionEnabled { b.hint.lac() }
        }
        // §2.5: đang lắc mà thắng / hết ván / vào màn dạy thì dừng lắc ngay (dungLac của web)
        if g.winning || g.over || day || g.dangChi { b.hint.dungLac() }
        b.undo.enable(g.canUndo()); b.hint.enable(g.canHint())
        // Level 1: không có Chơi lại, phím chưa dùng được thì ẩn hẳn
        b.undo.isHidden = day1 && !b.undo.isEnabled; b.hint.isHidden = day1 && !b.hint.isEnabled; b.reset.isHidden = day1
        b.dots.isHidden = !day1 || b.hint.isEnabled   // [data-k8=hint]:enabled ~ #bai{display:none}
        b.reset.enable(!day1 && g.taps > 0 && !(day && g.winning))
        b.undo.tayChi = g.dayTayLui
        let gc = g.goiCon
        if !day && gc >= 0 {
            let ban = gc < 1 && progress.suong >= Progress.GIA_GY
            let het = gc < 1 && !ban
            b.hint.badge.isHidden = false
            b.hint.badge.set(ban ? "\(Progress.GIA_GY)" : "\(gc)", sang: !het, giot: ban)
            if het && b.hint.isEnabled { b.hint.ico.alpha = 0.55 }
        } else { b.hint.badge.isHidden = true }
        if !day && g.undoLeft >= 0 {
            b.undo.badge.isHidden = false; b.undo.badge.set("\(g.undoLeft)", sang: g.undoLeft > 0, giot: false)
        } else { b.undo.badge.isHidden = true }
        b.setNeedsLayout()
    }
}

/** Thanh trên: hàng 1 (← · Màn N · ? · loa), hàng đom đóm, thanh lượt. Cao 152 dp. */
final class TopBar: UIView {
    var back: Phim!, help: Phim!, snd: Phim!
    /** Chấm đỏ ở nút "?" khi có thẻ luật chưa xem. */
    private let cham = UIView()
    func chamDo(_ on: Bool) {
        if cham.superview !== help, let h = help {
            cham.backgroundColor = UIColor(hex: "#FF5F6B"); cham.layer.cornerRadius = dp(6.5)
            cham.layer.borderWidth = dp(2); cham.layer.borderColor = UIColor(hex: "#1B2447").cgColor
            cham.isUserInteractionEnabled = false; h.addSubview(cham)
            cham.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([cham.widthAnchor.constraint(equalToConstant: dp(13)), cham.heightAnchor.constraint(equalToConstant: dp(13)),
                                         cham.topAnchor.constraint(equalTo: h.topAnchor, constant: -dp(3)), cham.trailingAnchor.constraint(equalTo: h.trailingAnchor, constant: dp(3))])
        }
        cham.isHidden = !on
    }
    let lvName = UILabel()
    let chips = UIView()
    let luot = Luot()
    private var chipKey = ""
    private var chipViews: [(UIImageView, UIImageView, Bool)] = []
    /** Quầng màu đàn sau ô đom đóm đã về nhà (slot8.home8:before của web). */
    private var chipGlow: [CAGradientLayer] = []

    /** .gp.cap của web: lề trên 9 (màn thấp 6) + phím 48 + hàng đàn 43 (31) + thanh sao 48. */
    static var cao: CGFloat { Dp.man.height <= 740 ? 133 : px(148) }
    /** --extra-air: trời rộng thì hàng đàn hạ nửa khoảng này, thanh sao hạ cả khoảng. */
    var gian: CGFloat = 0 { didSet { if gian != oldValue { setNeedsLayout() } } }

    /** Bề ngang bị lỗ camera chiếm ở hai mép (iPhone Duo gập); máy khác là 0. */
    var le: (trai: CGFloat, phai: CGFloat) = (0, 0) { didSet { if le != oldValue { setNeedsLayout() } } }

    func dung() {
        lvName.font = UIFont.systemFont(ofSize: dp(25), weight: .black); lvName.textColor = UIColor(255, 240, 203); lvName.textAlignment = .center
        lvName.layer.shadowColor = UIColor(56, 33, 56).cgColor; lvName.layer.shadowOffset = CGSize(width: 0, height: dp(3)); lvName.layer.shadowRadius = 0; lvName.layer.shadowOpacity = 1
        for v in [back!, lvName, help!, snd!, chips, luot] as [UIView] { addSubview(v) }
    }

    func setChips(_ ds: [(Int, Bool)], day: Bool = false) {
        let key = (day ? "d" : "") + ds.enumerated().map { "\($0.offset).\($0.element.0)" }.joined(separator: ",")
        if key != chipKey {
            chipKey = key
            chips.subviews.forEach { $0.removeFromSuperview() }
            chipGlow.forEach { $0.removeFromSuperlayer() }
            chipGlow = ds.map { (c, _) in
                let q = CAGradientLayer(); q.type = .radial
                let m = UIColor(cgColor: DuongTG.hx(["#ff4b4f", "#66ed91", "#42b8ff", "#ffdc45", "#ff902c", "#c87aff"][c]))
                q.colors = [m.cgColor, m.withAlphaComponent(0).cgColor, m.withAlphaComponent(0).cgColor]; q.locations = [0, 0.68, 1]
                q.startPoint = CGPoint(x: 0.5, y: 0.5); q.endPoint = CGPoint(x: 1, y: 1); q.opacity = 0
                chips.layer.addSublayer(q); return q
            }
            chipViews = ds.map { (c, _) in
                let a = UIImageView(image: Ui.kit.img("ff\(COL[c])" + (day ? "m" : "n"))), b = UIImageView(image: Ui.kit.img("ff\(COL[c])"))
                a.contentMode = .scaleAspectFit; b.contentMode = .scaleAspectFit; b.alpha = 0
                b.layer.shadowColor = UIColor(hex: "#120726").cgColor; b.layer.shadowOffset = CGSize(width: 0, height: dp(1)); b.layer.shadowRadius = dp(1); b.layer.shadowOpacity = 1
                chips.addSubview(a); chips.addSubview(b)
                return (a, b, false)
            }
            setNeedsLayout()
        }
        for (i, d) in ds.enumerated() where i < chipViews.count {
            let (a, b, was) = chipViews[i]
            if d.1 != was {
                chipViews[i].2 = d.1
                UIView.animate(withDuration: 0.28) { a.alpha = d.1 ? 0 : 1; b.alpha = d.1 ? 1 : 0 }
                if i < chipGlow.count { chipGlow[i].opacity = d.1 ? 0.65 : 0 }
                if d.1 && !UIAccessibility.isReduceMotionEnabled {   // đàn vừa về nhà: ô nảy lên (return8 của web, 0,46 s)
                    let tf: (CGFloat, CGFloat) -> NSValue = { ty, k in NSValue(caTransform3D: CATransform3DScale(CATransform3DMakeTranslation(0, dp(ty), 0), k, k, 1)) }
                    let an = CAKeyframeAnimation(keyPath: "transform")
                    an.values = [tf(4, 0.78), tf(-2, 1.13), tf(0, 1)]; an.keyTimes = [0, 0.58, 1]
                    an.timingFunctions = [CAMediaTimingFunction(name: .easeOut), CAMediaTimingFunction(name: .easeOut)]; an.duration = 0.46
                    for v in [a, b] { v.layer.add(an, forKey: "ve") }
                }
            }
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        // bản 21/12: vùng chạm 48×48, mặt phím nhỏ lại theo --face-size; lề ngang --hud-inset 16 (màn ≤ 350: 10), trên --nav-top 9 (màn thấp ≤ 740: 6)
        let W = bounds.width, p: CGFloat = W <= 350 ? 10 : px(16), y1: CGFloat = Dp.man.height <= 740 ? 6 : px(9)
        let o: CGFloat = px(48), khe = (0.05 * W - 16).clamped(0, px(5))
        back.frame = CGRect(x: le.trai + p, y: y1, width: o, height: o)
        snd.frame = CGRect(x: W - le.phai - p - o, y: y1, width: o, height: o)
        // bên phải mất chỗ vì lỗ camera thì nút Luật sang bên trái, để tên level vẫn đứng giữa
        let sangTrai = le.phai > 0
        help.frame = CGRect(x: sangTrai ? (back.isHidden ? back.frame.minX : back.frame.maxX + khe) : snd.frame.minX - khe - o, y: y1, width: o, height: o)
        lvName.font = UIFont.systemFont(ofSize: (0.09 * W - 8).clamped(17, px(25)), weight: .black)
        let ben = max(sangTrai ? help.frame.maxX : back.frame.maxX, W - (sangTrai ? snd : help).frame.minX) + 4
        lvName.frame = CGRect(x: ben, y: y1, width: max(0, W - 2 * ben), height: o)
        // .slot8: ô 46×41, ảnh 47, cách nhau 2 (màn thấp ≤ 740: ô 41×35, ảnh 41)
        let thap = Dp.man.height <= 740, n = chipViews.count, co: CGFloat = thap ? 35 : px(41), sz: CGFloat = thap ? 41 : px(47)
        chips.frame = CGRect(x: p, y: y1 + o + (thap ? -4 : px(2)) + gian / 2, width: W - 2 * p, height: co)
        let slot = min(thap ? 41 : px(46), (W - px(55)) / CGFloat(max(1, n))) + px(2)
        var x = (chips.bounds.width - slot * CGFloat(n)) / 2
        CATransaction.begin(); CATransaction.setDisableActions(true)
        for (i, (a, b, _)) in chipViews.enumerated() {
            let r = CGRect(x: x + (slot - sz) / 2, y: (co - sz) / 2, width: sz, height: sz)
            let t = b.transform; b.transform = .identity
            a.frame = r; b.frame = r; b.transform = t
            if i < chipGlow.count { chipGlow[i].frame = CGRect(x: r.minX - 0.053 * sz, y: r.minY + 0.149 * sz, width: 1.106 * sz, height: 0.936 * sz) }
            x += slot
        }
        CATransaction.commit()
        let cl = px(48); luot.frame = CGRect(x: p, y: TopBar.cao - cl + gian, width: W - 2 * p, height: cl)
    }
}

/** Thanh dưới: 3 phím vàng gom giữa, rộng tối đa 252: Lùi lại – Gợi ý – Chơi lại; mỗi ô chạm 84×52 (màn thấp ≤ 740: cao 48).
 *  Màn dạy (bản 21/12, .study8.day .tools8): lưới 1fr auto 1fr rộng tối đa 360, phím 52×52; ô giữa là Gợi ý hoặc 5 chấm tiến độ dạy. */
final class BottomBar: UIView {
    var undo: Phim!, hint: Phim!, reset: Phim!
    var day = false { didSet { if day != oldValue { dots.isHidden = !day; setNeedsLayout() } } }
    /** 5 chấm tiến độ dạy, nằm cùng ô với Gợi ý (ẩn khi Gợi ý bấm được). */
    let dots = ChamDay()
    /** .gp.dock của web: lề trên 5 + phím 52 + lề dưới 12 (màn thấp 2 + 48 + 9). */
    static var cao: CGFloat { Dp.man.height <= 740 ? 59 : px(69) }
    func dung() { for v in [undo!, hint!, reset!] { addSubview(v) }; dots.isHidden = true; addSubview(dots) }
    override func layoutSubviews() {
        super.layoutSubviews()
        let W = bounds.width, inset: CGFloat = W <= 350 ? 10 : px(16)
        let h: CGFloat = Dp.man.height <= 740 ? 48 : px(52), y: CGFloat = Dp.man.height <= 740 ? 2 : px(5)
        func dat(_ v: UIView, _ cx: CGFloat, _ w: CGFloat) {
            let t = v.transform; v.transform = .identity
            v.frame = CGRect(x: cx - w / 2, y: y, width: w, height: h); v.transform = t
        }
        if day {
            let w = min(px(360), W - 2 * inset), x0 = (W - w) / 2
            let dw = dots.rong, giua = max(px(52), dw), ben = (w - giua) / 2
            dat(undo, x0 + ben / 2, px(52)); dat(hint, W / 2, px(52)); dat(reset, x0 + w - ben / 2, px(52))
            dots.frame = CGRect(x: (W - dw) / 2, y: y + (h - dp(44)) / 2, width: dw, height: dp(44))
            return
        }
        let w = min(px(252), W - 2 * inset), x0 = (W - w) / 2, slot = w / 3
        for (i, v) in [undo!, hint!, reset!].enumerated() { dat(v, x0 + slot * (CGFloat(i) + 0.5), slot) }
    }
}

/** Hàng 5 chấm tiến độ dạy (#bai của bản 21/12), mỗi màn dạy một chấm, cỡ --page-dot = clamp(11, 3.9% bề ngang, 17), cách 1,24 chấm:
 *  chưa tới thu .76, lòng #202941 viền trong #7583a0; xong #7fd08a; đang học phóng 1.32, lòng #ffe38b → #ffcf5f, quầng vàng. */
final class ChamDay: UIView {
    var dots: [Int] = [] { didSet { if dots != oldValue { setNeedsDisplay() } } }
    private var pd: CGFloat { (Dp.man.width * 0.039).clamped(px(11), px(17)) }
    /** Bề ngang hàng chấm (thêm lề cho quầng của chấm đang học). */
    var rong: CGFloat { let n = CGFloat(max(1, dots.count)); return n * pd + (n - 1) * pd * 1.24 + 2 * ChamDay.LE }
    private static var LE: CGFloat { px(18) }
    override init(frame: CGRect) { super.init(frame: frame); isOpaque = false; backgroundColor = .clear; isUserInteractionEnabled = false; contentMode = .redraw }
    required init?(coder: NSCoder) { fatalError() }
    override func draw(_ rect: CGRect) {
        guard let g = UIGraphicsGetCurrentContext() else { return }
        let y = bounds.height / 2, d = pd, cs = CGColorSpaceCreateDeviceRGB()
        for (i, st) in dots.enumerated() {
            let x = ChamDay.LE + d / 2 + CGFloat(i) * d * 2.24
            switch st {
            case 1:
                let r = d * 1.32 / 2
                // box-shadow 0 0 4px 1px #ffb52d, 0 0 5px 7px #ffbc43eb, 0 0 12px 7px #ffac3080
                let R = min(r + px(7 + 8), y, ChamDay.LE + d / 2)   // không vượt khung, nếu không quầng bị cắt thành ô vuông
                let q = CGGradient(colorsSpace: cs, colors: ["#ebffbc43", "#ebffbc43", "#80ffac30", "#00ffac30"].map { UIColor(hex: $0).cgColor } as CFArray,
                                   locations: [0, min(1, (r + px(4.5)) / R), min(1, (r + px(9)) / R), 1])!   // hàng chấm thấp (iPhone SE): R nhỏ hơn r + 9, mốc quá 1 thì CGGradient trả nil và app văng
                g.drawRadialGradient(q, startCenter: CGPoint(x: x, y: y), startRadius: 0, endCenter: CGPoint(x: x, y: y), endRadius: R, options: [])
                let m = CGGradient(colorsSpace: cs, colors: [UIColor(hex: "#ffe38b").cgColor, UIColor(hex: "#ffcf5f").cgColor] as CFArray, locations: [0, 1])!
                g.saveGState(); g.addEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)); g.clip()
                g.drawRadialGradient(m, startCenter: CGPoint(x: x, y: y), startRadius: 0, endCenter: CGPoint(x: x, y: y), endRadius: r, options: [])
                g.restoreGState()
            case 0:
                let r = d / 2, o = CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)
                g.saveGState(); g.setShadow(offset: CGSize(width: 0, height: 1), blur: 3, color: UIColor(hex: "#66101046").cgColor)
                UIColor(hex: "#7fd08a").setFill(); g.fillEllipse(in: o); g.restoreGState()
                // inset 0 1px 2px #d9ffdf80: ánh sáng mép trên
                g.saveGState(); g.addEllipse(in: o); g.clip()
                let a = CGGradient(colorsSpace: cs, colors: [UIColor(hex: "#80d9ffdf").cgColor, UIColor(hex: "#00d9ffdf").cgColor] as CFArray, locations: [0, 1])!
                g.drawLinearGradient(a, start: CGPoint(x: 0, y: o.minY), end: CGPoint(x: 0, y: o.minY + 3), options: []); g.restoreGState()
            default:
                let r = d * 0.76 / 2, o = CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)
                UIColor(hex: "#202941").setFill(); g.fillEllipse(in: o)
                g.saveGState(); g.addEllipse(in: o); g.clip()
                let a = CGGradient(colorsSpace: cs, colors: [UIColor(hex: "#990a1327").cgColor, UIColor(hex: "#000a1327").cgColor] as CFArray, locations: [0, 1])!
                g.drawLinearGradient(a, start: CGPoint(x: 0, y: o.minY), end: CGPoint(x: 0, y: o.minY + 5), options: []); g.restoreGState()
                UIColor(hex: "#7583a0").setStroke(); g.setLineWidth(px(1.5)); g.strokeEllipse(in: o.insetBy(dx: px(0.75), dy: px(0.75)))
            }
        }
        accessibilityLabel = "\(dots.firstIndex(of: 1).map { $0 + 1 } ?? dots.count)/\(dots.count)"
    }
}

/** Sao thưởng vẽ nét (The614.veSaoTinh + Hud.saoBm của bản Android, viewBox -3 0 106 105): nét sắc ở mọi cỡ,
 *  thay ảnh isao 122 px phóng to. Ảnh vẽ sẵn theo cỡ ô: 0 rỗng, 1 sáng (bóng nâu 1dp + quầng 3dp), 2 sáng đang chọn (quầng 5dp, sáng hơn). */
enum SaoVe {
    private static let SAO = "M44 9 Q50 -2 56 9 L67 30 Q68 32 71 32 L92 35 Q104 37 95 46 L79 62 Q77 64 78 67 L81.5 88 Q83 99 73 94 L53 84 Q50 82.5 47 84 L27 94 Q17 99 18.5 88 L22 67 Q23 64 21 62 L5 46 Q-4 37 8 35 L29 32 Q32 32 33 30Z"
    private static var nho = [String: UIImage]()
    /** Lề quanh sao trong ảnh (chỗ cho bóng và quầng). */
    static func le(_ S: CGFloat) -> CGFloat { dp(6) }
    /** Hình sao cỡ S, tâm ở gốc (để cắt vệt sáng quét). */
    static func hinh(_ S: CGFloat) -> CGPath {
        let k = S / 106
        var t = CGAffineTransform(translationX: -S / 2 + 3 * k, y: -S / 2 + (S - 105 * k) / 2).scaledBy(x: k, y: k)
        return CaiDat.duong(SAO).copy(using: &t) ?? CaiDat.duong(SAO)
    }
    static func anh(_ S: CGFloat, _ kieu: Int) -> UIImage {
        let sc = UIScreen.main.scale, key = "\(Int(S * sc))-\(kieu)"
        if let a = nho[key] { return a }
        let P = le(S), px = (S + 2 * P) * sc, k = S / 106 * sc, sang = kieu > 0
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = false
        let R = UIGraphicsImageRenderer(size: CGSize(width: ceil(px), height: ceil(px)), format: f)
        let mat = R.image { c in
            let g = c.cgContext
            g.translateBy(x: P * sc, y: P * sc + (S * sc - 105 * k) / 2); g.scaleBy(x: k, y: k)
            ve(g, sang)
        }
        guard sang else { let a = UIImage(cgImage: mat.cgImage!, scale: sc, orientation: .up); nho[key] = a; return a }
        let chon = kieu == 2
        let out = R.image { c in
            let g = c.cgContext, r = CGRect(origin: .zero, size: mat.size)
            g.saveGState(); g.setShadow(offset: CGSize(width: 0, height: dp(1) * sc), blur: 0, color: UIColor(hex: chon ? "#a54612" : "#9b4515").cgColor)
            mat.draw(in: r); g.restoreGState()
            g.saveGState(); g.setShadow(offset: .zero, blur: dp(chon ? 5 : 3) * sc, color: UIColor(hex: chon ? "#ffb329" : "#99ffae30").cgColor)
            mat.draw(in: r); g.restoreGState()
            if chon { mat.draw(in: r, blendMode: .plusLighter, alpha: 0.1) }   // brightness(1.1)
        }
        let a = UIImage(cgImage: out.cgImage!, scale: sc, orientation: .up); nho[key] = a; return a
    }
    /** veSaoTinh: vẽ trong toạ độ viewBox (đã scale). */
    private static func ve(_ g: CGContext, _ sang: Bool) {
        g.translateBy(x: 3, y: 0); g.setLineJoin(.round); g.setLineCap(.round)
        let sao = CaiDat.duong(SAO), ngoai = UIColor(hex: sang ? "#773416" : "#101530").cgColor
        func lop(_ t: CGAffineTransform, _ fill: CGColor?, _ grad: [String]?, _ stroke: CGColor, _ sw: CGFloat) {
            var t = t; let p = sao.copy(using: &t) ?? sao
            if let fill = fill { g.addPath(p); g.setFillColor(fill); g.fillPath() }
            if let grad = grad {
                g.saveGState(); g.addPath(p); g.clip()
                let gr = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: grad.map { UIColor(hex: $0).cgColor } as CFArray, locations: [0, 0.56, 1])!
                g.drawLinearGradient(gr, start: .zero, end: CGPoint(x: 0, y: 100), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]); g.restoreGState()
            }
            g.addPath(p); g.setStrokeColor(stroke); g.setLineWidth(sw); g.strokePath()
        }
        lop(CGAffineTransform(translationX: 0, y: 4), UIColor(hex: sang ? "#d46a16" : "#192446").cgColor, nil, ngoai, 5)
        lop(.identity, UIColor(hex: sang ? "#ffdf70" : "#707daa").cgColor, nil, ngoai, 3.4)
        lop(CGAffineTransform(translationX: 4, y: 5).scaledBy(x: 0.92, y: 0.92), nil,
            sang ? ["#fff58b", "#ffcf37", "#ff9e17"] : ["#3c4a72", "#354167", "#2a3354"], UIColor(hex: sang ? "#d46a16" : "#192446").cgColor, 1.6)
        g.addPath(CaiDat.duong("M12 42L30 39Q36 38 38 33L48 14")); g.setStrokeColor(UIColor(hex: sang ? "#fffcd0" : "#8593b9").cgColor); g.setLineWidth(4); g.strokePath()
        if sang {
            g.addPath(CaiDat.duong("M24 86L29 62L31 81L49 74L71 83L74 88L50 77Z")); g.setFillColor(UIColor(239, 130, 20, 120).cgColor); g.fillPath()
            g.addPath(CaiDat.duong("M61 32Q62 42 71 43Q62 44 61 53Q59 44 51 43Q59 41 61 32")); g.setFillColor(UIColor(hex: "#fffbd1").cgColor); g.fillPath()
        }
    }
}

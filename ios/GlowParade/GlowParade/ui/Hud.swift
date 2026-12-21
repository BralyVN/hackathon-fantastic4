// Thanh trên và thanh dưới của màn chơi (ui/Hud.kt của bản Android, base 6.1):
// trên: ← · Màn N · ? · loa; hàng đom đóm của từng đàn; thanh lượt có 3 ô sao. Dưới: Lùi lại · Gợi ý · Chơi lại (phím vuông vàng, số ở góc).
import UIKit

/** Phím vuông vàng hổ phách: nền "nvang" + biểu tượng; tắt thì dùng ảnh "…0" (bản Disabled). */
final class Phim: UIControl {
    let nen = UIImageView()
    let ico = UIImageView()
    let ic: String
    private let on: () -> Void
    let badge = Huy()
    private var bat: Bool?
    init(_ ic: String, desc: String, on: @escaping () -> Void) {
        self.ic = ic; self.on = on
        super.init(frame: .zero)
        nen.image = Ui.kit.img("nvang"); ico.image = Ui.kit.img(ic)
        for v in [nen, ico] { v.contentMode = .scaleToFill; v.isUserInteractionEnabled = false; addSubview(v) }
        badge.isHidden = true; addSubview(badge)
        addTarget(self, action: #selector(bam), for: .touchUpInside)
        accessibilityLabel = desc; isAccessibilityElement = true; accessibilityTraits = .button
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func bam() { if isEnabled { on() } }
    func setIcon(_ k: String) { ico.image = Ui.kit.img(k) }
    override func layoutSubviews() {
        super.layoutSubviews()
        nen.frame = bounds; ico.frame = bounds
        let s = badge.sizeThatFits(.zero)
        badge.frame = CGRect(x: bounds.width - s.width + dp(7), y: -dp(7), width: s.width, height: s.height)
    }
    override var isHighlighted: Bool { didSet { UIView.animate(withDuration: 0.08) { self.ico.transform = self.isHighlighted ? CGAffineTransform(scaleX: 0.9, y: 0.9) : .identity; self.nen.transform = self.ico.transform } } }
    /** Bật / tắt: tắt thì nền và biểu tượng xám. */
    func enable(_ v: Bool) {
        isEnabled = v
        if bat == v { return }
        bat = v
        nen.image = Ui.kit.img(v ? "nvang" : "nvang0")
        ico.image = Ui.kit.img(v ? ic : ic + "0") ?? Ui.kit.img(ic)
        ico.alpha = 1
    }
    /** Nhấp nháy mời bấm: phóng to nhẹ và quầng vàng toả ra. */
    var pulse = false {
        didSet {
            if pulse == oldValue { return }
            layer.removeAnimation(forKey: "nhay"); layer.removeAnimation(forKey: "quang")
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
}

/** Huy hiệu số ở góc phím dưới: khung hổ phách, lòng kính tối, chữ kem; hết thì lòng xanh đêm, chữ xanh xám. giot: có giọt sương trước số. */
final class Huy: UIView {
    private let lb = UILabel()
    private let gi = UIImageView()
    private var coGiot = false
    override init(frame: CGRect) {
        super.init(frame: frame)
        lb.font = UIFont.systemFont(ofSize: dp(12.5), weight: .black); lb.textAlignment = .center
        gi.image = Ui.kit.img("giot"); gi.contentMode = .scaleAspectFit
        addSubview(gi); addSubview(lb)
        layer.cornerRadius = dp(11); layer.borderWidth = dp(1.5)
        isUserInteractionEnabled = false
    }
    required init?(coder: NSCoder) { fatalError() }
    func set(_ t: String, sang: Bool, giot: Bool) {
        lb.text = t; coGiot = giot; gi.isHidden = !giot
        backgroundColor = sang ? UIColor(hex: "#3A2433") : UIColor(hex: "#1B2447")
        layer.borderColor = (sang ? UIColor(hex: "#F2B04E") : UIColor(hex: "#F2B04E").withAlphaComponent(0.45)).cgColor
        lb.textColor = sang ? UIColor(hex: "#FFF0CB") : UIColor(hex: "#7F8DB8")
        setNeedsLayout(); superview?.setNeedsLayout()
    }
    override func sizeThatFits(_ size: CGSize) -> CGSize {
        let w = (lb.text as NSString? ?? "").size(withAttributes: [.font: lb.font!]).width
        return CGSize(width: max(dp(22), w + dp(12) + (coGiot ? dp(11) : 0)), height: dp(22))
    }
    override func layoutSubviews() {
        super.layoutSubviews()
        let g = coGiot ? dp(11) : 0
        gi.frame = CGRect(x: dp(5), y: dp(5), width: dp(9), height: dp(12))
        lb.frame = CGRect(x: g, y: 0, width: bounds.width - g, height: bounds.height - dp(1))
    }
}

/** Thanh lượt: khung đồng bo góc; mỗi lượt một ô, 3 ô đầu là sao thưởng, sau là đốm. Ô i sáng khi i < số lượt còn lại.
 *  Sao mọc lên lần lượt khi vào màn, vệt sáng quét qua và lấp lánh mỗi 3,6 s, ô sắp dùng nhịp sáng (meterRise, meterSweep, meterTwinkle, meterFocus của web). */
final class Luot: UIView {
    var n = 0, c = 0, mat = 0, thang = false
    /** Đàn đang bay sau lần chạm vừa rồi: sao vừa dùng vẫn sáng và nhịp cho tới khi đàn dừng (spendingMove). */
    var bay = false
    /** Đang đứng chờ chạm tiếp (currentMove): ô sáng ngoài cùng nhịp và có gạch chân. */
    var cho = false
    /** Đổi màn (hoặc đổi số ô) thì sao mọc lại từ đầu. */
    var khoa = ""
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
        if khoa != khoaCu || sangTu.count != n { khoaCu = khoa; sangTu = Array(repeating: now, count: n); tatTu = Array(repeating: -9, count: n) }
        let compact = n > 10, dense = n > 6
        let S = dp(compact ? 23 : dense ? 27 : 29)
        let D = compact ? min(dp(11), dp(162) / CGFloat(max(1, n - 3))) : dp(dense ? 11 : 13)
        let dm = compact ? 0 : dp(dense ? 3 : 4.5)
        let gap = dp(compact ? 3 : dense ? 5 : 7)
        let padH = dp(compact ? 8 : dense ? 11 : 13), padV = dp(4), bd = dp(1.5)
        var inner = gap * CGFloat(n - 1); for i in 0..<n { inner += i < 3 ? S : D + 2 * dm }
        let W = inner + 2 * (padH + bd), H = S + 2 * (padV + bd)
        let k = min(1, (bounds.width - dp(14)) / W)
        g.saveGState()
        g.translateBy(x: bounds.midX, y: bounds.midY); g.scaleBy(x: k, y: k); g.translateBy(x: -bounds.midX, y: -bounds.midY)
        let L = (bounds.width - W) / 2, T = (bounds.height - H) / 2, cy = T + H / 2
        // bóng gờ nâu
        UIColor(hex: "#863917").setFill(); UIBezierPath(roundedRect: CGRect(x: L, y: T + dp(2), width: W, height: H), cornerRadius: dp(10)).fill()
        let dong = ["#ffefb5", "#d88a36", "#854222", "#eda84d"].map { UIColor(hex: $0).cgColor }
        let gd = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: dong as CFArray, locations: [0, 0.38, 0.74, 1])!
        g.saveGState(); UIBezierPath(roundedRect: CGRect(x: L, y: T, width: W, height: H), cornerRadius: dp(10)).addClip()
        g.drawLinearGradient(gd, start: CGPoint(x: 0, y: T), end: CGPoint(x: 0, y: T + H), options: []); g.restoreGState()
        let inR = CGRect(x: L + bd, y: T + bd, width: W - 2 * bd, height: H - 2 * bd)
        g.saveGState(); UIBezierPath(roundedRect: inR, cornerRadius: dp(8.5)).addClip()
        let gk = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor(hex: "#e0191327").cgColor, UIColor(hex: "#ea3c2431").cgColor] as CFArray, locations: [0, 1])!
        g.drawLinearGradient(gk, start: CGPoint(x: 0, y: inR.minY), end: CGPoint(x: 0, y: inR.maxY), options: [])
        let gl = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor(hex: "#bf050116").cgColor, UIColor.clear.cgColor] as CFArray, locations: [0, 1])!
        g.drawLinearGradient(gl, start: CGPoint(x: 0, y: inR.minY), end: CGPoint(x: 0, y: inR.minY + dp(7)), options: [])
        g.restoreGState()
        // hai hạt kim cương ở hai đầu
        for x in [L - dp(1), L + W + dp(1)] {
            g.saveGState(); g.translateBy(x: x, y: cy); g.rotate(by: .pi / 4)
            let r = CGRect(x: -dp(4), y: -dp(4), width: dp(8), height: dp(8))
            UIColor(hex: "#63371c").setFill(); UIBezierPath(roundedRect: r.offsetBy(dx: dp(1), dy: dp(1)), cornerRadius: dp(2)).fill()
            g.saveGState(); UIBezierPath(roundedRect: r, cornerRadius: dp(2)).addClip()
            g.drawLinearGradient(gd, start: CGPoint(x: 0, y: -dp(4)), end: CGPoint(x: 0, y: dp(4)), options: []); g.restoreGState()
            g.restoreGState()
        }
        var x = L + bd + padH
        var tam: [CGPoint] = []
        let gach = { (cx: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat) in
            g.saveGState(); g.setShadow(offset: .zero, blur: dp(4), color: UIColor(hex: "#ffaf38").cgColor)
            UIColor(hex: "#ffefb1").setFill(); UIBezierPath(roundedRect: CGRect(x: cx - w / 2, y: y, width: w, height: h), cornerRadius: dp(3)).fill()
            g.restoreGState()
        }
        for i in 0..<n {
            let laSao = i < 3, w = laSao ? S : D + 2 * dm, cx = x + w / 2
            x += w + gap
            tam.append(CGPoint(x: bounds.midX + (cx - bounds.midX) * k, y: bounds.midY + (cy - bounds.midY) * k))
            let tieu = bay && !thang && laSao && i == c          // sao vừa dùng, đàn còn đang bay
            let on = i < c || tieu
            let chon = cho && !thang && on && i == c - 1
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
                if chon { gach(cx, cy + S / 2, dp(12), dp(2)) }
            } else {
                let lost = !on && i >= n - mat
                let r = D / 2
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
                    UIColor(hex: "#fffac8").setStroke(); g.setLineWidth(dp(1))
                    let o = r + dp(2.5)
                    g.strokeEllipse(in: CGRect(x: cx - o, y: cy - o, width: 2 * o, height: 2 * o))
                    gach(cx, cy + dp(dense ? 9 : 10), dp(10), dp(3))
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
    static let LE: CGFloat = 10   // chừa chỗ cho bóng chữ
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
        return CGSize(width: w + 52 + 2 * KhenV.LE, height: ceil(co * 1.3) + 2 * KhenV.LE)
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
        for sx in [b.minX + 5, b.maxX - 5 - sw] {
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
        baoV.font = UIFont.systemFont(ofSize: dp(16), weight: .black); baoV.textColor = Ui.PAPER_TEXT; baoV.textAlignment = .center; baoV.numberOfLines = 0
        baoV.backgroundColor = UIColor(20, 28, 72, 225); baoV.layer.cornerRadius = dp(20); baoV.layer.masksToBounds = true
        baoV.layer.borderWidth = dp(1.5); baoV.layer.borderColor = UIColor(255, 215, 122, 150).cgColor
        baoV.alpha = 0; baoV.isHidden = true; baoV.isUserInteractionEnabled = false
    }

    private var tatId = 0
    /** Thông báo ngắn nổi trên sân, tự tắt sau s giây. */
    func bao(_ text: String, _ s: Double = 2.6) {
        tatId += 1; let id = tatId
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
    /** Chữ khen bay lên 1,12 s (praiseHome8 của web). theo: nối tiếp chữ vừa hiện thì bắt đầu gần chỗ cũ. y: mép trên chữ. */
    func khen(_ text: String, theo: Bool, giua: CGFloat, y: CGFloat, rong: CGFloat) {
        khenId += 1; let id = khenId
        let v = khenV
        let noi = theo && !v.isHidden
        v.layer.removeAllAnimations()
        v.text = text
        v.co = 20
        var s = v.khung(text)
        if s.width - 2 * KhenV.LE > rong - 18 { v.co = floor(v.co * (rong - 68) / (s.width - 2 * KhenV.LE - 52)); s = v.khung(text) }
        v.transform = .identity
        v.frame = CGRect(x: giua - s.width / 2, y: y - KhenV.LE, width: s.width, height: s.height)
        v.isHidden = false; v.superview?.bringSubviewToFront(v)
        let tf: (CGFloat, CGFloat) -> CATransform3D = { ty, k in CATransform3DScale(CATransform3DMakeTranslation(0, ty, 0), k, k, 1) }
        let op = CAKeyframeAnimation(keyPath: "opacity"); op.values = [noi ? 0.76 : 0, 1, 1, 0]
        let tr = CAKeyframeAnimation(keyPath: "transform"); tr.values = [tf(noi ? 1 : 8, 0.978), tf(0, 1), tf(-1, 1), tf(-5, 0.996)].map { NSValue(caTransform3D: $0) }
        let nhip = [CAMediaTimingFunction(controlPoints: 0.2, 0.56, 0.28, 1), CAMediaTimingFunction(name: .easeInEaseOut), CAMediaTimingFunction(name: .easeIn)]
        for a in [op, tr] { a.keyTimes = [0, 0.28, 0.74, 1]; a.timingFunctions = nhip }
        let gr = CAAnimationGroup(); gr.animations = [op, tr]; gr.duration = 1.12
        v.layer.opacity = 0
        #if DEBUG
        let dk = UserDefaults.standard.double(forKey: "dungKhen")
        if dk > 0 { gr.beginTime = 0.0001; v.layer.speed = 0; v.layer.timeOffset = dk; v.layer.add(gr, forKey: "khen"); return }   // -dungKhen s: đứng hình chữ khen ở giây s để chụp
        #endif
        v.layer.add(gr, forKey: "khen")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.12) { [weak self] in if self?.khenId == id { v.isHidden = true } }
    }
    func tatKhen() { khenId += 1; khenV.layer.removeAllAnimations(); khenV.isHidden = true }

    func say(_ text: String?, warn: Bool) {
        guard let t = text, !t.isEmpty else { return }
        baoV.textColor = warn ? UIColor(hex: "#FFB9A8") : Ui.PAPER_TEXT
        bao(t, 2.6)
    }

    func setSound(_ on: Bool) { top.snd.setIcon(on ? "xamon" : "xamoff"); top.snd.accessibilityLabel = Chu.T(on ? "a_tat" : "a_bat") }

    func refreshTexts() {
        bottom.undo.accessibilityLabel = Chu.T("lui"); bottom.reset.accessibilityLabel = Chu.T("lai"); bottom.hint.accessibilityLabel = Chu.T("goiy")
        top.help.accessibilityLabel = Chu.T("a_luat")
    }

    private var lacGY = 0
    /** Vẽ lại theo ván đang chơi. chuaVuon: chưa ra khu vườn lần nào. */
    func update(_ g: GameView, chuaVuon: Bool, progress: Progress) {
        top.lvName.text = Chu.T("man", ["n": g.li + 1])
        top.back.isHidden = chuaVuon && g.li < 5
        top.help.isHidden = chuaVuon && g.li == 0   // F30: Màn 1 lần đầu ẩn ?
        top.back.accessibilityLabel = Chu.T(chuaVuon ? "a_mantruoc" : "a_vuon")
        top.setChips(g.danMau())
        let day = g.isTutorial
        let n = g.han
        // màn dạy (Hud.kt của Android): không có thanh sao, giữa hàng nút là chấm tiến độ dạy
        top.luot.isHidden = !(n > 0 && !day)
        if n > 0 && !day {
            top.luot.thang = g.winning; top.luot.n = n; top.luot.bay = g.luotBay; top.luot.cho = g.luotCho; top.luot.khoa = "\(g.loadId)|\(n)"
            top.luot.c = g.winning ? min(3, g.stars()) : max(0, min(n, g.sparks)); top.luot.mat = g.lostTaps
            top.luot.accessibilityLabel = g.winning ? Chu.T("a_sao", ["n": top.luot.c]) : Chu.T("a_con", ["a": top.luot.c, "b": n])
            top.luot.setNeedsDisplay()
        }
        bottom.day = day
        if day { bottom.dots.dots = g.tutorialDots() }
        let b = bottom
        b.undo.pulse = g.undoPulse(); b.reset.pulse = g.resetPulse()
        if g.lacGY != lacGY {
            lacGY = g.lacGY
            // không lắc khi Reduce Motion, màn dạy, nút đang tắt, hoặc hết gợi ý mà không đủ sương đổi
            let gc0 = g.goiCon, het = gc0 >= 0 && gc0 < 1 && progress.suong < Progress.GIA_GY
            if g.lacGY > 0 && !day && g.canHint() && !het && !UIAccessibility.isReduceMotionEnabled { b.hint.lac() }
        }
        b.undo.enable(g.canUndo()); b.hint.enable(g.canHint())
        // màn dạy (base 6 .day #reset{display:none}, Android enable(on, day)): không có Chơi lại, phím chưa dùng được thì ẩn hẳn;
        // tới bước Lùi lại thì có bàn tay chỉ và quầng sáng
        b.undo.isHidden = day && !b.undo.isEnabled; b.hint.isHidden = day && !b.hint.isEnabled; b.reset.isHidden = day
        b.reset.enable(!day && g.taps > 0)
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
            b.undo.badge.isHidden = false; b.undo.badge.set("\(g.undoLeft)", sang: g.undoLeft > 0, giot: false); b.undo.badge.alpha = b.undo.isEnabled ? 1 : 0.6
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

    static var cao: CGFloat { dp(152) }

    func dung() {
        lvName.font = UIFont.systemFont(ofSize: dp(25), weight: .black); lvName.textColor = UIColor(255, 240, 203); lvName.textAlignment = .center
        lvName.layer.shadowColor = UIColor(56, 33, 56).cgColor; lvName.layer.shadowOffset = CGSize(width: 0, height: dp(3)); lvName.layer.shadowRadius = 0; lvName.layer.shadowOpacity = 1
        for v in [back!, lvName, help!, snd!, chips, luot] as [UIView] { addSubview(v) }
    }

    func setChips(_ ds: [(Int, Bool)]) {
        let key = ds.enumerated().map { "\($0.offset).\($0.element.0)" }.joined(separator: ",")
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
                let a = UIImageView(image: Ui.kit.img("ff\(COL[c])m")), b = UIImageView(image: Ui.kit.img("ff\(COL[c])"))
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
        let W = bounds.width, p = dp(14), y1 = dp(8) + dp(1)
        back.frame = CGRect(x: p, y: y1, width: dp(46), height: dp(48))
        snd.frame = CGRect(x: W - p - dp(46), y: y1, width: dp(46), height: dp(48))
        help.frame = CGRect(x: snd.frame.minX - dp(8) - dp(46), y: y1, width: dp(46), height: dp(48))
        lvName.frame = CGRect(x: p + dp(56), y: y1, width: W - 2 * (p + dp(56)) - dp(54), height: dp(46))
        lvName.center.x = W / 2
        lvName.frame.size.width = min(lvName.frame.width, W - 2 * (help.frame.width + snd.frame.width + p + dp(10)))
        lvName.center.x = W / 2
        chips.frame = CGRect(x: p, y: dp(60), width: W - 2 * p, height: dp(36))
        let n = chipViews.count, sz = dp(n >= 4 ? 30 : 36), slot = dp(n >= 4 ? 34 : 42)
        var x = (chips.bounds.width - slot * CGFloat(n)) / 2
        CATransaction.begin(); CATransaction.setDisableActions(true)
        for (i, (a, b, _)) in chipViews.enumerated() {
            let r = CGRect(x: x + (slot - sz) / 2, y: (dp(36) - sz) / 2, width: sz, height: sz)
            let t = b.transform; b.transform = .identity
            a.frame = r; b.frame = r; b.transform = t
            if i < chipGlow.count { chipGlow[i].frame = CGRect(x: r.minX - 0.053 * sz, y: r.minY + 0.149 * sz, width: 1.106 * sz, height: 0.936 * sz) }
            x += slot
        }
        CATransaction.commit()
        luot.frame = CGRect(x: p, y: dp(98), width: W - 2 * p, height: dp(48))
    }
}

/** Thanh dưới: 3 phím vàng gom giữa, rộng tối đa 248 dp: Lùi lại – Gợi ý – Chơi lại. Màn dạy cũng vậy (bản web 21/12), phím chưa dùng được thì tắt. */
final class BottomBar: UIView {
    var undo: Phim!, hint: Phim!, reset: Phim!
    var day = false { didSet { if day != oldValue { dots.isHidden = !day; setNeedsLayout() } } }
    /** Chấm tiến độ của phần dạy, nằm giữa Lùi lại và Gợi ý. */
    let dots = ChamDay()
    static var cao: CGFloat { dp(74) }
    func dung() { for v in [undo!, hint!, reset!] { addSubview(v) }; dots.isHidden = true; addSubview(dots) }
    override func layoutSubviews() {
        super.layoutSubviews()
        let W = bounds.width
        if day {
            // Android: hàng nút rộng hết màn, Lùi lại · (khoảng trống nặng gấp đôi, có chấm) · Gợi ý
            let slot = W / 4, y = dp(4)
            for (v, cx) in [(undo!, slot / 2), (hint!, W - slot / 2)] {
                let t = v.transform; v.transform = .identity
                v.frame = CGRect(x: cx - dp(26), y: y + (dp(62) - dp(54)) / 2, width: dp(52), height: dp(54)); v.transform = t
            }
            let dw = dots.rong
            dots.frame = CGRect(x: (W - dw) / 2, y: y + (dp(62) - dp(44)) / 2, width: dw, height: dp(44))
            return
        }
        let w = min(dp(248), W - dp(28))
        let x0 = (W - w) / 2, y = dp(4)
        let o: [Phim?] = [undo, hint, reset]
        let slot = w / CGFloat(o.count)
        for (i, v) in o.enumerated() {
            guard let v = v else { continue }
            let t = v.transform; v.transform = .identity
            v.frame = CGRect(x: x0 + slot * CGFloat(i) + (slot - dp(52)) / 2, y: y + (dp(62) - dp(54)) / 2, width: dp(52), height: dp(54))
            v.transform = t
        }
    }
}

/** Hàng chấm tiến độ dạy (Hud.kt của Android): xanh đã xong, vàng có quầng là màn đang học, xanh than là chưa tới; tâm cách nhau 30 dp. */
final class ChamDay: UIView {
    var dots: [Int] = [] { didSet { if dots != oldValue { setNeedsDisplay() } } }
    private static let BUOC: CGFloat = 30
    var rong: CGFloat { dp(14) * 2 + CGFloat(max(1, dots.count)) * dp(ChamDay.BUOC) }
    override init(frame: CGRect) { super.init(frame: frame); isOpaque = false; backgroundColor = .clear; isUserInteractionEnabled = false; contentMode = .redraw }
    required init?(coder: NSCoder) { fatalError() }
    override func draw(_ rect: CGRect) {
        guard let g = UIGraphicsGetCurrentContext() else { return }
        let y = bounds.height / 2, o = dp(14)
        for (i, st) in dots.enumerated() {
            let x = o + dp(ChamDay.BUOC / 2) + CGFloat(i) * dp(ChamDay.BUOC)
            let r = dp(6.5) * (st == 1 ? 1.25 : 1)
            if st == 1 {
                let R = min(r + dp(11), y - dp(0.5))
                let gr = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor(255, 196, 84, 216).cgColor, UIColor(255, 196, 84, 0).cgColor] as CFArray, locations: [r / R, 1])!
                g.drawRadialGradient(gr, startCenter: CGPoint(x: x, y: y), startRadius: 0, endCenter: CGPoint(x: x, y: y), endRadius: R, options: [])
            }
            UIColor(hex: st == 0 ? "#7FD08A" : st == 1 ? "#FFCF6B" : "#33407A").setFill()
            g.fillEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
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

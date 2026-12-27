import UIKit

/** Thẻ luật mới (luatMoi của bản web, demos/ban-app-21-12/game.html): hiện một lần khi tới màn có luật đó, hình trước chữ sau.
 *  Level 10 dạy pha màu cam; mạng nhện được dạy ở lần vướng đầu tiên (GameView). Tím, cổng và vòng nấm đã gặp trước nên chỉ nhắc lại ("Còn nhớ không?"). Bấm "Hiểu rồi" mới ghi là đã xem (Prefs "lm_<luật>"). */
enum TheLuat {
    /** Màn (đếm từ 0) → luật. */
    static let LUAT_MOI: [Int: String] = [5: "dom", 9: "cam", 10: "tim", 15: "xanh", 30: "gio", 40: "mui", 50: "cong", 60: "vong", 70: "tach", 80: "nen"]

    /** Luật cần báo ở màn li (nil: màn này không có luật mới hoặc đã xem). */
    static func can(_ li: Int) -> String? {
        guard let k = LUAT_MOI[li], !Prefs.has("lm_" + k) else { return nil }
        return k
    }

    static func the(_ k: String, xong: @escaping () -> Void) -> UIView {
        let chu = Ui.text(19, bold: true, color: Ui.TEXT, center: true, k == "cam" ? BangLuat.s("cam") : Chu.T("lm_" + k))
        let nut = Ui.nut(Chu.T("hieu"), chinh: true) { Prefs.set("lm_" + k, 1); xong() }
        return Ui.card(Chu.T(["tim", "cong", "vong"].contains(k) ? "nhaclai" : "luatmoi"), [LuatHinh(k), chu, nut])
    }
}

/** Ô hình của thẻ luật mới (.lhinh): các hình xếp một hàng, cách 10, giữa dọc; nền tròn #22486A → #12244A tâm 40%, bo 24, cao 120.
 *  Hàng rộng quá thì cả hàng thu nhỏ cho vừa. Hình động: đồng hồ cát lật (latGio), đom đóm chui vào / ra vòng nấm (chui),
 *  đốm sáng bị mất nhấp nháy (nhay). Giảm chuyển động thì đứng yên như web. */
final class LuatHinh: UIView {
    private let nen = CAGradientLayer()
    private let hang = UIView()
    private var tay: UIImageView?
    private var co = CGSize.zero
    private static let GAP: CGFloat = 10
    private var calm: Bool { UIAccessibility.isReduceMotionEnabled }

    init(_ k: String) {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        nen.type = .radial
        nen.colors = [UIColor(rgb: 0x22486A).cgColor, UIColor(rgb: 0x12244A).cgColor]
        nen.startPoint = CGPoint(x: 0.5, y: 0.4)
        nen.cornerRadius = dp(24); nen.masksToBounds = true
        layer.addSublayer(nen)
        addSubview(hang)
        let muc = dung(k)
        var x: CGFloat = 0, h: CGFloat = 0
        for v in muc { h = max(h, v.bounds.height) }
        for v in muc {
            v.frame.origin = CGPoint(x: x, y: (h - v.bounds.height) / 2)
            hang.addSubview(v); x += v.bounds.width + dp(Self.GAP)
        }
        co = CGSize(width: max(0, x - dp(Self.GAP)), height: h)
        hang.bounds = CGRect(origin: .zero, size: co)
        if k == "dom", let t = Ui.kit.img("tay0") {
            // bàn tay chỉ vào đèn (.ltay): cao 54, nghiêng −20°, đặt lệch (212, 64) từ giữa ô như web
            let iv = UIImageView(image: t); iv.contentMode = .scaleAspectFit
            iv.bounds = CGRect(x: 0, y: 0, width: dp(54) * t.size.width / max(1, t.size.height), height: dp(54))
            iv.transform = CGAffineTransform(rotationAngle: -20 * .pi / 180)
            addSubview(iv); tay = iv
        }
        heightAnchor.constraint(equalToConstant: dp(max(120, h / dp(1) + 20))).isActive = true
    }
    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin(); CATransaction.setDisableActions(true)
        nen.frame = bounds
        // nền tròn tới góc xa nhất (radial-gradient circle at 50% 40%)
        if bounds.width > 1, bounds.height > 1 {
            let r = hypot(bounds.width * 0.5, bounds.height * 0.6)
            nen.endPoint = CGPoint(x: 0.5 + r / bounds.width, y: 0.4 + r / bounds.height)
        }
        CATransaction.commit()
        let s = min(1, (bounds.width - dp(20)) / max(1, co.width))
        hang.center = CGPoint(x: bounds.midX, y: bounds.midY)
        hang.transform = CGAffineTransform(scaleX: s, y: s)
        tay?.center = CGPoint(x: bounds.midX + dp(106) * s, y: bounds.midY + dp(32) * s)
    }

    // ---------- các hình ----------
    private func dung(_ k: String) -> [UIView] {
        func dd(_ c: Int, _ v: Int) -> String { "dd\(COL[c])\(v)" }
        func pha(_ a: Int, _ b: Int, _ c: Int) -> [UIView] { [anh(dd(a, 0), 92), dau("+"), anh(dd(b, 0), 92), anh("oghep\(c)", 100), dau("="), anh(dd(c, 1), 92)] }   // oghep: ô hoa ghép màu đúng như trên bàn (22/12)
        switch k {
        case "dom": return [dom([1, 1, 1, 1, 0]), mui(), anh("deny1", 92)]
        case "mang": return [mang(), mui(), dom([1, 1, 2])]
        case "cam": return pha(0, 3, 4)
        case "tim": return pha(0, 2, 5)
        case "xanh": return pha(3, 2, 1)
        case "gio": return [doi("deny1", "dongho", 56, -10, lat: true), mui(), anh("deny0", 84, toi: true)]
        case "mui": return [anh("ddb1", 92), anh("motchieu", 74), mui()]
        case "cong": return [chong("nutda", "ddr1", 0), mui(), anh("cong1", 78)]
        case "vong": return [chong("vongnam", "ddy1", 1), mui(), chong("vongnam", "ddy1", -1)]
        case "tach": return [anh(dd(4, 0), 92), anh("otach4", 100), dau("="), anh(dd(0, 1), 92), anh(dd(3, 1), 92)]
        case "nen": return [doi("denb1", "nen", 52, -12, lat: false), mui(), anh("denb0", 84, toi: true)]
        default: return []
        }
    }

    /** Ảnh cao h (dp), rộng theo tỉ lệ ảnh. toi: đèn đã tắt hẳn (brightness .5, saturate .6). */
    private func anh(_ n: String, _ h: CGFloat, toi: Bool = false) -> UIImageView {
        var im = Ui.kit.img(n)
        if toi, let i = im { im = LuatHinh.lamToi(i) }
        let iv = UIImageView(image: im); iv.contentMode = .scaleAspectFit
        let a = im.map { $0.size.width / max(1, $0.size.height) } ?? 1
        iv.bounds = CGRect(x: 0, y: 0, width: dp(h) * a, height: dp(h))
        return iv
    }

    private static let ciCtx = CIContext(options: nil)
    private static func lamToi(_ i: UIImage) -> UIImage {
        guard let cg = i.cgImage else { return i }
        var c = CIImage(cgImage: cg)
        if let f = CIFilter(name: "CIColorControls") { f.setValue(c, forKey: kCIInputImageKey); f.setValue(0.6, forKey: kCIInputSaturationKey); if let o = f.outputImage { c = o } }
        if let f = CIFilter(name: "CIColorMatrix") {
            f.setValue(c, forKey: kCIInputImageKey)
            f.setValue(CIVector(x: 0.5, y: 0, z: 0, w: 0), forKey: "inputRVector")
            f.setValue(CIVector(x: 0, y: 0.5, z: 0, w: 0), forKey: "inputGVector")
            f.setValue(CIVector(x: 0, y: 0, z: 0.5, w: 0), forKey: "inputBVector")
            if let o = f.outputImage { c = o }
        }
        guard let out = ciCtx.createCGImage(c, from: CGRect(x: 0, y: 0, width: cg.width, height: cg.height)) else { return i }
        return UIImage(cgImage: out, scale: i.scale, orientation: i.imageOrientation)
    }

    /** Dấu + / = (.lcong): chữ 32 rất đậm màu kem. */
    private func dau(_ s: String) -> UILabel {
        let l = UILabel(); l.text = s; l.font = UIFont.systemFont(ofSize: dp(32), weight: .black); l.textColor = UIColor(rgb: 0xFFF3D2)
        l.sizeToFit()
        return l
    }

    /** Mũi tên (.lmui): tam giác vàng #FFD27A rộng 13, cao 18, chỉ sang phải. */
    private func mui() -> UIView {
        let v = UIView(frame: CGRect(x: 0, y: 0, width: dp(13), height: dp(18)))
        let l = CAShapeLayer()
        let p = UIBezierPath(); p.move(to: .zero); p.addLine(to: CGPoint(x: dp(13), y: dp(9))); p.addLine(to: CGPoint(x: 0, y: dp(18))); p.close()
        l.path = p.cgPath; l.fillColor = UIColor(rgb: 0xFFD27A).cgColor
        v.layer.addSublayer(l)
        return v
    }

    /** Hàng đốm sáng (.ldom): mỗi đốm 17, cách 8. 1: đốm còn (tâm trắng ngà, vàng, cam, quầng vàng); 0: đốm đã tắt (vòng #4A5A92);
     *  2: đốm vừa mất (vòng chấm đỏ hồng, phóng 1,25 nhịp 1,2 s). */
    private func dom(_ ds: [Int]) -> UIView {
        let s = dp(17), g = dp(8)
        let v = UIView(frame: CGRect(x: 0, y: 0, width: CGFloat(ds.count) * s + CGFloat(ds.count - 1) * g, height: s))
        for (i, d) in ds.enumerated() {
            let f = CGRect(x: CGFloat(i) * (s + g), y: 0, width: s, height: s)
            switch d {
            case 1:
                let q = CALayer(); q.frame = f
                q.shadowPath = UIBezierPath(ovalIn: CGRect(x: 0, y: 0, width: s, height: s).insetBy(dx: -dp(3), dy: -dp(3))).cgPath
                q.shadowColor = UIColor(255, 196, 84).cgColor; q.shadowOpacity = 0.55; q.shadowRadius = dp(6); q.shadowOffset = .zero
                let gr = CAGradientLayer(); gr.type = .radial; gr.frame = q.bounds; gr.cornerRadius = s / 2; gr.masksToBounds = true
                gr.colors = [UIColor(rgb: 0xFFFBE6), UIColor(rgb: 0xFFFBE6), UIColor(rgb: 0xFFD766), UIColor(rgb: 0xF4A93A)].map { $0.cgColor }
                gr.locations = [0, 0.26, 0.52, 1]
                gr.startPoint = CGPoint(x: 0.5, y: 0.5); gr.endPoint = CGPoint(x: 0.5 + 0.5 * 1.4142, y: 0.5 + 0.5 * 1.4142)
                q.addSublayer(gr); v.layer.addSublayer(q)
            case 2:
                let l = CAShapeLayer(); l.frame = f
                l.path = UIBezierPath(ovalIn: CGRect(x: 0, y: 0, width: s, height: s).insetBy(dx: dp(1), dy: dp(1))).cgPath
                l.fillColor = nil; l.strokeColor = UIColor(rgb: 0xFF7C8E).cgColor; l.lineWidth = dp(2)
                l.lineDashPattern = [NSNumber(value: Double(dp(2))), NSNumber(value: Double(dp(2)))]; l.lineCap = .butt
                v.layer.addSublayer(l)
                if !calm {
                    let a = CAKeyframeAnimation(keyPath: "transform.scale"); a.values = [1, 1.25, 1]; a.keyTimes = [0, 0.5, 1]
                    a.timingFunctions = [CAMediaTimingFunction(name: .default), CAMediaTimingFunction(name: .default)]
                    a.duration = 1.2; a.repeatCount = .infinity; a.isRemovedOnCompletion = false
                    l.add(a, forKey: "nhay")
                }
            default:
                let l = CAShapeLayer(); l.frame = f
                l.path = UIBezierPath(ovalIn: CGRect(x: 0, y: 0, width: s, height: s).insetBy(dx: dp(1), dy: dp(1))).cgPath
                l.fillColor = nil; l.strokeColor = UIColor(rgb: 0x4A5A92).cgColor; l.lineWidth = dp(2)
                v.layer.addSublayer(l)
            }
        }
        return v
    }

    /** Mạng nhện có đom đóm xanh dương mắc ở giữa (.lmang 96 × 96, đàn cao 74 ở (27, 12)). */
    private func mang() -> UIView {
        let v = UIView(frame: CGRect(x: 0, y: 0, width: dp(96), height: dp(96)))
        let m = UIImageView(image: Ui.kit.img("mang")); m.frame = v.bounds; m.contentMode = .scaleToFill
        let d = anh("ddb0", 74); d.frame.origin = CGPoint(x: dp(27), y: dp(12))
        v.addSubview(m); v.addSubview(d)
        return v
    }

    /** Hai hình chồng (.ldoi): hình a cao 84, hình b cao bh lấn sang trái ml, cùng chân. lat: đồng hồ cát lật 180° hai lần (latGio). */
    private func doi(_ a: String, _ b: String, _ bh: CGFloat, _ ml: CGFloat, lat: Bool) -> UIView {
        let A = anh(a, 84), B = anh(b, bh)
        let w = A.bounds.width + dp(ml) + B.bounds.width, h = max(A.bounds.height, B.bounds.height)
        let v = UIView(frame: CGRect(x: 0, y: 0, width: w, height: h))
        A.frame.origin = CGPoint(x: 0, y: h - A.bounds.height)
        B.frame.origin = CGPoint(x: A.bounds.width + dp(ml), y: h - B.bounds.height)
        v.addSubview(A); v.addSubview(B)
        if lat && !calm {
            // 0 → 180° trong 60% đầu của 2,2 s rồi đứng, chạy 2 lần, trễ 0,5 s; giữ ở 180° sau khi xong
            let r = CAKeyframeAnimation(keyPath: "transform.rotation.z")
            r.values = [0, Double.pi, Double.pi]; r.keyTimes = [0, 0.6, 1]
            r.timingFunctions = [CAMediaTimingFunction(controlPoints: 0.5, 0, 0.3, 1), CAMediaTimingFunction(controlPoints: 0.5, 0, 0.3, 1)]
            r.duration = 2.2; r.repeatCount = 2; r.beginTime = CACurrentMediaTime() + 0.5
            r.fillMode = .both; r.isRemovedOnCompletion = false
            B.layer.add(r, forKey: "latGio")
        }
        return v
    }

    /** Đàn đậu trên một hình (.lchong): hình nền cao 74, đàn cao 56 ở giữa nhô lên 12%.
     *  chui 1: đàn thu nhỏ chui vào vòng (1,8 s, lặp mãi); −1: chiều ngược lại, đàn trồi ra; 0: đứng yên. */
    private func chong(_ nen: String, _ tren: String, _ chui: Int) -> UIView {
        let N = anh(nen, 74), T = anh(tren, 56)
        let v = UIView(frame: N.bounds)
        N.frame.origin = .zero
        v.addSubview(N)
        T.center = CGPoint(x: v.bounds.midX, y: v.bounds.midY)
        let len = -0.12 * T.bounds.height
        T.transform = CGAffineTransform(translationX: 0, y: len)
        v.addSubview(T)
        if chui != 0 && !calm {
            // giữ 25% đầu ở trên, tới 60% thì về giữa và nhỏ hẳn, giữ tới hết; chiều ngược chạy lùi cả nhịp lẫn đường cong
            let vao = chui > 0
            let kt: [NSNumber] = vao ? [0, 0.25, 0.6, 1] : [0, 0.4, 0.75, 1]
            let ease = vao ? CAMediaTimingFunction(name: .default) : CAMediaTimingFunction(controlPoints: 0.75, 0, 0.75, 0.9)
            let sc: [Double] = vao ? [1, 1, 0.001, 0.001] : [0.001, 0.001, 1, 1]
            let ty: [Double] = vao ? [Double(len), Double(len), 0, 0] : [0, 0, Double(len), Double(len)]
            let a = CAKeyframeAnimation(keyPath: "transform.scale"); a.values = sc
            let b = CAKeyframeAnimation(keyPath: "transform.translation.y"); b.values = ty
            for x in [a, b] { x.keyTimes = kt; x.timingFunctions = [ease, ease, ease] }
            let g = CAAnimationGroup(); g.animations = [a, b]; g.duration = 1.8; g.repeatCount = .infinity; g.isRemovedOnCompletion = false
            T.layer.add(g, forKey: "chui")
        }
        return v
    }
}

// Cảnh thắng màn ("rạng đông") sau thẻ thắng, chép từ bản web demos/ban-app-21-12/game.html:
// victorySky, victoryFans, victoryLights, victoryPose, drawVictoryFlights, victoryBurst, winGrove8, themedGrove, rewardLand63, phần scene() của winCard.
//
// Hiệu năng: phần tĩnh (trời, mây, trăng, đồi; mặt đất, cây, nhà) vẽ sẵn thành ảnh một lần.
// Hai quạt tia và ba quầng sáng lớn (mặt trời, hai quầng quanh nhà) là lớp ảnh để GPU xoay/đổi độ sáng.
// Mỗi khung hình chỉ vẽ lại các đốm nhỏ (sao, sao băng, hạt vàng, đom đóm, vệt sáng); quầng nhỏ và ảnh đom đóm, cánh
// được vẽ sẵn một lần ở đúng cỡ, định dạng 8 bit, nên mỗi khung chỉ còn dán ảnh, không tính lại gradient hay thu nhỏ ảnh lớn.
// Đo trên iPhone XS (bản Debug): xem fps-thang.txt khi chạy -man 25 -xemThang 3.
import UIKit

final class CanhThang: UIView {
    private let kit: Kit
    private let realm: Int, li: Int, flies: [Int], stars: Int
    private weak var the: UIView?
    private let calm = UIAccessibility.isReduceMotionEnabled

    private let troiL = CALayer()            // trời vẽ sẵn
    private let quat = [CALayer(), CALayer()] // hai quạt tia
    private let nang = CALayer()             // quầng mặt trời
    private let quangNha = [CALayer(), CALayer()] // quầng quanh mái nhà và quanh cửa
    private var anh: [String: UIImage] = [:] // ảnh đom đóm, cánh đã vẽ sẵn đúng cỡ
    private let troiDong = Ve()              // sao, sao băng, mặt trời, hạt vàng quanh quầng sáng
    private let datL = CALayer()             // mặt đất, cây, nhà vẽ sẵn (che phần tia dưới chân trời)
    private let nhaL = CALayer()             // cửa sổ ấm + cổng xoáy đặt lên nhà vẽ sẵn
    private var cong: CongXoay?
    private static let warm = GameView.radial(UIColor(255, 196, 110), 160).cgImage
    private let truoc = Ve()                 // hạt sáng ở cây, quầng nhà, đom đóm, chùm sao (chỉ phần trên chân trời)
    private let bui = [Ve(), Ve()]           // bụi đèn bay lên ở hai mép, dải hẹp
    /** Gọi khi cảnh bị gỡ ra (thẻ đóng): trả lại bàn chơi và thanh trên/dưới đã ẩn. */
    var khiGo: (() -> Void)?

    private var link: CADisplayLink?
    /** Bản thử đo hiệu năng: -thuTat <bit> — 1 ẩn thẻ, 2 không vẽ lại lớp động, 4 ẩn quạt tia, 8 ẩn nền vẽ sẵn. */
    private var thuTat = 0
    private var t: CGFloat = 0
    private var last: CFTimeInterval = 0
    private var key = ""
    private var W: CGFloat = 0, H: CGFloat = 0, top: CGFloat = 0, r: CGFloat = 1

    init(kit: Kit, li: Int, flies: [Int], stars: Int, the: UIView) {
        self.kit = kit; self.li = li; self.realm = Theme.so(li); self.flies = flies; self.stars = stars; self.the = the
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        backgroundColor = UIColor(hex: "#152547")
        layer.addSublayer(troiL)
        for q in quat { layer.addSublayer(q) }
        quat[0].contents = CanhThang.quat0; quat[1].contents = CanhThang.quat1
        // tia cộng sáng như "lighter" của bản web
        var loc = true
        #if DEBUG
        if UserDefaults.standard.object(forKey: "locMan") != nil { loc = UserDefaults.standard.bool(forKey: "locMan") }
        #endif
        if loc { for q in quat { q.compositingFilter = "screenBlendMode" } }
        // quầng lớn: ảnh tròn vẽ sẵn, cộng sáng như shine() của bản web
        nang.contents = CanhThang.quang("#ffad55", 256)
        quangNha[0].contents = CanhThang.quang("#ffb443", 256); quangNha[1].contents = CanhThang.quang("#ffbf45", 256)
        for l in [nang] + quangNha { l.compositingFilter = "plusL"; l.opacity = 0 }
        layer.addSublayer(nang)
        let sc = min(UIScreen.main.scale, 2)
        for v in [troiDong, truoc] + bui {
            v.isOpaque = false; v.backgroundColor = .clear; v.tiLe = sc; v.isUserInteractionEnabled = false
            v.layer.contentsFormat = .RGBA8Uint   // không cần dải màu rộng: bộ đệm nhỏ một nửa, tô nhanh hơn
        }
        troiDong.tiLe = min(sc, 1.5)   // trời toàn đốm mờ, không cần nét bằng đom đóm
        addSubview(troiDong)
        layer.addSublayer(datL)
        layer.addSublayer(nhaL)
        for v in bui { addSubview(v) }
        for l in quangNha { layer.addSublayer(l) }
        addSubview(truoc)
        troiDong.ve = { [weak self] g in self?.veTroiDong(g) }
        truoc.ve = { [weak self] g in self?.veTruoc(g) }
        bui[0].ve = { [weak self] g in self?.veBui(g, 1) }
        bui[1].ve = { [weak self] g in self?.veBui(g, 0) }
        if calm { t = 2.7 }
        #if DEBUG
        thuTat = UserDefaults.standard.integer(forKey: "thuTat")
        if thuTat & 4 != 0 { quat.forEach { $0.isHidden = true } }
        if thuTat & 8 != 0 { troiL.isHidden = true; datL.isHidden = true }
        #endif
    }
    required init?(coder: NSCoder) { fatalError() }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        link?.invalidate(); link = nil
        guard window != nil, !calm else { return }
        let l = CADisplayLink(target: Nhip(self), selector: #selector(Nhip.tick(_:)))
        l.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
        l.add(to: .main, forMode: .common)
        link = l
    }
    deinit { link?.invalidate() }

    override func willMove(toSuperview s: UIView?) {
        super.willMove(toSuperview: s)
        if s == nil { link?.invalidate(); link = nil; khiGo?(); khiGo = nil }
    }

    /** Đỉnh thẻ thắng trong hệ toạ độ của cảnh (bỏ qua hiệu ứng trượt lên của thẻ). */
    private func dinhThe() -> CGFloat {
        guard let v = the, let s = v.superview else { return bounds.height * 0.55 }
        let c = s.convert(v.center, to: self)
        return c.y - v.bounds.height / 2
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        datLai()
    }

    private func datLai() {
        let w = bounds.width, h = bounds.height, tp = dinhThe()
        guard w > 10, h > 10, tp > 40 else { return }
        let k = "\(Int(w))/\(Int(h))/\(Int(tp))"
        if k == key { return }
        key = k; W = w; H = h; top = tp; r = min(W / 390, top / 370)
        CATransaction.begin(); CATransaction.setDisableActions(true)
        troiL.frame = CGRect(x: 0, y: 0, width: W, height: top + 1)
        troiL.contents = veTroi()?.cgImage
        datL.frame = bounds
        datL.contents = veDat()?.cgImage
        dungCong()
        troiDong.frame = CGRect(x: 0, y: 0, width: W, height: top)
        truoc.frame = CGRect(x: 0, y: 0, width: W, height: min(H, top + 40 * r))
        let bw = 16 * r
        bui[0].frame = CGRect(x: 0, y: top, width: bw, height: H - top)
        bui[1].frame = CGRect(x: W - bw, y: top, width: bw, height: H - top)
        #if DEBUG
        doBake += 1
        #endif
        CATransaction.commit()
        capNhat()
    }

    // ---------- nhịp khung hình ----------
    private final class Nhip { weak var c: CanhThang?; init(_ c: CanhThang) { self.c = c }
        @objc func tick(_ l: CADisplayLink) { c?.tick(l) } }

    #if DEBUG
    private var doFrames = 0, doT0: CFTimeInterval = 0, doMax: CFTimeInterval = 0, doVe: CFTimeInterval = 0, daGhi = false, doBake = 0
    #endif

    fileprivate func tick(_ l: CADisplayLink) {
        if last > 0 { t += CGFloat(min(0.08, max(0, l.timestamp - last))) }
        #if DEBUG
        if last > 0 && t > 1 && !daGhi {
            if doT0 == 0 { doT0 = l.timestamp; doFrames = 0 } else { doFrames += 1; doMax = max(doMax, l.timestamp - last) }
            if l.timestamp - doT0 >= 6 { ghiDo(l.timestamp - doT0) }
        }
        #endif
        last = l.timestamp
        if key.isEmpty || abs(dinhThe() - top) > 1 { key = ""; datLai() }
        capNhat()
    }

    private func capNhat() {
        guard W > 0 else { return }
        let k = ease(t / 0.48), sun = 0.4 + 0.6 * k
        let warmth: CGFloat = calm ? 0 : sin(min(1, max(0, (t - 0.13) / 0.58)) * .pi)
        let cy = top - 101 * r
        CATransaction.begin(); CATransaction.setDisableActions(true)
        for (i, q) in quat.enumerated() {
            let R = (i == 1 ? 224 : 274) * r * (1 + 0.035 * sin(t * 1.4 + CGFloat(i)))
            q.bounds = CGRect(x: 0, y: 0, width: 2 * R, height: 2 * R)
            q.position = CGPoint(x: W / 2, y: cy)
            q.setAffineTransform(CGAffineTransform(rotationAngle: i == 1 ? 0.35 - t * 0.127 : t * 0.265))
            q.opacity = Float(sun * (i == 1 ? 0.13 : 0.275) * (0.94 + 0.06 * sin(t * 2) + warmth * 0.38))
        }
        func dat(_ l: CALayer, _ x: CGFloat, _ y: CGFloat, _ R: CGFloat, _ a: CGFloat) {
            l.bounds = CGRect(x: 0, y: 0, width: 2 * R, height: 2 * R); l.position = CGPoint(x: x, y: y); l.opacity = Float(min(1, max(0, a)))
        }
        dat(nang, W / 2, cy, (188 + 32 * warmth) * r, sun * (0.42 + 0.23 * warmth))
        cong?.ve(hutP: calm ? 0 : t * 0.38, hut: 0.3, nhip: 0.75)   // veNha(g, .84+.16·sun, .3, .75) của winScene
        let u = r * 83 * (0.966 + 0.034 * k), y = top + 4 * r
        dat(quangNha[0], W / 2, y - u, 2.05 * u, (0.43 + 0.35 * warmth) * k * 0.5)
        dat(quangNha[1], W / 2, y - 0.64 * u, (0.71 + 0.55 * warmth) * u, (0.21 + 0.48 * warmth + 0.036 * sin(t * 3)) * 0.5)
        CATransaction.commit()
        if thuTat & 2 == 0 { troiDong.setNeedsDisplay(); truoc.setNeedsDisplay(); bui.forEach { $0.setNeedsDisplay() } }
        if thuTat & 1 != 0 { the?.isHidden = true }
    }

    // ---------- vẽ sẵn ----------
    private static let PAL: [Int: [String]] = [
        0: ["#080e30", "#162664", "#483e92", "#90609a", "#f0a378"],
        2: ["#050f33", "#0c386c", "#267da2", "#6fbabc", "#ffd39b"],
        4: ["#170e3b", "#442573", "#914993", "#cd75ac", "#ffd1b3"],
        6: ["#070f34", "#132557", "#2c567a", "#3d989c", "#ccedc0"],
        8: ["#150e37", "#382961", "#834578", "#d97065", "#ffc465"]]
    private static let LAND: [Int: [String]] = [
        0: ["#447869", "#214652", "#14263a", "#090e24"],
        2: ["#50899b", "#144663", "#102c4b", "#080f27"],
        4: ["#a45e90", "#622e61", "#381c43", "#180e2b"],
        6: ["#7172a2", "#373865", "#202041", "#0c112a"],
        8: ["#ae6251", "#6b3548", "#341c37", "#1d112b"]]

    private func renderer(_ w: CGFloat, _ h: CGFloat) -> UIGraphicsImageRenderer {
        let f = UIGraphicsImageRendererFormat(); f.scale = min(UIScreen.main.scale, 2); f.opaque = false; f.preferredRange = .standard
        return UIGraphicsImageRenderer(size: CGSize(width: w, height: h), format: f)
    }

    /** victorySky.paint: nền trời theo thế giới, ba vùng mù, hai dải mây, trăng, ba lớp đồi. */
    private func veTroi() -> UIImage? {
        let h = top
        return renderer(W, h + 1).image { c in
            let g = c.cgContext
            linFill(g, CGRect(x: 0, y: 0, width: W, height: h + 1), CGPoint(x: 0, y: 0), CGPoint(x: 0, y: h), CanhThang.PAL[realm] ?? CanhThang.PAL[0]!)
            func haze(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ b: CGFloat, _ c: String) {
                g.saveGState(); g.translateBy(x: x, y: y); g.scaleBy(x: w, y: b)
                g.drawRadialGradient(grad([c + "88", c + "35", c + "00"]), startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 1, options: [])
                g.restoreGState()
            }
            haze(0.28 * W, h * 0.4, W * 0.64, h * 0.48, "#284fbf")
            haze(0.74 * W, h * 0.47, W * 0.43, h * 0.44, "#893dba")
            haze(0.51 * W, h * 0.78, W * 0.6, h * 0.37, "#ffbe77")
            // hai dải mây xa ánh sáng mờ
            for side in [0, 1] {
                g.saveGState(); g.translateBy(x: CGFloat(side) * W, y: h * (side == 1 ? 0.52 : 0.46)); g.scaleBy(x: side == 1 ? -r : r, y: r)
                for j in 0..<2 {
                    g.saveGState(); g.translateBy(x: CGFloat(j) * 24, y: CGFloat(j) * 74); g.scaleBy(x: j == 1 ? 0.85 : 1, y: 1)
                    let p = CGMutablePath()
                    p.move(to: CGPoint(x: -42, y: -18))
                    p.addCurve(to: CGPoint(x: 34, y: -18), control1: CGPoint(x: -30, y: -45), control2: CGPoint(x: 17, y: -48))
                    p.addCurve(to: CGPoint(x: 76, y: -6), control1: CGPoint(x: 46, y: -29), control2: CGPoint(x: 72, y: -23))
                    p.addCurve(to: CGPoint(x: 135, y: 7), control1: CGPoint(x: 91, y: -9), control2: CGPoint(x: 101, y: 1))
                    p.addLine(to: CGPoint(x: 135, y: 28)); p.addLine(to: CGPoint(x: -35, y: 28)); p.closeSubpath()
                    g.addPath(p); g.clip()
                    g.drawLinearGradient(grad(["#e0c3ff45", "#acacf91c", "#6868ce00"]), start: CGPoint(x: 0, y: -39), end: CGPoint(x: 0, y: 26), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
                    g.restoreGState()
                }
                g.restoreGState()
            }
            // trăng lưỡi liềm
            let mx = 0.878 * W, my = h * 0.119, moon = min(15 * r, h * 0.045)
            shine(g, mx, my, moon * 4.4, "#89c9ff", 0.54)
            shine(g, mx, my, moon * 2.5, "#ffe6ac", 0.32)
            g.saveGState(); g.translateBy(x: mx, y: my); g.rotate(by: -0.44); g.scaleBy(x: moon, y: moon)
            let m = UIBezierPath(arcCenter: .zero, radius: 1, startAngle: -1.14, endAngle: 1.14, clockwise: false)
            m.addCurve(to: CGPoint(x: cos(1.14), y: -sin(1.14)), controlPoint1: CGPoint(x: -0.43, y: 0.59), controlPoint2: CGPoint(x: -0.43, y: -0.59))
            g.addPath(m.cgPath); g.clip()
            g.drawLinearGradient(grad(["#fffde5", "#fff2c8", "#ffda83"]), start: CGPoint(x: -0.6, y: -1), end: CGPoint(x: 0.45, y: 1), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            g.restoreGState()
            // ba lớp đồi
            for layer in 0..<3 {
                let z = h - CGFloat(116 - 25 * layer) * r
                let p = CGMutablePath(); p.move(to: CGPoint(x: 0, y: h + 1))
                var x: CGFloat = 0
                while x <= W + 2 {
                    let q = x / W
                    p.addLine(to: CGPoint(x: x, y: z + r * (13 * sin(q * 11 + CGFloat(layer) * 3.5) + 9 * sin(q * 5 - 0.6) + 40 * sin(q * .pi))))
                    x += 2
                }
                p.addLine(to: CGPoint(x: W, y: h + 1)); p.closeSubpath()
                g.saveGState(); g.addPath(p); g.clip()
                g.drawLinearGradient(grad([["#523d82", "#313968", "#163755"][layer], "#192f55"]), start: CGPoint(x: 0, y: z - 12 * r), end: CGPoint(x: 0, y: h), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
                g.restoreGState()
            }
        }
    }

    /** Mặt đất phủ từ chân trời xuống đáy, vũng sáng trước cửa, rặng cây hai bên, nhà. */
    private func veDat() -> UIImage? {
        renderer(W, H).image { c in
            let g = c.cgContext
            let land = CanhThang.LAND[realm] ?? CanhThang.LAND[0]!
            let span = H - top + 48 * r
            let locs: [CGFloat] = [0, 32 * r / span, 48 * r / span, min(0.95, (48 * r + (H - top) * 0.39) / span), 1]
            let gr = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [land[0] + "00", land[0] + "85", land[1], land[2], land[3]].map { DuongTG.hx($0) } as CFArray, locations: locs)!
            g.saveGState(); g.clip(to: CGRect(x: 0, y: top - 48 * r, width: W, height: span))
            g.drawLinearGradient(gr, start: CGPoint(x: 0, y: top - 48 * r), end: CGPoint(x: 0, y: H), options: [])
            g.restoreGState()
            let x = W / 2
            // vũng sáng ấm trước cửa
            g.saveGState(); g.translateBy(x: x, y: top); g.scaleBy(x: 1, y: 0.32)
            let pool = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: ["#ffbd607a", "#ffc46c25", "#ffb76300"].map { DuongTG.hx($0) } as CFArray, locations: [0, 0.54, 1])!
            g.drawRadialGradient(pool, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: W * 0.58, options: [])
            g.restoreGState()
            UIGraphicsPushContext(g)
            let u = r * 83
            if realm == 0 {
                // winGrove8: rặng bụi xanh hai bên nhà
                for side: CGFloat in [-1, 1] {
                    func at(_ id: String, _ dx: CGFloat, _ dy: CGFloat, _ h: CGFloat, _ rgb: [CGFloat]) {
                        dung(id, x + side * dx * r, top + dy * r, h * r, mirror: false, tint: rgb)
                    }
                    for n in 0..<5 { at("c1_0", 110 + CGFloat(n) * 51, 8, 84 + 21 * sin(CGFloat(n) * 3 + side), [0.34, 0.55, 0.66]) }
                    at("c1_0", 155, 12, 65, [0.41, 0.75, 0.72])
                    at("c1_6", 112, 9, 64, [0.54, 0.76, 0.75])
                    at("c1_3", 184, 12, 36, [0.65, 0.8, 1])
                    at("c1_2", 146, 5, side < 0 ? 47 : 39, [0.91, 0.82, 0.91])
                }
            } else {
                // themedGrove: ba lớp cây của thế giới, bên phải lật gương
                for side: CGFloat in [-1, 1] {
                    func stamp(_ w: Int, _ id: Int, _ off: CGFloat, _ h: CGFloat, _ shade: [CGFloat]) {
                        dung("world\(w)_\(id)", x + side * off * u, top + 0.06 * u, h * u, mirror: side > 0, tint: shade)
                    }
                    stamp(realm == 8 ? 2 : realm, 0, 1.86, side < 0 ? 1.51 : 1.26, [0.5, 0.52, 0.69])
                    stamp(realm, side < 0 ? 1 : 2, 1.59, side < 0 ? 0.77 : 0.65, [0.77, 0.76, 0.88])
                    stamp(realm, side < 0 ? 2 : 1, 1.16, 0.41, [0.86, 0.84, 0.92])
                }
            }
            // nhà: chân ngay mép trên thẻ
            let nk = Theme.nha(realm), rt = kit.ratio(nk)
            dung(nk, x, top + 4 * r + 0.05 * u, 2.45 / (rt > 0 ? rt : 1) * u, mirror: false, tint: [0.92, 0.90, 1])
            UIGraphicsPopContext()
        }
    }

    /** veNha của web trên nhà vẽ sẵn: hai cửa sổ ấm và cổng xoáy, đặt theo đúng chỗ ảnh nhà trong nền. */
    private func dungCong() {
        nhaL.sublayers?.forEach { $0.removeFromSuperlayer() }
        nhaL.frame = bounds
        let u = r * 83, chan = top + 4 * r + 0.05 * u
        func cuaSo(_ x: CGFloat, _ y: CGFloat, _ R: CGFloat, _ a: CGFloat) {
            let l = CALayer(); l.contents = CanhThang.warm; l.compositingFilter = "plusL"; l.opacity = Float(a)
            l.frame = CGRect(x: x - R, y: y - R, width: 2 * R, height: 2 * R); nhaL.addSublayer(l)
        }
        let c: CongXoay
        if realm == 0 {
            let oy = chan - 0.01 * u
            for x: CGFloat in [-0.706, 0.706] { cuaSo(W / 2 + x * u, oy - 0.85 * u, 0.46 * u, 0.614) }
            c = CongXoay(f: u, sang: 1, calm: calm); c.position = CGPoint(x: W / 2, y: oy)
        } else {
            let nk = Theme.nha(realm), rt = kit.ratio(nk), neo = CongXoay.NEO[realm] ?? CongXoay.NEO[2]!
            let h = 2.45 / (rt > 0 ? rt : 1) * u, w = h * rt, s = w / max(1, kit.px(nk).width)
            let P = CGPoint(x: W / 2 - w * kit.anchorX(nk) + neo[0] * s, y: chan - h + neo[1] * s), F = s / 0.00387
            for x in [-neo[2], neo[2]] { cuaSo(P.x + x * s, P.y - neo[3] * s, 112 * s, 0.715) }
            c = CongXoay(f: F, sang: 1, calm: calm); c.position = CGPoint(x: P.x, y: P.y + 0.09 * F)
            c.setAffineTransform(CGAffineTransform(scaleX: 0.765, y: 0.9))
        }
        nhaL.addSublayer(c); cong = c
    }

    private var nhuom: [String: UIImage] = [:]
    /** dung của bản web: ảnh k đứng chân tại (x, y), cao h, nhuộm nhân màu. */
    private func dung(_ k: String, _ x: CGFloat, _ y: CGFloat, _ h: CGFloat, mirror: Bool, tint: [CGFloat]) {
        let key = "\(k)|\(tint)"
        let im: UIImage? = nhuom[key] ?? kit.img(k).map { let i = $0.multiplied(.mul(tint)); nhuom[key] = i; return i }
        guard let img = im, let g = UIGraphicsGetCurrentContext() else { return }
        let w = h * kit.ratio(k), ax = kit.anchorX(k)
        g.saveGState(); g.translateBy(x: x, y: y); if mirror { g.scaleBy(x: -1, y: 1) }
        img.draw(in: CGRect(x: -w * ax, y: -h, width: w, height: h))
        g.restoreGState()
    }

    // ---------- vẽ mỗi khung hình ----------
    private static let STARS: [[CGFloat]] = {
        var s = RndW(7731)
        return (0..<98).map { _ in [s.f(), s.f(), s.f(), s.f() * 2 * .pi] }
    }()

    private func veTroiDong(_ g: CGContext) {
        guard W > 0 else { return }
        #if DEBUG
        let t0 = CACurrentMediaTime(); defer { doVe += CACurrentMediaTime() - t0 }
        #endif
        let k = ease(t / 0.48), sun = 0.4 + 0.6 * k
        g.interpolationQuality = .low
        // sao lấp lánh
        for s in CanhThang.STARS {
            let (a, b, z, ph) = (s[0], s[1], s[2], s[3])
            let X = W * a, Y = top * (0.025 + b * 0.7)
            if hypot(X - 0.878 * W, Y - top * 0.119) < r * 24 { continue }
            let pulse = 0.5 + 0.5 * cos(t * (1.2 + z * 1.6) + ph)
            let al = (0.29 + 0.67 * pulse) * (1 - 0.54 * b)
            if z > 0.88 {
                shine(g, X, Y, r * 8, "#c8e6ff", 0.36 * al)
                glint(g, X, Y, r * (1.1 + 2.05 * pulse), ph > 3 ? "#fff2af" : "#ebfaff", al)
            } else { oval(g, X, Y, r * (0.4 + z * 0.67), "#cfeaff", al) }
        }
        // sao băng mỗi 8,7 giây
        if !calm {
            let u = (t + 5.85).truncatingRemainder(dividingBy: 8.7) / 1.36
            if u < 1 {
                let x = W * (0.61 - 0.58 * u), y = top * (0.045 + 0.26 * u * u + 0.062 * u)
                let al = pow(sin(u * .pi), 1.3)
                let p = CGMutablePath(); p.move(to: CGPoint(x: x, y: y))
                p.addQuadCurve(to: CGPoint(x: x + W * 0.28, y: y - top * (0.02 + 0.22 * u)), control: CGPoint(x: x + W * 0.1, y: y - top * (0.016 + 0.085 * u)))
                g.saveGState(); g.setAlpha(al)
                g.addPath(p); g.setLineWidth(1.7 * r); g.setLineCap(.round); g.replacePathWithStrokedPath(); g.clip()
                g.drawLinearGradient(grad(["#fffad6", "#a8e6ffa1", "#9acaeb00"]), start: CGPoint(x: x, y: y), end: CGPoint(x: x + 0.25 * W, y: y - 0.09 * top), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
                g.restoreGState()
                shine(g, x, y, 11 * r, "#bdeaff", 0.85 * al)
                glint(g, x, y, 2.5 * r, "#fffde9", al)
            }
        }
        // victoryLights: quầng mặt trời và 27 hạt vàng bay vòng (hai quạt tia là lớp riêng)
        let cy = top - 101 * r   // quầng mặt trời là lớp nang
        g.interpolationQuality = .low
        for i in 0..<27 {
            let fi = CGFloat(i)
            let a = fi * 2.4 + t * (0.16 + 0.05 * CGFloat(i % 3)), R = 124 + 42 * sin(23 * fi + t * 0.55)
            let X = W / 2 + R * cos(a) * r, Y = cy + R * sin(a) * 0.9 * r
            let p = 0.5 + 0.5 * sin(t * 2.8 - fi * 7)
            let al = sun * p * 0.87
            shine(g, X, Y, 6 * r, "#ffcf61", 0.5 * al)
            if i % 4 == 0 { glint(g, X, Y, 2.5 * r, "#ffedb3", al) } else { oval(g, X, Y, r, "#fff7b2", al) }
        }
    }

    private func veTruoc(_ g: CGContext) {
        guard W > 0 else { return }
        #if DEBUG
        let t0 = CACurrentMediaTime(); defer { doVe += CACurrentMediaTime() - t0 }
        #endif
        let k = ease(t / 0.48)
        g.interpolationQuality = .low
        let x = W / 2, y = top + 4 * r, u = r * 83 * (0.966 + 0.034 * k)
        // hạt sáng bay lên từ rặng cây
        if realm == 0 {
            for side: CGFloat in [-1, 1] {
                for i in 0..<10 {
                    let fi = CGFloat(i)
                    let v = (fi * 0.618 + t * 0.155 + side + 1).truncatingRemainder(dividingBy: 1)
                    let X = x + side * (87 + fi * 11 + 6 * sin(fi * 23 + t)) * r, Y = top - (8 + v * 93) * r
                    let f = sin(.pi * v), rr = r * (1.25 + sin(fi + t) * 0.55)
                    shine(g, X, Y, rr * 7, "#ffd760", 0.78 * f)
                    oval(g, X, Y, rr, "#fff5ac", f)
                }
            }
        } else {
            for side: CGFloat in [-1, 1] {
                for i in 0..<9 {
                    let fi = CGFloat(i)
                    let v = (fi * 0.62 + t * 0.15 + side + 1).truncatingRemainder(dividingBy: 1)
                    let X = x + side * (1.03 + fi * 0.16 + 0.1 * sin(fi + t)) * u, Y = top + (-0.1 - v * 1.16) * u
                    let f = sin(v * .pi)
                    shine(g, X, Y, 0.09 * u, "#ffe49a", 0.6 * f)
                    oval(g, X, Y, 0.016 * u, "#ffedc0", f)
                }
            }
        }
        // quầng sáng quanh nhà và cửa (soft64 = .5 ở bản đêm) là hai lớp quangNha
        veDom(g, x, y, u)
        // chùm sao toả ra khi đạt 3 sao
        if !calm && stars >= 3 && t > 0.32 && t < 0.88 {
            let v = (t - 0.32) / (0.88 - 0.32), cy = top - 101 * r
            var i: CGFloat = 0
            while i < 13 {
                let a = -3.23 + i * 0.271, R = r * (64 + 142 * ease(v)) * (1 + 0.11 * sin(i * 37))
                glint(g, W / 2 + cos(a) * R, cy + R * sin(a) + 35 * v * v, sin(v * .pi) * 6, "#ffdf85", 1)
                i += 2
            }
        }
        // ánh sáng loé từ cửa lúc mở cảnh (thay cho lớp bloom64 của bản web)
        if !calm && t < 0.57 {
            let p = t / 0.57, cover = 1 - smooth(p / 0.68)
            if cover > 0.01 {
                let bl: [Int: [String]] = [0: ["#161e54", "#101632", "#7776bd"], 2: ["#103159", "#0c1739", "#4796be"], 4: ["#46245e", "#200f37", "#ce729c"], 6: ["#302b67", "#131634", "#887cd4"], 8: ["#482243", "#1b122e", "#d17663"]]
                let c = bl[realm] ?? bl[0]!
                let span = hypot(W * 0.53, H * 0.65), o = CGPoint(x: x, y: y - 0.6 * u)
                let gr = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: ["#ffdf98", "#eda976", c[2], c[0], c[1]].map { DuongTG.hx($0) } as CFArray, locations: [0, 0.095, 0.29, 0.68, 1])!
                g.saveGState(); g.setAlpha(cover * cover)
                g.drawRadialGradient(gr, startCenter: o, startRadius: 0, endCenter: o, endRadius: span, options: [.drawsAfterEndLocation])
                g.restoreGState()
            }
        }
    }

    /** Bụi đèn bay lên ở hai mép, dưới các nút (le = 1: mép trái, 0: mép phải). Vẽ trong dải hẹp, toạ độ dải bắt đầu ở (0 hoặc W - bw, top). */
    private func veBui(_ g: CGContext, _ le: Int) {
        guard W > 0 else { return }
        let ox = le == 1 ? 0 : W - 16 * r
        g.translateBy(x: -ox, y: -top); g.interpolationQuality = .low
        for j in 0..<16 where j % 2 == le {
            let fj = CGFloat(j)
            let f = (fj * 0.618 + (calm ? 0 : t * 0.023)).truncatingRemainder(dividingBy: 1)
            let a = (5 + 4 * cos(fj * 3.7 + t * 0.26)) * r
            let Y = top + (H - top) * (1 - f), X = j % 2 == 1 ? a : W - a
            let op = 0.32 * sin(f * .pi)
            shine(g, X, Y, 5.6 * r, "#ffd58c", op)
            oval(g, X, Y, 0.9 * r, "#ffde92", op)
        }
    }

    /** victoryPose: các đàn bay chung một vòng cung quanh mái nhà, mỗi đàn một pha. */
    private func pose(_ i: Int, _ m: Int, _ t: CGFloat) -> (X: CGFloat, Y: CGFloat, size: CGFloat, bank: CGFloat, look: CGFloat) {
        let order = m == 5 ? [1, 2, 3, 0, 4][i] : m == 4 ? [1, 2, 3, 0][i] : i
        let phase = (CGFloat(order) - CGFloat(m - 1) / 2) * 2 * .pi / CGFloat(m)
        let el = t - 1.15
        let q = phase + el * 0.77 + 0.083 * sin(el * 1.6 + phase) + 0.036 * sin(t * 2.1 + CGFloat(i))
        let s = sin(q), f = cos(q)
        let free = top - 180 * r
        let A = min(W * 0.5 - 43 * r, 186 * r)
        let X = W / 2 + A * s
        let arc: CGFloat = m > 3 ? 30 : 45
        let d = ((X - W / 2) / r - 54) / 48
        let Y = free * (0.524 - 0.264 * f) + r * (arc * s * s + 3.2 * sin(t * 3.5 + CGFloat(i) * 2) - 18 * exp(-d * d) * max(0, -f))
        let size = r * min(0.62, 2.21 / CGFloat(m)) * (1 - 0.072 * f)
        return (X, Y, size, f * 0.237 - 0.058 * sin(q * 2), f)
    }

    private lazy var canh: UIImage? = {
        guard let cb = kit.img("canh"), let cg = cb.cgImage, let half = cg.cropping(to: CGRect(x: cg.width / 2, y: 0, width: cg.width - cg.width / 2, height: cg.height)) else { return nil }
        return UIImage(cgImage: half)
    }()

    /** drawVictoryFlights: đàn bay ra từ cửa rồi lượn vòng, bụng rắc vệt sáng. */
    private func veDom(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ u: CGFloat) {
        let n = flies.count
        guard n > 0 else { return }
        struct Con { let i: Int, c: Int, X: CGFloat, Y: CGFloat, size: CGFloat, bank: CGFloat }
        var cons: [Con] = []
        for (i, c) in flies.enumerated() {
            let a = calm ? 1 : ease((t - 0.23 - CGFloat(i) * 0.036) / 0.54)
            if a <= 0 { continue }
            let p = pose(i, n, calm ? 1.15 : t)
            let rx: CGFloat = n == 1 ? 0 : (p.X - W * 0.5) / W * 2.3, ry = 2.47 - 0.25 * abs(rx)
            let X = (x + u * rx) * (1 - a) + p.X * a
            let Y = (y - u * ry) * (1 - a) + p.Y * a - 18 * r * sin(a * .pi)
            cons.append(Con(i: i, c: c, X: X, Y: Y, size: p.size * a, bank: p.bank))
            if calm || a < 0.92 { continue }
            let col = CanhThang.COLS[c % 6]
            for j in 0..<10 {
                let fj = CGFloat(j)
                let age = (t * 1.62 + fj * 0.1 + CGFloat(i) * 0.37).truncatingRemainder(dividingBy: 1)
                let then = t - age * 0.58
                if then < 0.56 + CGFloat(i) * 0.036 { continue }
                let pa = pose(i, n, then)
                let px = pa.X - 34 * pa.size * sin(pa.bank) + sin(fj * 35) * age * 9 * r
                let py = pa.Y + 36 * pa.size + age * r * (14 + 9 * cos(fj * 7))
                let power = pow(1 - age, 1.5), sz = r * (0.82 + 1.22 * power)
                shine(g, px, py, sz * 4.5, col, 0.85 * power)
                if j % 3 == 0 { glint(g, px, py, sz * 1.3, "#fffae2", power) } else { oval(g, px, py, sz * 0.67, "#fff4cf", power) }
            }
        }
        // ảnh đom đóm và cánh vẽ sẵn ở cỡ lớn nhất mà đàn đạt tới, mỗi khung chỉ thu nhỏ nhẹ
        let hMax = 100 * r * min(0.62, 2.21 / CGFloat(n)) * 1.08
        UIGraphicsPushContext(g)
        g.interpolationQuality = .low
        for o in cons.sorted(by: { $0.size < $1.size }) {
            let h = 100 * o.size
            let beat = calm ? 0.56 : 0.55 + 0.37 * sin((20.6 + CGFloat(o.i) * 0.73) * t + CGFloat(o.i) * 2)
            let ph = (t * 1.2 + CGFloat(o.i) * 1.71).truncatingRemainder(dividingBy: 4.2)
            let glow = calm ? 0.5 : 0.5 + 0.5 * sin(2.86 * t + CGFloat(o.i))
            g.saveGState(); g.translateBy(x: o.X, y: o.Y); g.rotate(by: o.bank)
            shine(g, 0, 34 * o.size, (43 + glow * 8) * o.size, CanhThang.COLS[o.c % 6], 0.65)
            if let wing = sprite("canh", canh, hMax * 1.22 * 0.5, hMax * 1.22 * 0.34) {
                let Wd = h * 1.22
                for sd: CGFloat in [-1, 1] {
                    g.saveGState(); g.translateBy(x: 0, y: -h * 0.03); g.scaleBy(x: sd, y: 1); g.rotate(by: -0.30 - 0.30 * beat)
                    wing.draw(in: CGRect(x: 0, y: -Wd * 0.17, width: Wd * 0.5, height: Wd * 0.34), blendMode: .normal, alpha: 0.68)
                    g.restoreGState()
                }
            }
            let kk = "dd\(COL[o.c % COL.count])\(calm ? 1 : ph > 4 ? 3 : ph > 2.4 ? 0 : 1)"  // web: phase>4 chớp mắt
            if let im = sprite(kk, kit.img(kk), hMax * kit.ratio(kk), hMax) {
                let w = h * kit.ratio(kk)
                im.draw(in: CGRect(x: -w * kit.anchorX(kk), y: -h / 2, width: w, height: h))
            }
            g.restoreGState()
        }
        UIGraphicsPopContext()
    }

    /** Ảnh src vẽ lại một lần ở cỡ w × h điểm (8 bit, đúng tỉ lệ màn hình), giữ trong bộ nhớ của cảnh. */
    private func sprite(_ k: String, _ src: UIImage?, _ w: CGFloat, _ h: CGFloat) -> UIImage? {
        let key = "\(k)@\(Int(w * 10))x\(Int(h * 10))"
        if let i = anh[key] { return i }
        guard let src = src, w >= 1, h >= 1 else { return nil }
        let f = UIGraphicsImageRendererFormat(); f.scale = min(UIScreen.main.scale, 2); f.opaque = false; f.preferredRange = .standard
        let i = UIGraphicsImageRenderer(size: CGSize(width: w, height: h), format: f).image { _ in src.draw(in: CGRect(x: 0, y: 0, width: w, height: h)) }
        anh[key] = i; return i
    }

    /** Ảnh quầng tròn vẽ sẵn (shine của bản web): màu c đục .75 ở tâm, .27 ở nửa bán kính, trong suốt ở mép. */
    private static var quangAnh: [String: CGImage] = [:]
    static func quang(_ c: String, _ px: Int) -> CGImage? {
        let k = "\(c)@\(px)"
        if let i = quangAnh[k] { return i }
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = false; f.preferredRange = .standard
        let s = CGFloat(px), p = CGPoint(x: s / 2, y: s / 2)
        let i = UIGraphicsImageRenderer(size: CGSize(width: s, height: s), format: f).image { ctx in
            let gr = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [c + "bf", c + "45", c + "00"].map { DuongTG.hx($0) } as CFArray, locations: [0, 0.5, 1])!
            ctx.cgContext.drawRadialGradient(gr, startCenter: p, startRadius: 0, endCenter: p, endRadius: s / 2, options: [])
        }.cgImage
        quangAnh[k] = i; return i
    }

    // ---------- công cụ vẽ (GP2 của bản web) ----------
    private static let COLS = ["#ff4b4f", "#66ed91", "#42b8ff", "#ffdc45", "#ff902c", "#c87aff"]
    private static var grads: [String: CGGradient] = [:]
    private func grad(_ cs: [String]) -> CGGradient {
        let k = cs.joined(separator: ",")
        if let g = CanhThang.grads[k] { return g }
        let n = cs.count
        let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: cs.map { DuongTG.hx($0) } as CFArray, locations: (0..<n).map { CGFloat($0) / CGFloat(max(1, n - 1)) })!
        CanhThang.grads[k] = g; return g
    }
    private func linFill(_ g: CGContext, _ rect: CGRect, _ a: CGPoint, _ b: CGPoint, _ cs: [String]) {
        g.saveGState(); g.clip(to: rect)
        g.drawLinearGradient(grad(cs), start: a, end: b, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        g.restoreGState()
    }
    /** shine: quầng tròn cộng sáng, màu c ở tâm (độ đục .75) mờ dần ra mép. */
    private func shine(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ c: String, _ a: CGFloat) {
        if a <= 0.004 || r <= 0 { return }
        guard let im = CanhThang.quang(c, r > 24 ? 128 : 48) else { return }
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
    static let GLINT: CGPath = {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 0, y: -1.5))
        p.addQuadCurve(to: CGPoint(x: 1, y: 0), control: CGPoint(x: 0.14, y: -0.16))
        p.addQuadCurve(to: CGPoint(x: 0, y: 1.5), control: CGPoint(x: 0.13, y: 0.17))
        p.addQuadCurve(to: CGPoint(x: -1, y: 0), control: CGPoint(x: -0.13, y: 0.17))
        p.addQuadCurve(to: CGPoint(x: 0, y: -1.5), control: CGPoint(x: -0.14, y: -0.16))
        p.closeSubpath(); return p
    }()
    /** glint62: ngôi sao bốn cánh nhọn. */
    private func glint(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ c: String, _ a: CGFloat) {
        if a <= 0.004 || r <= 0 { return }
        g.saveGState(); g.setAlpha(min(1, a)); g.translateBy(x: x, y: y); g.scaleBy(x: r, y: r)
        g.addPath(CanhThang.GLINT); g.setFillColor(DuongTG.hx(c)); g.fillPath()
        g.restoreGState()
    }
    private func ease(_ t: CGFloat) -> CGFloat { 1 - pow(1 - min(1, max(0, t)), 3) }
    private func smooth(_ p: CGFloat) -> CGFloat { let q = min(1, max(0, p)); return q * q * (3 - 2 * q) }

    // ---------- hai quạt tia (victoryFans) ----------
    // Bản web dùng conic gradient; ở đây tính từng điểm ảnh một lần rồi giữ trong bộ nhớ cho mọi lần thắng.
    // dùng chung với màn tải (ManTai vẽ sẵn ở luồng nền lúc mở app); static let khởi tạo một lần, an toàn giữa các luồng
    static let quat0: CGImage? = fan(11, [255, 207, 112])
    static let quat1: CGImage? = fan(7, [255, 202, 235])
    static func fan(_ n: Int, _ hue: [CGFloat]?) -> CGImage? {
        guard n > 0, let hue = hue else { return nil }
        let S = 384, half = CGFloat(S) / 2
        // các dải tia: mỗi dải 5 điểm dừng (vị trí theo vòng 0..1, độ đục)
        var bands: [[(CGFloat, CGFloat)]] = []
        for j in 0..<n {
            let fj = CGFloat(j)
            let a = (fj + 0.47 + 0.09 * sin(fj * 3)) / CGFloat(n)
            let w = (0.31 + 0.105 * sin(fj * 5)) / CGFloat(n)
            let s = 0.84 + 0.16 * sin(fj * 7)
            bands.append([(-1, 0), (-0.48, 0.18), (0, 0.74), (0.38, 0.29), (1, 0)].map { (a + $0.0 * w, $0.1 * s) })
        }
        let mask: [(CGFloat, CGFloat)] = [(0, 1), (0.25, 0xe8 / 255), (0.5, 0x6a / 255), (0.75, 0x1e / 255), (1, 0)]
        func lerp(_ st: [(CGFloat, CGFloat)], _ x: CGFloat) -> CGFloat {
            if x <= st[0].0 || x >= st[st.count - 1].0 { return 0 }
            for k in 1..<st.count where x <= st[k].0 {
                let (x0, y0) = st[k - 1], (x1, y1) = st[k]
                return y0 + (y1 - y0) * (x - x0) / max(1e-6, x1 - x0)
            }
            return 0
        }
        var px = [UInt8](repeating: 0, count: S * S * 4)
        for yy in 0..<S {
            for xx in 0..<S {
                let dx = CGFloat(xx) + 0.5 - half, dy = CGFloat(yy) + 0.5 - half
                let d = hypot(dx, dy) / half
                if d >= 1 { continue }
                var ang = atan2(dy, dx) / (2 * .pi); if ang < 0 { ang += 1 }
                var al: CGFloat = 0
                for b in bands where ang >= b[0].0 && ang <= b[4].0 { al = max(al, lerp(b, ang)) }
                if al <= 0 { continue }
                al *= lerp([(-0.001, 1)] + mask.dropFirst(), d)
                let o = (yy * S + xx) * 4
                // ảnh nhân sẵn độ đục (premultiplied)
                px[o] = UInt8(min(255, hue[0] * al)); px[o + 1] = UInt8(min(255, hue[1] * al)); px[o + 2] = UInt8(min(255, hue[2] * al)); px[o + 3] = UInt8(min(255, 255 * al))
            }
        }
        let ctx = CGContext(data: &px, width: S, height: S, bitsPerComponent: 8, bytesPerRow: S * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        return ctx?.makeImage()
    }

    // ---------- đo hiệu năng (chỉ bản Debug) ----------
    #if DEBUG
    private func ghiDo(_ dt: CFTimeInterval) {
        daGhi = true
        let fps = Double(doFrames) / dt
        let line = String(format: "%@ | máy %@ | thế giới %d | %d đàn | %.1f khung/giây | khung chậm nhất %.1f ms | vẽ trung bình %.2f ms/khung | vẽ sẵn %d lần | lọc tia %@ | thử tắt %d\n",
                          ISO8601DateFormatter().string(from: Date()), UIDevice.current.model + " " + maMay(), realm, flies.count, fps, doMax * 1000, doVe / Double(max(1, doFrames)) * 1000, doBake, quat[0].compositingFilter == nil ? "tắt" : "bật", thuTat)
        print("[CanhThang] " + line)
        if let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
            let f = dir.appendingPathComponent("fps-thang.txt")
            if let h = try? FileHandle(forWritingTo: f) { h.seekToEndOfFile(); h.write(line.data(using: .utf8)!); try? h.close() }
            else { try? line.write(to: f, atomically: true, encoding: .utf8) }
        }
    }
    private func maMay() -> String {
        var s = utsname(); uname(&s)
        return withUnsafeBytes(of: &s.machine) { String(decoding: $0.prefix(while: { $0 != 0 }), as: UTF8.self) }
    }
    #endif
}

/** View vẽ bằng một hàm, dùng cho hai lớp động. */
final class Ve: UIView {
    var ve: ((CGContext) -> Void)?
    /** Số điểm ảnh mỗi điểm muốn dùng. UIKit đặt lại contentScaleFactor theo màn hình khi view vào cửa sổ, nên đặt lại sau đó. */
    var tiLe: CGFloat? { didSet { if let t = tiLe { contentScaleFactor = t } } }
    override func didMoveToWindow() {
        super.didMoveToWindow()
        if let t = tiLe, contentScaleFactor != t { contentScaleFactor = t }
    }
    override func draw(_ rect: CGRect) { if let g = UIGraphicsGetCurrentContext() { ve?(g) } }
}

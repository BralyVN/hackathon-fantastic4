// Trang trí trên màn Home mới: chỗ đặt món trên bản đồ, khay chọn món ở đáy. Số đo theo Home 6 (bề ngang 390).
import UIKit

/** Vùng cuộn cho phép kéo ngay cả khi ngón tay bắt đầu trên một nút. */
final class CuonNut: UIScrollView { override func touchesShouldCancel(in view: UIView) -> Bool { true } }

/** Hình món, canh theo phần nhìn thấy của ảnh: vừa khung (chừa 4 mỗi bên), chân món chạm đáy khung. */
final class HinhMon: UIView {
    private static let bien = Res.json("vuon/bien.json") as? [String: [NSNumber]] ?? [:]
    private let anh = UIImageView(); private var k = ""
    init(_ art: GardenArt, _ k: String) { super.init(frame: .zero); isUserInteractionEnabled = false; addSubview(anh); dat(art, k) }
    required init?(coder: NSCoder) { fatalError() }
    func dat(_ art: GardenArt, _ k: String) { if k == self.k { return }; self.k = k; anh.image = art.mon(k); setNeedsLayout() }
    /// 1 đơn vị thiết kế = bao nhiêu điểm
    var u: CGFloat = 1
    override func layoutSubviews() {
        super.layoutSubviews()
        guard let b = HinhMon.bien[k]?.map({ CGFloat($0.doubleValue) }), b.count == 6 else { anh.frame = bounds; anh.contentMode = .scaleAspectFit; return }
        let W = bounds.width, H = bounds.height, s = min((W - 8 * u) / b[4], (H - 8 * u) / b[5])
        anh.frame = CGRect(x: (W - b[4] * s) / 2 - b[2] * s, y: H - 4 * u - (b[3] + b[5]) * s, width: b[0] * s, height: b[1] * s)
    }
}

/** Một chỗ đặt trên bản đồ: trống (dấu +), còn khoá (ổ khoá + "Màn N") hoặc đang có món. */
final class ChoDat: UIControl {
    enum Kieu: Equatable { case trong, khoa(Int), mon(String) }
    let khu: Int, j: Int
    var u: CGFloat = 1 { didSet { setNeedsDisplay() } }
    private(set) var kieu = Kieu.trong, sua = false, chon = false
    private var hinh: HinhMon?; private let art: GardenArt
    init(_ art: GardenArt, khu: Int, j: Int) { self.art = art; self.khu = khu; self.j = j; super.init(frame: .zero); isOpaque = false; backgroundColor = .clear; contentMode = .redraw; clipsToBounds = false; isAccessibilityElement = true; accessibilityTraits = .button }
    required init?(coder: NSCoder) { fatalError() }
    func dat(_ k: Kieu, sua: Bool, chon: Bool) {
        self.kieu = k; self.sua = sua; self.chon = chon
        if case .mon(let m) = k {
            if let h = hinh { h.dat(art, m) } else { let h = HinhMon(art, m); addSubview(h); hinh = h }
            accessibilityLabel = Chu.sub("do", m)
        } else { hinh?.removeFromSuperview(); hinh = nil; if case .khoa(let n) = k { accessibilityLabel = Chu.T("tt_mo", ["n": n]) } else { accessibilityLabel = Chu.T("tt_cho") } }
        setNeedsDisplay(); setNeedsLayout()
    }
    /// Chừa lề vẽ quầng sáng quanh chỗ trống và viền quanh món.
    static let LE: CGFloat = 16
    private var khung: CGRect { bounds.insetBy(dx: ChoDat.LE * u, dy: ChoDat.LE * u) }
    override func layoutSubviews() { super.layoutSubviews(); hinh?.u = u; hinh?.frame = khung }
    override func point(inside p: CGPoint, with e: UIEvent?) -> Bool { khung.contains(p) }
    override var isHighlighted: Bool { didSet { UIView.animate(withDuration: 0.12) { self.transform = self.isHighlighted ? CGAffineTransform(scaleX: 0.95, y: 0.95) : .identity } } }
    override func draw(_ rect: CGRect) {
        guard let c = UIGraphicsGetCurrentContext() else { return }
        let r = khung, cs = CGColorSpaceCreateDeviceRGB()
        func mau(_ h: String, _ a: CGFloat) -> CGColor { UIColor(hex: h).withAlphaComponent(a).cgColor }
        func toa(_ r: CGRect, _ y: CGFloat, _ m: [CGColor], _ l: [CGFloat]) {   // chuyển màu bầu dục tới góc xa nhất, như radial-gradient(ellipse)
            c.saveGState(); c.translateBy(x: r.midX, y: r.minY + r.height * y); c.scaleBy(x: r.width / 2 * 1.414, y: r.height * max(y, 1 - y) * 1.414)
            c.drawRadialGradient(CGGradient(colorsSpace: cs, colors: m as CFArray, locations: l)!, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 1, options: .drawsAfterEndLocation); c.restoreGState()
        }
        switch kieu {
        case .trong:
            c.saveGState(); c.setShadow(offset: .zero, blur: (chon ? 18 : 14) * u, color: mau(chon ? "#ffc454" : "#ffd678", chon ? 0.85 : 0.45))
            c.setStrokeColor(mau(chon ? "#fff3c0" : "#ffe2a0", chon ? 1 : 0.85)); let d = (chon ? 3 : 2) * u; c.setLineWidth(d); c.strokeEllipse(in: r.insetBy(dx: d / 2, dy: d / 2)); c.restoreGState()
            c.saveGState(); c.addEllipse(in: r); c.clip()
            if chon { toa(r, 0.5, [mau("#ffc454", 0.75), mau("#ffc454", 0.25)], [0, 0.7]) } else { toa(r, 0.55, [mau("#ffe2a0", 0.4), mau("#ffe2a0", 0.08), mau("#ffe2a0", 0)], [0, 0.65, 0.72]) }
            c.restoreGState()
            // dấu cộng vẽ tay cho cân đúng tâm
            c.setFillColor(UIColor(hex: chon ? "#58250e" : "#ffe2a0").cgColor)
            for z in [CGSize(width: 11, height: 3.4), CGSize(width: 3.4, height: 11)] { c.addPath(UIBezierPath(roundedRect: CGRect(x: r.midX - z.width * u / 2, y: r.midY - z.height * u / 2, width: z.width * u, height: z.height * u), cornerRadius: u).cgPath); c.fillPath() }
        case .khoa(let n):
            c.setFillColor(mau("#141c38", 0.67)); c.fillEllipse(in: r); c.setStrokeColor(mau("#a0aad2", 0.35)); c.setLineWidth(1.5 * u); c.strokeEllipse(in: r.insetBy(dx: 0.75 * u, dy: 0.75 * u))
            let m = UIColor(hex: "#dae2ff"), f = HomeMoi.chu(10 * u), s = Chu.T("man", ["n": n]) as NSString, co = s.size(withAttributes: [.font: f])
            let k = 13 * u / 24, x = r.midX - 6.5 * u, y = r.midY - (15 * u + co.height) / 2
            c.saveGState(); c.translateBy(x: x, y: y); c.scaleBy(x: k, y: k); c.setStrokeColor(m.cgColor); c.setLineWidth(2)
            c.addPath(UIBezierPath(roundedRect: CGRect(x: 5, y: 10, width: 14, height: 10), cornerRadius: 2.5).cgPath)
            c.move(to: CGPoint(x: 8, y: 10)); c.addLine(to: CGPoint(x: 8, y: 7.5)); c.addArc(center: CGPoint(x: 12, y: 7.5), radius: 4, startAngle: .pi, endAngle: 0, clockwise: false); c.addLine(to: CGPoint(x: 16, y: 10)); c.strokePath(); c.restoreGState()
            s.draw(at: CGPoint(x: r.midX - co.width / 2, y: y + 15 * u), withAttributes: [.font: f, .foregroundColor: m])
        case .mon:
            let b = CGRect(x: r.minX + r.width * 0.06, y: r.maxY + r.height * 0.02 - r.height * 0.21, width: r.width * 0.88, height: r.height * 0.21)
            c.saveGState(); c.translateBy(x: b.midX, y: b.midY); c.scaleBy(x: b.width / 2, y: b.height / 2)
            c.drawRadialGradient(CGGradient(colorsSpace: cs, colors: [mau("#021a17", 0.667), mau("#021a17", 0)] as CFArray, locations: [0, 1])!, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 1, options: []); c.restoreGState()
            guard sua else { return }
            let p = UIBezierPath(roundedRect: r, cornerRadius: 19 * u); c.setFillColor(chon ? mau("#ffd860", 0.13) : mau("#ffdf7c", 0.03)); c.addPath(p.cgPath); c.fillPath()
            if chon { c.setStrokeColor(UIColor(hex: "#ffc454").cgColor); c.setLineWidth(3 * u) } else { c.setStrokeColor(mau("#ffe2a0", 0.55)); c.setLineWidth(2 * u); c.setLineDash(phase: 0, lengths: [5 * u, 4 * u]) }
            c.addPath(p.cgPath); c.strokePath()
        }
    }
}

/** Khay chọn món ở đáy màn hình. */
final class KhayMon: UIView, UIScrollViewDelegate {
    struct The { let mon: Mon, nhan: String?, trangThai: Int, chon: Bool }   // 0 trong kho, 1 mua được, 2 thiếu hạt, 3 đã đặt
    var chamMon: (String) -> Void = { _ in }, xong: () -> Void = {}, cat: () -> Void = {}
    var cuon: () -> Void = {}
    func scrollViewDidScroll(_ s: UIScrollView) { moAnh(); cuon() }
    private func moAnh() { let r = ds.bounds.insetBy(dx: -dp(200), dy: 0); for t in the where t.frame.maxX > r.minX && t.frame.minX < r.maxX { t.hienAnh() } }
    /// Khung thẻ món k trong toạ độ của khay.
    func khungMon(_ k: String) -> CGRect? { the.first { $0.k == k }.map { ds.convert($0.frame, to: self) } }
    private let art: GardenArt
    private let nen = CAShapeLayer(), vien = CAShapeLayer(), dau = UILabel(), nho = UILabel(), vi = UIView(), giot = UIImageView(), so = UILabel()
    private let nut: GardenGoBtn, nutCat: GardenGoBtn, ds = CuonNut()
    private var the = [TheMon](), coCat = false
    init(_ art: GardenArt) {
        self.art = art
        var x: () -> Void = {}, c: () -> Void = {}
        nut = GardenGoBtn(art) { x() }; nutCat = GardenGoBtn(art) { c() }
        super.init(frame: .zero)
        x = { [weak self] in self?.xong() }; c = { [weak self] in self?.cat() }
        nen.fillColor = UIColor(hex: "#1b2550").cgColor; nen.shadowColor = UIColor.black.cgColor; nen.shadowOpacity = 0.45; nen.shadowRadius = 15; nen.shadowOffset = CGSize(width: 0, height: -10)
        vien.fillColor = nil; vien.strokeColor = UIColor(white: 1, alpha: 0.12).cgColor; vien.lineWidth = 1
        layer.addSublayer(nen); layer.addSublayer(vien)
        dau.font = HomeMoi.chu(dp(15)); dau.textColor = .white; dau.adjustsFontSizeToFitWidth = true; dau.minimumScaleFactor = 0.62; dau.baselineAdjustment = .alignCenters
        nho.font = HomeMoi.chu(dp(12)); nho.textColor = UIColor(hex: "#b8c3ef"); nho.adjustsFontSizeToFitWidth = true; nho.minimumScaleFactor = 0.7
        vi.backgroundColor = UIColor(hex: "#2a3670"); vi.layer.cornerRadius = dp(12); giot.image = art.giot; giot.contentMode = .scaleAspectFit; so.font = HomeMoi.chu(dp(15)); so.textColor = .white
        vi.addSubview(giot); vi.addSubview(so)
        nut.chu.font = HomeMoi.chu(dp(15)); nut.chu.text = Chu.T("xong"); nutCat.kieu(1, nil); nutCat.chu.font = HomeMoi.chu(dp(14))
        ds.showsHorizontalScrollIndicator = false; ds.alwaysBounceHorizontal = true; ds.clipsToBounds = false; ds.delegate = self
        for v in [dau, nho, vi, nut, ds, nutCat] as [UIView] { addSubview(v) }
    }
    required init?(coder: NSCoder) { fatalError() }
    static let CAO: CGFloat = 188
    func cao(_ day: CGFloat) -> CGFloat { dp(coCat ? KhayMon.CAO + 46 : KhayMon.CAO) + day }
    func nap(dau d: String, nho n: String, cho: Bool, suong s: Int, con: Int, the t: [The], cat: String?, giuCho: Bool) {
        dau.text = d; nho.text = n; nho.textColor = UIColor(hex: cho ? "#ffd978" : "#b8c3ef"); so.text = "\(s)"; coCat = cat != nil; nutCat.isHidden = cat == nil; nutCat.chu.text = cat; nutCat.accessibilityLabel = cat; nut.accessibilityLabel = Chu.T("xong"); nut.setNeedsLayout(); nutCat.setNeedsLayout()
        the.forEach { $0.removeFromSuperview() }
        the = t.map { x in let v = TheMon(art, x, thieu: max(0, x.mon.gia - con)); v.addTarget(self, action: #selector(bam(_:)), for: .touchUpInside); ds.addSubview(v); return v }
        if !giuCho { ds.contentOffset = .zero }
        setNeedsLayout()
    }
    @objc private func bam(_ v: TheMon) { chamMon(v.k) }
    override func layoutSubviews() {
        super.layoutSubviews()
        let W = bounds.width, r = min(W, dp(560)), x0 = (W - r) / 2
        let p = UIBezierPath(roundedRect: CGRect(x: 0, y: 0, width: W, height: bounds.height + dp(30)), byRoundingCorners: [.topLeft, .topRight], cornerRadii: CGSize(width: dp(24), height: dp(24))).cgPath
        CATransaction.begin(); CATransaction.setDisableActions(true); nen.path = p; nen.shadowPath = p; vien.path = p; CATransaction.commit()
        let nw = max(dp(66), ceil(nut.chu.sizeThatFits(CGSize(width: 300, height: 40)).width) + dp(26)), sw = ceil(so.sizeThatFits(CGSize(width: 200, height: 40)).width)
        nut.frame = CGRect(x: x0 + r - dp(14) - nw, y: dp(12), width: nw, height: dp(38))
        let vw = sw + dp(40); vi.frame = CGRect(x: nut.frame.minX - dp(8) - vw, y: dp(14), width: vw, height: dp(34))
        giot.frame = CGRect(x: dp(6), y: dp(7), width: dp(20), height: dp(20)); so.frame = CGRect(x: dp(30), y: 0, width: sw + 1, height: dp(34))
        let tw = vi.frame.minX - dp(8) - x0 - dp(14); dau.frame = CGRect(x: x0 + dp(14), y: dp(13), width: tw, height: dp(19)); nho.frame = CGRect(x: x0 + dp(14), y: dp(32), width: tw, height: dp(16))
        ds.frame = CGRect(x: 0, y: dp(62), width: W, height: dp(116))
        for (i, t) in the.enumerated() { t.frame = CGRect(x: x0 + dp(14) + CGFloat(i) * dp(94), y: 0, width: dp(86), height: dp(115.5)) }
        ds.contentSize = CGSize(width: x0 + dp(28) + CGFloat(the.count) * dp(94) - dp(8), height: ds.bounds.height)
        moAnh()
        nutCat.frame = CGRect(x: x0 + dp(14), y: dp(186), width: r - dp(28), height: dp(38))
    }
}

/** Một thẻ món trong khay. */
final class TheMon: UIControl {
    let k: String
    private let art: GardenArt
    /// Chỉ mở ảnh khi thẻ sắp lọt vào tầm nhìn: khay có gần 90 món.
    func hienAnh() { hinh.dat(art, k) }
    private let hinh: HinhMon, ten = UILabel(), gia = UILabel(), giot = UIImageView(), rieng = UILabel(), nen = CAGradientLayer(), coGiot: Bool
    init(_ art: GardenArt, _ t: KhayMon.The, thieu: Int) {
        k = t.mon.k; self.art = art; hinh = HinhMon(art, ""); coGiot = t.trangThai == 1
        super.init(frame: .zero)
        nen.colors = (t.chon ? ["#674d92", "#352654"] : ["#26326a", "#26326a"]).map { UIColor(hex: $0).cgColor }; nen.cornerRadius = dp(16)
        if t.chon { nen.borderColor = UIColor(hex: "#ffc454").cgColor; nen.borderWidth = dp(2.5) }
        layer.addSublayer(nen)
        ten.text = t.mon.ten; ten.font = HomeMoi.chu(dp(11.5)); ten.textColor = .white; ten.textAlignment = .center; ten.numberOfLines = 0
        gia.text = t.trangThai == 3 ? Chu.T("tt_dadat") : t.trangThai == 0 ? Chu.T("tt_kho") : t.trangThai == 2 ? Chu.T("tt_thieu", ["n": thieu]) : "\(t.mon.gia)"
        gia.font = HomeMoi.chu(dp(11.5)); gia.textAlignment = .center; gia.textColor = UIColor(hex: t.trangThai == 2 ? "#ffb3a0" : t.trangThai == 1 ? "#9fe0ff" : "#bff0c8"); gia.adjustsFontSizeToFitWidth = true; gia.minimumScaleFactor = 0.7
        giot.image = art.giot; giot.contentMode = .scaleAspectFit; giot.isHidden = !coGiot
        rieng.text = t.nhan; rieng.font = HomeMoi.chu(dp(9)); rieng.textColor = UIColor(hex: "#58250e"); rieng.backgroundColor = UIColor(hex: "#ffc454"); rieng.textAlignment = .center; rieng.layer.cornerRadius = dp(6); rieng.clipsToBounds = true; rieng.isHidden = t.nhan == nil
        for v in [hinh, ten, gia, giot, rieng] as [UIView] { v.isUserInteractionEnabled = false; addSubview(v) }
        alpha = t.trangThai == 2 ? 0.7 : 1
        isAccessibilityElement = true; accessibilityTraits = t.chon ? [.button, .selected] : .button; accessibilityLabel = "\(t.mon.ten), \(coGiot ? Chu.T("giamua", ["g": t.mon.gia]) : gia.text ?? "")"
    }
    required init?(coder: NSCoder) { fatalError() }
    override var isHighlighted: Bool { didSet { UIView.animate(withDuration: 0.1) { self.transform = self.isHighlighted ? CGAffineTransform(scaleX: 0.95, y: 0.95) : .identity } } }
    override func layoutSubviews() {
        super.layoutSubviews()
        let W = bounds.width; CATransaction.begin(); CATransaction.setDisableActions(true); nen.frame = bounds; CATransaction.commit()
        hinh.u = dp(1); hinh.frame = CGRect(x: (W - dp(70)) / 2, y: dp(6), width: dp(70), height: dp(58))
        // tối đa 2 dòng, không cắt giữa từ: tên dài thì thu nhỏ chữ
        var co: CGFloat = 11.5, th: CGFloat = 0
        while true {
            let f = HomeMoi.chu(dp(co)); ten.font = f; th = ceil(ten.sizeThatFits(CGSize(width: W - dp(8), height: 99)).height)
            let tu = (ten.text ?? "").split(separator: " ").map { ($0 as NSString).size(withAttributes: [.font: f]).width }.max() ?? 0
            if co <= 8 || (th <= dp(31) && tu <= W - dp(8)) { break }; co -= 0.5
        }
        ten.frame = CGRect(x: dp(4), y: dp(65), width: W - dp(8), height: th)
        let gw = min(W - dp(10), ceil(gia.sizeThatFits(CGSize(width: 200, height: 20)).width)), t = coGiot ? gw + dp(15) : gw, x = (W - t) / 2, y = ten.frame.maxY + dp(3)
        giot.frame = CGRect(x: x, y: y + dp(0.5), width: dp(13), height: dp(13)); gia.frame = CGRect(x: coGiot ? x + dp(15) : x, y: y, width: gw, height: dp(14))
        let rw = ceil(rieng.sizeThatFits(CGSize(width: 200, height: 20)).width) + dp(8); rieng.frame = CGRect(x: (W - rw) / 2, y: -dp(7), width: rw, height: dp(12))
    }
}

/** Bảng "Chọn khu" trượt lên từ đáy: 5 khu, số level đã thắng; khu chưa tới vẫn xem trước được. */
final class BangKhu: UIView {
    struct Dong { let anh: UIImage?, ten: String, xong: Int, mo: Bool, chon: Bool }
    var chon: (Int) -> Void = { _ in }
    private let nen = UIView(), tieu = UILabel(), dong = UIButton(type: .custom)
    private let cuon = CuonNut(); private var hang = [HangKhu]()
    init(_ ds: [Dong]) {
        super.init(frame: .zero)
        accessibilityViewIsModal = true; backgroundColor = UIColor(red: 4 / 255, green: 8 / 255, blue: 16 / 255, alpha: 0.6)
        let g = UITapGestureRecognizer(target: self, action: #selector(chamNgoai(_:))); g.cancelsTouchesInView = false; addGestureRecognizer(g)
        nen.backgroundColor = UIColor(hex: "#1b2550"); nen.layer.cornerRadius = dp(28); nen.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]; addSubview(nen)
        tieu.text = Chu.T("hk_chon"); tieu.font = HomeMoi.chu(dp(20)); tieu.textColor = .white; tieu.textAlignment = .center; tieu.accessibilityTraits = .header; nen.addSubview(tieu)
        dong.backgroundColor = UIColor(hex: "#33447d"); dong.layer.cornerRadius = dp(19); dong.accessibilityLabel = Chu.T("hk_dong")
        dong.setImage(UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: dp(14), weight: .black)), for: .normal); dong.tintColor = .white
        dong.addTarget(self, action: #selector(tat), for: .touchUpInside); nen.addSubview(dong)
        cuon.showsVerticalScrollIndicator = false; nen.addSubview(cuon)
        for (w, d) in ds.enumerated() { let h = HangKhu(d, w); h.tag = w; h.addTarget(self, action: #selector(bam(_:)), for: .touchUpInside); cuon.addSubview(h); hang.append(h) }
    }
    required init?(coder: NSCoder) { fatalError() }
    override func layoutSubviews() {
        super.layoutSubviews()
        let W = bounds.width, r = min(W, dp(560)), sa = safeAreaInsets.bottom, nd = dp(68) * CGFloat(hang.count) + dp(8) * CGFloat(hang.count - 1)
        let cao = min(bounds.height - safeAreaInsets.top - dp(20), dp(63) + nd + dp(18) + max(dp(6), sa))
        nen.bounds = CGRect(x: 0, y: 0, width: r, height: cao); nen.center = CGPoint(x: W / 2, y: bounds.height - cao / 2)
        tieu.frame = CGRect(x: dp(56), y: dp(20), width: r - dp(112), height: dp(27)); dong.frame = CGRect(x: r - dp(50), y: dp(10), width: dp(38), height: dp(38))
        // chừa 4 dp trên dưới cho viền vàng của khu đang xem
        cuon.frame = CGRect(x: 0, y: dp(59), width: r, height: cao - dp(59)); cuon.contentSize = CGSize(width: r, height: nd + dp(22) + max(dp(6), sa))
        for (i, h) in hang.enumerated() { h.frame = CGRect(x: dp(14), y: dp(4) + dp(76) * CGFloat(i), width: r - dp(28), height: dp(68)) }
    }
    func hien() {
        layoutIfNeeded(); UIAccessibility.post(notification: .screenChanged, argument: tieu)
        if UIAccessibility.isReduceMotionEnabled { return }
        alpha = 0; nen.transform = CGAffineTransform(translationX: 0, y: nen.bounds.height)
        UIView.animate(withDuration: 0.24, delay: 0, options: [.curveEaseOut, .allowUserInteraction]) { self.alpha = 1; self.nen.transform = .identity }
    }
    @objc private func tat() { isUserInteractionEnabled = false; UIView.animate(withDuration: 0.18, delay: 0, options: .allowUserInteraction, animations: { self.alpha = 0; self.nen.transform = CGAffineTransform(translationX: 0, y: self.nen.bounds.height * 0.4) }) { _ in self.removeFromSuperview() } }
    @objc private func chamNgoai(_ g: UITapGestureRecognizer) { if !nen.frame.contains(g.location(in: self)) { tat() } }
    @objc private func bam(_ h: HangKhu) { let w = h.tag; tat(); chon(w) }
    override func accessibilityPerformEscape() -> Bool { tat(); return true }

    final class HangKhu: UIControl {
        private let anh = UIImageView(), ten = UILabel(), man = UILabel(), so = UILabel(), vien = CAGradientLayer(), chon: Bool
        init(_ d: Dong, _ w: Int) {
            chon = d.chon
            super.init(frame: .zero)
            let mauChu = UIColor(hex: d.mo ? "#ffffff" : "#c2cce8")
            backgroundColor = UIColor(hex: d.mo ? "#26326a" : "#202a52"); layer.cornerRadius = dp(16)
            if d.chon { let v = CALayer(); v.name = "vien"; v.borderColor = UIColor(hex: "#ffc454").cgColor; v.borderWidth = dp(3); v.cornerRadius = dp(19); layer.addSublayer(v) }
            anh.image = d.anh; anh.contentMode = .scaleAspectFit
            ten.text = d.ten; ten.font = HomeMoi.chu(dp(17)); ten.textColor = mauChu; ten.adjustsFontSizeToFitWidth = true; ten.minimumScaleFactor = 0.7
            man.text = Chu.T("hk_cac", ["a": w * 20 + 1, "b": w * 20 + 20]); man.font = HomeMoi.chu(dp(13)); man.textColor = mauChu
            so.text = d.mo ? (d.xong == 20 ? "✓ " : "") + "\(d.xong)/20" : Chu.T("hk_xem"); so.font = HomeMoi.chu(dp(12)); so.textAlignment = .center
            so.textColor = UIColor(hex: !d.mo ? "#dae2ff" : d.xong == 20 ? "#fff5dc" : "#51250f")
            vien.colors = (!d.mo ? ["#161e42", "#161e42", "#161e42"] : d.xong == 20 ? ["#9681be", "#674d92", "#463168"] : ["#fff3bb", "#f9b547", "#dd781c"]).map { UIColor(hex: $0).cgColor }
            vien.locations = [0, 0.48, 1]; vien.cornerRadius = dp(13); layer.addSublayer(vien)
            for v in [anh, ten, man, so] as [UIView] { v.isUserInteractionEnabled = false; addSubview(v) }
            isAccessibilityElement = true; accessibilityTraits = d.chon ? [.button, .selected] : .button; accessibilityLabel = "\(d.ten), \(man.text ?? ""), \(so.text ?? "")"
        }
        required init?(coder: NSCoder) { fatalError() }
        override var isHighlighted: Bool { didSet { UIView.animate(withDuration: 0.1) { self.transform = self.isHighlighted ? CGAffineTransform(scaleX: 0.98, y: 0.98) : .identity } } }
        override func layoutSubviews() {
            super.layoutSubviews()
            let W = bounds.width, sw = ceil(so.sizeThatFits(CGSize(width: 300, height: 30)).width) + dp(18)
            anh.frame = CGRect(x: dp(12), y: dp(8), width: dp(52), height: dp(52)); so.frame = CGRect(x: W - dp(12) - sw, y: dp(21), width: sw, height: dp(26))
            ten.frame = CGRect(x: dp(76), y: dp(13), width: so.frame.minX - dp(84), height: dp(23)); man.frame = CGRect(x: dp(76), y: dp(36), width: so.frame.minX - dp(84), height: dp(18))
            CATransaction.begin(); CATransaction.setDisableActions(true); vien.frame = so.frame; layer.sublayers?.first { $0.name == "vien" }?.frame = bounds.insetBy(dx: -dp(3), dy: -dp(3)); CATransaction.commit()
        }
    }
}

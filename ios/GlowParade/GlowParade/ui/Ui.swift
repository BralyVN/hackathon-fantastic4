// Kiểu chữ, nút, bảng dùng chung cho mọi màn hình (chuyển từ ui/Ui.kt của app Android, viết lại bằng UIKit).
import UIKit

/** Thông tin một lần thắng màn, để khu vườn diễn cảnh thắp đèn. */
struct WinInfo { let i: Int; let stars: Int; let moi: Bool; let hoa: Bool; let reward: Reward }

/** Những gì các màn hình (khu vườn, bảng Cài đặt, thẻ...) dùng chung, do GameController cung cấp (giao diện App của bản Android). */
protocol AppHost: AnyObject {
    var kit: Kit { get }
    var sfx: Sfx { get }
    var progress: Progress { get }
    var levels: [LevelData] { get }
    /** Màn đang chơi (hoặc vừa chơi). */
    var current: Int { get }
    func haptic(_ style: String)
    /** Đóng mọi lớp phủ và vào chơi màn i. */
    func playLevel(_ i: Int)
    /** Mở khu vườn; thap != nil khi vừa thắng màn. */
    func openGarden(thap: WinInfo?)
    /** Đặt một lớp phủ toàn màn hình lên trên màn chơi (nil để đóng). */
    func showOverlay(_ v: UIView?)
    /** Hiện một bảng nhỏ giữa màn hình (nil để đóng). */
    func showCard(_ v: UIView?)
    /** Gọi sau khi đổi ngôn ngữ để mọi chữ đang hiện đổi theo. */
    func refreshTexts()
    /** Bảng Cài đặt: trạng thái công tắc "nhac", "hieu", "rung", "tb". */
    func caiDat(_ k: String) -> Bool
    func doiCaiDat(_ k: String, _ bat: Bool)
    /** Khu vườn đang mở. */
    func dangOVuon() -> Bool
    /** Mở cảnh giới thiệu toàn màn hình: -1 trang chọn ngôn ngữ, 1–4 bốn trang giới thiệu. */
    func moGioiThieu(_ trang: Int)
}

enum Ui {
    static let NIGHT = UIColor(rgb: 0x0E1530)
    static let GOLD = UIColor(rgb: 0xFFD86A)
    static let TEXT = UIColor(rgb: 0xECF0FF)
    static let SOFT = UIColor(rgb: 0xBEC6EB)
    static let WARN = UIColor(rgb: 0xFFAA96)
    static let INK = UIColor(rgb: 0x33261C)
    static let PAPER_TEXT = UIColor(rgb: 0xFFF3D2)
    static let WOOD_TEXT = UIColor(rgb: 0x3A2008)
    /** Chữ trên bảng chung (web: p #dee5ff, phụ #c9d2f2, nhấn #ffd77d). */
    static let CARD_TEXT = UIColor(hex: "#DEE5FF")
    static let CARD_SOFT = UIColor(hex: "#C9D2F2")
    static let CARD_GOLD = UIColor(hex: "#FFD77D")

    static var kit: Kit!

    /** Phông duy nhất của app: chữ hệ thống, đậm 900 (font-weight:900 của bản web). */
    static func font(_ size: CGFloat, bold: Bool = true) -> UIFont { UIFont.systemFont(ofSize: dp(size), weight: bold ? .black : .semibold) }

    static func text(_ size: CGFloat, bold: Bool = false, color: UIColor = TEXT, center: Bool = false, _ s: String = "") -> UILabel {
        let l = UILabel()
        l.font = font(size, bold: bold); l.textColor = color; l.text = s
        l.numberOfLines = 0
        if center { l.textAlignment = .center }
        return l
    }

    /** Bóng chữ kiểu setShadowLayer. */
    static func shadow(_ v: UIView, _ color: UIColor, dy: CGFloat, r: CGFloat = 0) {
        v.layer.shadowColor = color.cgColor; v.layer.shadowOpacity = 1; v.layer.shadowRadius = r; v.layer.shadowOffset = CGSize(width: 0, height: dy)
    }

    /** Ảnh co giãn chín mảnh: s mép cắt trong ảnh (điểm ảnh), b mép khi vẽ (dp). */
    static func slice(_ k: String, _ s: CGFloat, _ b: CGFloat) -> UIImage? {
        guard let i = kit.img(k), let cg = i.cgImage else { return nil }
        let sc = s / dp(b)
        return UIImage(cgImage: cg, scale: sc, orientation: .up).resizableImage(withCapInsets: UIEdgeInsets(top: dp(b), left: dp(b), bottom: dp(b), right: dp(b)), resizingMode: .stretch)
    }

    /** Bảng chung (F32): nền xanh đêm viền vàng, tiêu đề kem hai vạch sáng, các phần xếp dọc. Rộng do nơi đặt quyết định. */
    static func card(_ title: String?, _ parts: [UIView], gap: CGFloat = 10) -> Card {
        let c = Card()
        if let t = title { c.stack.addArrangedSubview(tieuDe8(t)); c.stack.setCustomSpacing(dp(gap), after: c.stack.arrangedSubviews.last!) }
        for v in parts { c.stack.addArrangedSubview(v) }
        c.stack.spacing = dp(gap)
        return c
    }

    /** Tiêu đề bảng chung: chữ kem #fff1c6 rất đậm, bóng nâu, hai vạch sáng. */
    static func tieuDe8(_ t: String, size: CGFloat = 22) -> UIView {
        let l = text(size, bold: true, color: UIColor(hex: "#FFF1C6"), center: true, t)
        shadow(l, UIColor(hex: "#75401C"), dy: dp(2))
        let h = UIStackView(arrangedSubviews: [Vach(lat: false), l, Vach(lat: true)])
        h.axis = .horizontal; h.alignment = .center; h.spacing = dp(9)
        for v in h.arrangedSubviews where v is Vach {
            v.widthAnchor.constraint(equalToConstant: dp(26)).isActive = true
            v.heightAnchor.constraint(equalToConstant: dp(11)).isActive = true
        }
        let w = UIView(); w.addSubview(h); h.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([h.centerXAnchor.constraint(equalTo: w.centerXAnchor), h.topAnchor.constraint(equalTo: w.topAnchor),
                                     h.bottomAnchor.constraint(equalTo: w.bottomAnchor), h.leadingAnchor.constraint(greaterThanOrEqualTo: w.leadingAnchor),
                                     h.trailingAnchor.constraint(lessThanOrEqualTo: w.trailingAnchor)])
        return w
    }

    /** Nút bảng chung: chính vàng, phụ tím; bo 15, cao 51. */
    static func nut(_ label: String, chinh: Bool, icon: String? = nil, on: @escaping () -> Void) -> Nut {
        Nut(label, kieu: chinh ? .vang : .tim, icon: icon, on: on)
    }
    /** Nút thẻ thắng: chính vàng mật ong (cao 60), phụ xanh đêm có biểu tượng nhà (cao 52). */
    static func nut62(_ label: String, chinh: Bool, icon: String = "inha", on: @escaping () -> Void) -> Nut {
        Nut(label, kieu: chinh ? .mat : .dem, icon: chinh ? nil : icon, on: on)
    }

    /** Hàng 3 sao ảnh, sao giữa to hơn (66 · 80 · 66). */
    static func saoHang(_ n: Int) -> UIView {
        let v = UIView()
        var x: CGFloat = 0
        for i in 0..<3 {
            let s = dp(i == 1 ? 80 : 66)
            let iv = UIImageView(image: kit.img(i < n ? "isao" : "isao0")); iv.contentMode = .scaleAspectFit
            iv.frame = CGRect(x: x, y: i == 1 ? 0 : dp(12), width: s, height: s); iv.tag = 100 + i
            v.addSubview(iv); x += s + dp(4)
        }
        v.translatesAutoresizingMaskIntoConstraints = false
        v.widthAnchor.constraint(equalToConstant: x - dp(4)).isActive = true
        v.heightAnchor.constraint(equalToConstant: dp(80)).isActive = true
        return center(v)
    }

    /** Viên thưởng hạt sương trên thẻ xanh đêm: giọt + "+n" (+ chữ nhỏ). */
    static func vien62(_ n: Int, phu: String? = nil) -> UIView {
        let h = UIStackView(); h.axis = .horizontal; h.alignment = .center; h.spacing = dp(5)
        let g = UIImageView(image: kit.img("giot")); g.contentMode = .scaleAspectFit
        g.widthAnchor.constraint(equalToConstant: dp(20)).isActive = true; g.heightAnchor.constraint(equalToConstant: dp(24)).isActive = true
        h.addArrangedSubview(g)
        h.addArrangedSubview(text(18, bold: true, color: UIColor(hex: "#DEF6FF"), "+\(n)"))
        if let p = phu { h.addArrangedSubview(text(12, bold: true, color: UIColor(hex: "#BACCF0"), p)) }
        let box = UIView(); box.backgroundColor = UIColor(hex: "#0F1A3A"); box.layer.cornerRadius = dp(19)
        box.layer.borderWidth = dp(1.5); box.layer.borderColor = UIColor(hex: "#D9A04E").cgColor
        box.addSubview(h); h.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([h.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: dp(14)), h.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -dp(17)),
                                     h.centerYAnchor.constraint(equalTo: box.centerYAnchor), box.heightAnchor.constraint(equalToConstant: dp(38))])
        return center(box)
    }

    /** Hình các đàn đom đóm (ảnh dd<màu>0). */
    static func danHinh(_ mau: [Int]) -> UIView {
        let h = UIStackView(); h.axis = .horizontal; h.spacing = dp(4); h.alignment = .center
        for c in mau {
            let iv = UIImageView(image: kit.img("dd\(COL[c])0")); iv.contentMode = .scaleAspectFit
            iv.widthAnchor.constraint(equalToConstant: dp(66)).isActive = true; iv.heightAnchor.constraint(equalToConstant: dp(64)).isActive = true
            h.addArrangedSubview(iv)
        }
        return center(h)
    }

    /** Đặt v vào giữa một khung rộng hết chiều ngang. */
    static func center(_ v: UIView) -> UIView {
        let w = UIView(); w.addSubview(v); v.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([v.centerXAnchor.constraint(equalTo: w.centerXAnchor), v.topAnchor.constraint(equalTo: w.topAnchor),
                                     v.bottomAnchor.constraint(equalTo: w.bottomAnchor), v.leadingAnchor.constraint(greaterThanOrEqualTo: w.leadingAnchor),
                                     v.trailingAnchor.constraint(lessThanOrEqualTo: w.trailingAnchor)])
        return w
    }

    /** Hàng ngang các view, chia đều bề ngang. */
    static func hangDeu(_ vs: [UIView], gap: CGFloat = 10) -> UIStackView {
        let h = UIStackView(arrangedSubviews: vs); h.axis = .horizontal; h.distribution = .fillEqually; h.spacing = dp(gap); h.alignment = .fill
        return h
    }
}

/** Khung bảng chung (khung8 của bản Android): viền vàng 2dp, nền quầng xanh đêm, vòng trong, bóng đáy. Nội dung xếp dọc trong `stack`. */
final class Card: UIView {
    let stack = UIStackView()
    /** Gọi khi người chơi bấm Back / chạm nền (nếu có). */
    var onBack: (() -> Void)?
    var r: CGFloat = dp(26)
    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false; backgroundColor = .clear; contentMode = .redraw
        stack.axis = .vertical; stack.alignment = .fill
        addSubview(stack); stack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: dp(23)), stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -dp(23)),
                                     stack.topAnchor.constraint(equalTo: topAnchor, constant: dp(22)), stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -dp(30))])
    }
    required init?(coder: NSCoder) { fatalError() }
    override func draw(_ rect: CGRect) {
        guard let c = UIGraphicsGetCurrentContext() else { return }
        let R = r, bw = dp(2)
        // bóng đáy #29172D
        var q = bounds; q.origin.y += dp(4); q.size.height -= dp(4)
        UIColor(hex: "#29172D").setFill(); UIBezierPath(roundedRect: q, cornerRadius: R).fill()
        q = bounds; q.size.height -= dp(4)
        // viền vàng chuyển màu
        c.saveGState(); UIBezierPath(roundedRect: q, cornerRadius: R).addClip()
        grad(c, ["#FFF4AB", "#D48C38", "#FFDA77", "#B66A26", "#FFCA64"], [0, 0.19, 0.51, 0.84, 1], from: CGPoint(x: 0, y: q.minY), to: CGPoint(x: 0, y: q.maxY))
        c.restoreGState()
        q = q.insetBy(dx: bw, dy: bw)
        c.saveGState(); UIBezierPath(roundedRect: q, cornerRadius: R - bw).addClip()
        let rr = max(q.width, q.height)
        let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: ["#32426B", "#1C294C", "#101936"].map { UIColor(hex: $0).cgColor } as CFArray, locations: [0, 0.44, 0.9])!
        c.drawRadialGradient(g, startCenter: CGPoint(x: q.midX, y: q.minY), startRadius: 0, endCenter: CGPoint(x: q.midX, y: q.minY), endRadius: rr * 0.9, options: .drawsAfterEndLocation)
        let g2 = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor.clear.cgColor, UIColor(hex: "#80080F2E").cgColor] as CFArray, locations: [0, 1])!
        c.drawLinearGradient(g2, start: CGPoint(x: 0, y: q.maxY - dp(14)), end: CGPoint(x: 0, y: q.maxY), options: [])
        c.restoreGState()
        q = q.insetBy(dx: dp(1.5), dy: dp(1.5))
        let p1 = UIBezierPath(roundedRect: q, cornerRadius: R - bw - dp(1.5)); p1.lineWidth = dp(3); UIColor(hex: "#0E1434").setStroke(); p1.stroke()
        q = q.insetBy(dx: dp(2), dy: dp(2))
        let p2 = UIBezierPath(roundedRect: q, cornerRadius: R - bw - dp(3.5)); p2.lineWidth = dp(1); UIColor(hex: "#78D0994C").setStroke(); p2.stroke()
    }
    private func grad(_ c: CGContext, _ hex: [String], _ loc: [CGFloat], from: CGPoint, to: CGPoint) {
        let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: hex.map { UIColor(hex: $0).cgColor } as CFArray, locations: loc)!
        c.drawLinearGradient(g, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }
}

/** Vạch sáng hai bên tiêu đề: mũi tên mảnh có sao 4 cánh. */
final class Vach: UIView {
    let lat: Bool
    init(lat: Bool) { self.lat = lat; super.init(frame: .zero); isOpaque = false; backgroundColor = .clear; translatesAutoresizingMaskIntoConstraints = false }
    required init?(coder: NSCoder) { fatalError() }
    override func draw(_ rect: CGRect) {
        guard let c = UIGraphicsGetCurrentContext() else { return }
        let w = bounds.width, h = bounds.height
        if lat { c.translateBy(x: w, y: 0); c.scaleBy(x: -1, y: 1) }
        let p = UIBezierPath()
        p.move(to: CGPoint(x: 0, y: h * 0.45)); p.addLine(to: CGPoint(x: w * 0.65, y: h * 0.40)); p.addLine(to: CGPoint(x: w * 0.79, y: 0))
        p.addLine(to: CGPoint(x: w * 0.88, y: h * 0.36)); p.addLine(to: CGPoint(x: w, y: h * 0.5)); p.addLine(to: CGPoint(x: w * 0.88, y: h * 0.64))
        p.addLine(to: CGPoint(x: w * 0.79, y: h)); p.addLine(to: CGPoint(x: w * 0.65, y: h * 0.60)); p.addLine(to: CGPoint(x: 0, y: h * 0.55)); p.close()
        p.addClip()
        let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor.clear.cgColor, UIColor(hex: "#FFCE73").cgColor, UIColor(hex: "#FFF0A4").cgColor] as CFArray, locations: [0, 0.8, 1])!
        c.drawLinearGradient(g, start: .zero, end: CGPoint(x: w, y: 0), options: [])
    }
}

/** Nút chữ có nền vẽ tay: vàng / tím (bảng chung), mật ong / xanh đêm (thẻ thắng). Có gờ đáy, nhún khi chạm. */
final class Nut: UIControl {
    enum Kieu { case vang, tim, mat, dem }
    let kieu: Kieu
    let label: UILabel
    private let on: () -> Void
    private var icon: UIImageView?

    init(_ t: String, kieu: Kieu, icon: String? = nil, on: @escaping () -> Void) {
        self.kieu = kieu; self.on = on
        let chu: UIColor, bong: UIColor, size: CGFloat
        switch kieu {
        case .vang: chu = UIColor(hex: "#58250E"); bong = UIColor(hex: "#FFECAA"); size = 17
        case .tim: chu = UIColor(hex: "#FFF8DF"); bong = UIColor(hex: "#372457"); size = 17
        case .mat: chu = UIColor(81, 42, 11); bong = UIColor(hex: "#FFE39F"); size = 19.4
        case .dem: chu = UIColor(255, 237, 192); bong = UIColor(11, 20, 52); size = 17.1
        }
        label = Ui.text(size, bold: true, color: chu, center: true, t)
        label.numberOfLines = 1; label.adjustsFontSizeToFitWidth = true; label.minimumScaleFactor = 0.6
        Ui.shadow(label, bong, dy: dp(1))
        super.init(frame: .zero)
        isOpaque = false; backgroundColor = .clear; contentMode = .redraw
        let h = UIStackView(); h.axis = .horizontal; h.alignment = .center; h.spacing = dp(6); h.isUserInteractionEnabled = false
        if let k = icon, let im = Ui.kit.img(k) {
            let iv = UIImageView(image: im); iv.contentMode = .scaleAspectFit
            iv.widthAnchor.constraint(equalToConstant: dp(22)).isActive = true; iv.heightAnchor.constraint(equalToConstant: dp(22)).isActive = true
            h.addArrangedSubview(iv); self.icon = iv
        }
        h.addArrangedSubview(label)
        addSubview(h); h.translatesAutoresizingMaskIntoConstraints = false
        let go = dp(kieu == .mat || kieu == .dem ? 4 : 3)
        NSLayoutConstraint.activate([h.centerXAnchor.constraint(equalTo: centerXAnchor), h.centerYAnchor.constraint(equalTo: centerYAnchor, constant: -go / 2),
                                     h.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: dp(10)),
                                     h.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -dp(10)),
                                     heightAnchor.constraint(equalToConstant: dp(kieu == .mat ? 60 : kieu == .dem ? 52 : 51))])
        addTarget(self, action: #selector(bam), for: .touchUpInside)
        accessibilityLabel = t; isAccessibilityElement = true; accessibilityTraits = .button
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func bam() { on() }
    override var isHighlighted: Bool { didSet { transform = isHighlighted ? CGAffineTransform(translationX: 0, y: dp(2)).scaledBy(x: 0.98, y: 0.98) : .identity } }
    override var isEnabled: Bool { didSet { alpha = isEnabled ? 1 : 0.5 } }

    override func draw(_ rect: CGRect) {
        guard let c = UIGraphicsGetCurrentContext() else { return }
        let thang = kieu == .mat || kieu == .dem
        let r = dp(thang ? 18 : 15), go = dp(thang ? 4 : 3)
        let gona: UIColor, mat: [UIColor], vien: UIColor
        switch kieu {
        case .vang: gona = UIColor(hex: "#863917"); mat = ["#FFD778", "#FBBE52", "#F9AC38", "#DF751E"].map { UIColor(hex: $0) }; vien = UIColor(hex: "#FFDF81")
        case .tim: gona = UIColor(hex: "#20163F"); mat = ["#8875BD", "#7562A9", "#685099", "#4B347B"].map { UIColor(hex: $0) }; vien = UIColor(hex: "#C8B5F7")
        case .mat: gona = UIColor(179, 102, 41); mat = [UIColor(255, 223, 131), UIColor(255, 185, 76)]; vien = UIColor(255, 198, 97)
        case .dem: gona = UIColor(16, 27, 60); mat = [UIColor(64, 85, 132), UIColor(48, 66, 111)]; vien = UIColor(86, 109, 155)
        }
        var q = bounds; q.origin.y += go; q.size.height -= go
        gona.setFill(); UIBezierPath(roundedRect: q, cornerRadius: r).fill()
        q = bounds; q.size.height -= go
        let p = UIBezierPath(roundedRect: q.insetBy(dx: 0.5, dy: 0.5), cornerRadius: r)
        c.saveGState(); p.addClip()
        let locs: [CGFloat] = mat.count == 4 ? [0, 0.33, 0.66, 1] : [0, 1]
        let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: mat.map { $0.cgColor } as CFArray, locations: locs)!
        c.drawLinearGradient(g, start: CGPoint(x: 0, y: q.minY), end: CGPoint(x: 0, y: q.maxY), options: [])
        if !thang {
            let b = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor(hex: "#39FFF9C8").cgColor, UIColor(hex: "#16FFF9E7").cgColor, UIColor.clear.cgColor] as CFArray, locations: [0, 0.42, 0.43])!
            c.drawLinearGradient(b, start: CGPoint(x: 0, y: q.minY), end: CGPoint(x: 0, y: q.maxY), options: [])
        }
        c.restoreGState()
        p.lineWidth = dp(thang ? 1 : 1.5); vien.setStroke(); p.stroke()
    }
}

/** Ô ảnh bấm được (nút biểu tượng trên thanh trên / dưới). */
final class NutAnh: UIControl {
    let iv = UIImageView()
    private let on: () -> Void
    init(_ img: UIImage?, desc: String, on: @escaping () -> Void) {
        self.on = on
        super.init(frame: .zero)
        iv.image = img; iv.contentMode = .scaleAspectFit; iv.isUserInteractionEnabled = false
        addSubview(iv)
        addTarget(self, action: #selector(bam), for: .touchUpInside)
        accessibilityLabel = desc; isAccessibilityElement = true; accessibilityTraits = .button
    }
    required init?(coder: NSCoder) { fatalError() }
    override func layoutSubviews() { super.layoutSubviews(); iv.frame = bounds }
    @objc private func bam() { on() }
    override var isHighlighted: Bool { didSet { transform = isHighlighted ? CGAffineTransform(scaleX: 0.92, y: 0.92) : .identity } }
}

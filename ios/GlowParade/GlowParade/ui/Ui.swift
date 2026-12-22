// Kiểu chữ, nút, bảng dùng chung cho mọi màn hình (chuyển từ ui/Ui.kt của app Android, viết lại bằng UIKit).
import UIKit

/** Thông tin một lần thắng màn, để khu vườn diễn cảnh thắp đèn. */
/// old: số sao tốt nhất của màn trước lần thắng này (0 nếu chưa thắng), để khu vườn diễn đúng số sao cũ.
struct WinInfo { let i: Int; let stars: Int; let moi: Bool; let hoa: Bool; let reward: Reward; var old: Int = 0 }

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
    /** Vẽ sẵn nền của màn i ở luồng nền (màn người chơi sắp bấm vào), để lúc vào không phải chờ. */
    func nauTruoc(_ i: Int)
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
    /** Mời bật lời nhắc chơi (tối đa 2 lần, tự bỏ qua khi chưa tới lượt). */
    func moiNhac()
    /** Mở cảnh giới thiệu toàn màn hình: -1 trang chọn ngôn ngữ, 1–4 bốn trang giới thiệu. */
    func moGioiThieu(_ trang: Int)
    /** Bảng Luật chơi mở từ khu vườn; dong: gọi mỗi khi xem thêm một thẻ mới. */
    func moLuatVuon(_ dong: @escaping () -> Void)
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
    /** Nút thẻ thắng: chính vàng (cao 60), phụ xanh đêm (cao 52); bản 21/12 bỏ biểu tượng trước chữ. */
    static func nut62(_ label: String, chinh: Bool, icon: String = "inha", on: @escaping () -> Void) -> Nut {
        Nut(label, kieu: chinh ? .mat : .dem, on: on)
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

    /** Giá bằng chữ (priceText8 của bản 21/12): "n hạt sương", số 1 dùng dạng số ít ("1 dewdrop"); khoảng trắng không ngắt dòng. */
    static func giaChu(_ n: Int) -> String { "\(n)\u{00A0}" + (n == 1 ? Chu.T("giot1") : Chu.T("hat").lowercased()) }

    /** Hàng ngang các view, chia đều bề ngang. */
    static func hangDeu(_ vs: [UIView], gap: CGFloat = 10) -> UIStackView {
        let h = UIStackView(arrangedSubviews: vs); h.axis = .horizontal; h.distribution = .fillEqually; h.spacing = dp(gap); h.alignment = .fill
        return h
    }
}

/** Khung bảng chung (bản 21/12 "một viền mảnh"): viền 1 #ffda8bb8, nền quầng xanh đêm #32426b → #1c294c 44% → #101936 90%,
 *  ánh trong mép trên #fff3d60d, bóng 0 10 28 #03051b80. Nội dung xếp dọc trong `stack`. */
final class Card: UIView {
    let stack = UIStackView()
    /** Gọi khi người chơi bấm Back / chạm nền (nếu có). */
    var onBack: (() -> Void)?
    var r: CGFloat = dp(26)
    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false; backgroundColor = .clear; contentMode = .redraw
        layer.shadowColor = UIColor(hex: "#03051b").cgColor; layer.shadowOpacity = 0.5; layer.shadowRadius = 14; layer.shadowOffset = CGSize(width: 0, height: 10)
        stack.axis = .vertical; stack.alignment = .fill
        addSubview(stack); stack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: dp(23)), stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -dp(23)),
                                     stack.topAnchor.constraint(equalTo: topAnchor, constant: dp(22)), stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -dp(26))])
    }
    required init?(coder: NSCoder) { fatalError() }
    override func layoutSubviews() { super.layoutSubviews(); layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: r).cgPath }
    override func draw(_ rect: CGRect) { Card.ve(bounds, r: r) }
    /** Vẽ mặt bảng chung vào khung q (dùng lại cho thẻ khác). */
    static func ve(_ q: CGRect, r R: CGFloat) {
        guard let c = UIGraphicsGetCurrentContext() else { return }
        let p = UIBezierPath(roundedRect: q.insetBy(dx: 0.5, dy: 0.5), cornerRadius: R)
        c.saveGState(); p.addClip()
        let rr = max(q.width, q.height)
        let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: ["#32426B", "#1C294C", "#101936"].map { UIColor(hex: $0).cgColor } as CFArray, locations: [0, 0.44, 0.9])!
        c.drawRadialGradient(g, startCenter: CGPoint(x: q.midX, y: q.minY), startRadius: 0, endCenter: CGPoint(x: q.midX, y: q.minY), endRadius: rr * 0.9, options: .drawsAfterEndLocation)
        Card.anhTrong(c, q)
        c.restoreGState()
        p.lineWidth = 1; UIColor(hex: "#B8FFDA8B").setStroke(); p.stroke()
    }
    /** inset 0 4px 12px #fff3d60d: dải sáng rất nhẹ ở mép trên. */
    static func anhTrong(_ c: CGContext, _ q: CGRect) {
        let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor(hex: "#0DFFF3D6").cgColor, UIColor(hex: "#00FFF3D6").cgColor] as CFArray, locations: [0, 1])!
        c.drawLinearGradient(g, start: CGPoint(x: 0, y: q.minY), end: CGPoint(x: 0, y: q.minY + 16), options: [])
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

/** Nút chữ có nền vẽ tay: vàng / tím (bảng chung), vàng lớn / xanh đêm (thẻ thắng). Bản 21/12: bỏ viền và lớp bóng kính,
 *  chỉ còn mặt màu, ánh trong 0 3 5 #fffde24d, gờ đáy 3 điểm (nhấn: 1) và bóng mờ 0 5 8 #05081c55; không có biểu tượng trước chữ. */
final class Nut: UIControl {
    enum Kieu { case vang, tim, mat, dem }
    let kieu: Kieu
    let label: UILabel
    private let on: () -> Void

    init(_ t: String, kieu: Kieu, icon: String? = nil, on: @escaping () -> Void) {
        self.kieu = kieu; self.on = on
        let chu: UIColor, bong: UIColor, size: CGFloat
        switch kieu {
        case .vang: chu = UIColor(hex: "#58250E"); bong = UIColor(hex: "#FFECAA"); size = 17
        case .tim: chu = UIColor(hex: "#FFF8DF"); bong = UIColor(hex: "#372457"); size = 17
        case .mat: chu = UIColor(hex: "#58250E"); bong = UIColor(hex: "#FFECAA"); size = 19.4
        case .dem: chu = UIColor(255, 237, 192); bong = UIColor(11, 20, 52); size = 17.1
        }
        label = Ui.text(size, bold: true, color: chu, center: true, t)
        label.numberOfLines = 1; label.adjustsFontSizeToFitWidth = true; label.minimumScaleFactor = 0.6
        Ui.shadow(label, bong, dy: dp(1))
        super.init(frame: .zero)
        isOpaque = false; backgroundColor = .clear; contentMode = .redraw
        layer.shadowColor = UIColor(hex: "#05081c").cgColor; layer.shadowOpacity = 0.33; layer.shadowRadius = 4; layer.shadowOffset = CGSize(width: 0, height: 5)
        let h = UIStackView(); h.axis = .horizontal; h.alignment = .center; h.spacing = 8; h.isUserInteractionEnabled = false
        // §3.2: biểu tượng trước chữ (icon) đã bỏ, tham số giữ lại cho chỗ gọi cũ
        h.addArrangedSubview(label)
        addSubview(h); h.translatesAutoresizingMaskIntoConstraints = false
        let go = Nut.GO
        NSLayoutConstraint.activate([h.centerXAnchor.constraint(equalTo: centerXAnchor), h.centerYAnchor.constraint(equalTo: centerYAnchor, constant: -go / 2),
                                     h.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: dp(10)),
                                     h.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -dp(10)),
                                     heightAnchor.constraint(equalToConstant: dp(kieu == .mat ? 60 : kieu == .dem ? 52 : 51))])
        addTarget(self, action: #selector(bam), for: .touchUpInside)
        accessibilityLabel = t; isAccessibilityElement = true; accessibilityTraits = .button
    }
    required init?(coder: NSCoder) { fatalError() }
    static let GO: CGFloat = 3
    @objc private func bam() { on() }
    override var isHighlighted: Bool {
        didSet {
            if isHighlighted == oldValue { return }
            transform = isHighlighted ? CGAffineTransform(translationX: 0, y: 2).scaledBy(x: 0.985, y: 0.985) : .identity
            layer.shadowOpacity = isHighlighted ? 0 : 0.33
            setNeedsDisplay()
        }
    }
    override var isEnabled: Bool { didSet { alpha = isEnabled ? 1 : 0.5 } }
    override func layoutSubviews() { super.layoutSubviews(); layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: dp(15)).cgPath }

    override func draw(_ rect: CGRect) { if let c = UIGraphicsGetCurrentContext() { Nut.ve(c, bounds, kieu, nhan: isHighlighted) } }
    /** Vẽ mặt nút (dùng chung với nút dưới của khu vườn). tat: mặt xám mờ của nút không bấm được. */
    static func ve(_ c: CGContext, _ bounds: CGRect, _ kieu: Kieu, nhan isHighlighted: Bool, tat: Bool = false) {
        let r = dp(15), go = Nut.GO
        var gona: UIColor, mat: [UIColor], loc: [CGFloat]
        var quang: (UIColor, CGFloat, CGFloat, CGFloat)? = nil   // radial ánh ở trên: màu, tâm x, rộng, cao
        switch kieu {
        case .vang, .mat:
            gona = UIColor(hex: "#863917"); mat = ["#FFD778", "#F9AC38", "#DF751E"].map { UIColor(hex: $0) }; loc = [0, 0.72, 1]
            quang = (UIColor(hex: "#FFF4B0"), 0.45, 0.62, 0.36)
        case .tim:
            gona = UIColor(hex: "#251646"); mat = ["#8875BD", "#685099", "#4B347B"].map { UIColor(hex: $0) }; loc = [0, 0.66, 1]
            quang = (UIColor(hex: "#7AAF98DB"), 0.45, 0.55, 0.49)
        case .dem: gona = UIColor(16, 27, 60); mat = [UIColor(64, 85, 132), UIColor(48, 66, 111)]; loc = [0, 1]
        }
        if tat { gona = gona.nhat(0.35); mat = mat.map { $0.nhat(0.35) }; quang = quang.map { ($0.0.nhat(0.35), $0.1, $0.2, $0.3) } }
        let len = isHighlighted ? CGFloat(1) : go
        var q = bounds; q.size.height -= go
        gona.setFill(); UIBezierPath(roundedRect: q.offsetBy(dx: 0, dy: len), cornerRadius: r).fill()
        let p = UIBezierPath(roundedRect: q, cornerRadius: r)
        c.saveGState(); p.addClip()
        let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: mat.map { $0.cgColor } as CFArray, locations: loc)!
        c.drawLinearGradient(g, start: CGPoint(x: 0, y: q.minY), end: CGPoint(x: 0, y: q.maxY), options: [])
        if let (m, cx, rw, rh) = quang {
            c.saveGState(); c.translateBy(x: q.minX + q.width * cx, y: q.minY + q.height * 0.05); c.scaleBy(x: q.width * rw, y: q.height * rh)
            let gq = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [m.cgColor, m.withAlphaComponent(0).cgColor] as CFArray, locations: [0, 1])!
            c.drawRadialGradient(gq, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 1, options: []); c.restoreGState()
        }
        let a = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor(hex: isHighlighted ? "#38241120" : "#4DFFFDE2").cgColor, UIColor(hex: isHighlighted ? "#00241120" : "#00FFFDE2").cgColor] as CFArray, locations: [0, 1])!
        c.drawLinearGradient(a, start: CGPoint(x: 0, y: q.minY), end: CGPoint(x: 0, y: q.minY + 6), options: [])
        c.restoreGState()
    }
}

/** Riêng phần nền của Nut, cho nút tự xếp chữ (nút dưới khu vườn, nút của bảng trang trí). */
final class NutNen: UIView {
    var kieu: Nut.Kieu { didSet { if kieu != oldValue { setNeedsDisplay() } } }
    var nhan = false { didSet { if nhan != oldValue { layer.shadowOpacity = nhan ? 0 : 0.33; setNeedsDisplay() } } }
    var tat = false { didSet { if tat != oldValue { alpha = tat ? 0.75 : 1; setNeedsDisplay() } } }
    init(_ k: Nut.Kieu) {
        kieu = k
        super.init(frame: .zero)
        isOpaque = false; backgroundColor = .clear; contentMode = .redraw; isUserInteractionEnabled = false
        layer.shadowColor = UIColor(hex: "#05081c").cgColor; layer.shadowOpacity = 0.33; layer.shadowRadius = 4; layer.shadowOffset = CGSize(width: 0, height: 5)
    }
    required init?(coder: NSCoder) { fatalError() }
    override func layoutSubviews() { super.layoutSubviews(); layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: dp(15)).cgPath }
    override func draw(_ rect: CGRect) { if let c = UIGraphicsGetCurrentContext() { Nut.ve(c, bounds, kieu, nhan: nhan, tat: tat) } }
}

extension UIColor {
    /** Bớt màu: s = 1 giữ nguyên, 0 thành xám (saturate của CSS). */
    func nhat(_ s: CGFloat) -> UIColor {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)
        let y = 0.213 * r + 0.715 * g + 0.072 * b
        return UIColor(red: y + (r - y) * s, green: y + (g - y) * s, blue: y + (b - y) * s, alpha: a)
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

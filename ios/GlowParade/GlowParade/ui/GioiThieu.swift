// Trang chọn ngôn ngữ có cảnh và 4 trang giới thiệu (mục 16 của danh sách hiệu ứng), chuyển từ bản web
// demos/ban-app-21-12/game.html (#firstLight: goto, labels, draw, welcome, lost, match, homecoming, garden, finish).
// Mở từ Cài đặt: hàng Ngôn ngữ mở trang chọn ngôn ngữ (-1), hàng "Xem lại phần giới thiệu" mở trang 1; xong thì về đúng chỗ cũ.
// Khung cảnh 390 × 790 của web kéo giãn ra cả màn hình như bản web; nền là ảnh vẽ sẵn assets/mo/obnen0–4 (đúng makeScene của web).
// Nhà nấm, hạt vàng, sao, đom đóm, đèn, đồ trang trí là lớp Core Animation (mỗi khung chỉ đặt lại vị trí, không vẽ lại);
// vệt sáng, chùm sao nổ, vòng sáng lan, mũi tên dẫn đường vẽ bằng CoreGraphics trên một lớp riêng, chỉ vẽ lại khi đang có.

import UIKit
import CoreImage

final class GioiThieu: UIView {
    /** Gọi khi cảnh đã tắt hẳn (sau 0,39 giây mờ dần). */
    var xong: (() -> Void)?
    /** Đang có tiếng không, và đổi tiếng (trả về trạng thái mới): nút loa ở góc phải. */
    var coAm: (() -> Bool)? { didSet { chu() } }
    var doiAm: (() -> Bool)?

    fileprivate static let COLS = ["#ff4b4f", "#66ed91", "#42b8ff", "#ffdc45", "#ff902c", "#c87aff"]
    /** Nhà nấm của từng trang: x, chân y, rộng (scenes của web, khung 390 × 790). */
    private static let NHA: [(CGFloat, CGFloat, CGFloat)] = [(195, 405, 152), (267, 272, 88), (195, 238, 118), (195, 356, 213), (195, 259, 143)]
    private static let NR: CGFloat = 2.45
    /** Đơn vị ô của bàn tay, vòng sáng và lỗ soi trang 2 (guideUnit của web). */
    private static let GU: CGFloat = 55
    /** Chữ riêng của phần giới thiệu (wording của web): 4 tên trang, 4 nhãn nút; tiếng Việt có thêm 4 câu dưới tên trang. */
    private static let WORD: [String: [String]] = [
        "vi": ["Lạc giữa đêm", "Thắp đèn cùng màu", "Về nhà thôi!", "Khu vườn của bạn", "Chạm vào đèn", "Quay lại", "Đèn đỏ", "Đèn xanh dương",
               "Giúp đàn đom đóm tìm đường về nhà nhé!", "Chạm vào đèn để gọi đom đóm cùng màu bay tới.", "Dẫn cả đàn qua cửa nhà nấm để thắng màn chơi.", "Dùng hạt sương kiếm được để trang trí vườn."],
        "en": ["Lost in the dark", "Match the colors", "Home at last!", "Your garden", "Light a lantern", "Back", "Red lantern", "Blue lantern"],
        "fr": ["Perdus dans la nuit", "La bonne couleur", "À la maison !", "Ton jardin", "Allumer", "Retour", "Lanterne rouge", "Lanterne bleue"],
        "es": ["Perdidas en la noche", "El mismo color", "¡A casa!", "Tu jardín", "Encender", "Volver", "Farol rojo", "Farol azul"],
        "hi": ["अँधेरी रात", "रंग मिलाएँ", "घर चलें!", "आपका बगीचा", "लालटेन जलाएँ", "वापस", "लाल लालटेन", "नीली लालटेन"]]

    private let kit: Kit
    private let sfx: Sfx
    private let calm = UIAccessibility.isReduceMotionEnabled
    private var page = 1
    private var begin: CFTimeInterval = 0
    private var age: CGFloat = 0
    private var prev: CGFloat = -1
    private var lit: [CGFloat?] = [nil, nil]
    private var done = false
    private var link: CADisplayLink?

    // ---------- cảnh ----------
    private let canhV = UIView()
    /** iPad: ảnh nền lật gương nối hai bên cảnh. */
    private let nenBen = [UIImageView(), UIImageView()]
    /** Khung cảnh 390 × 790 trên màn: iPhone là cả màn, iPad nằm giữa. */
    private var rongC: CGFloat { Dp.rongCanh(bounds.size) }
    private var lechC: CGFloat { (bounds.width - rongC) / 2 }
    private let nen = UIImageView()
    private let duoiV = UIView(), trenV = UIView()
    private let san = CALayer(), tren = CALayer()          // khung 390 × 790, kéo giãn ra cả màn hình
    private let nhaG = CALayer(), domG = CALayer(), noiG = CALayer()
    private let fx = Ve()
    private var fxCo = false, tFx: CGFloat = 0
    private let toi = UIView()                             // lớp tối của trang chọn ngôn ngữ
    private var nenAnh: [Int: UIImage] = [:]
    // nhà nấm
    private var nhaQuang: CALayer?, cuaSo: [CALayer] = [], cong: CongXoay?
    private var nhaSang: CGFloat = 0.81, nhaF: CGFloat = 1
    // từng trang
    private var bos: [Bo] = [], bongs: [CALayer] = []
    private var hoi: [CALayer] = []
    private var den: [(goc: CALayer, sang: CALayer, quang: [CALayer])] = []
    private var mats: [CALayer] = [], vong: [CAShapeLayer] = [], vongAn: CAShapeLayer?, tay: CALayer?
    private var giots: [CALayer] = [], dos: [CALayer] = [], bongDo: [CALayer] = []
    private var tim: CALayer?

    // ---------- giao diện ----------
    private var boQua: Nut!, loa: Nut!, tiep: Nut!
    private let loaAnh = UIImageView()
    private let chuV = UIView(), h2 = UILabel(), p = UILabel()
    private let buoc = UIView()
    private var buocs: [UIControl] = [], chams: [CAGradientLayer] = []
    private var denNut: [UIButton] = []
    private var bang: Card?, bangRong: NSLayoutConstraint?
    private var ngus: [Nut] = []
    private let ongV = UIView()
    private var ong: Bo?

    init(kit: Kit, sfx: Sfx, trang: Int) {
        self.kit = kit; self.sfx = sfx
        super.init(frame: CGRect(origin: .zero, size: Dp.man))
        backgroundColor = UIColor(hex: "#0B142C")
        accessibilityViewIsModal = true

        addSubview(canhV)
        canhV.isUserInteractionEnabled = false
        nen.contentMode = .scaleToFill
        canhV.addSubview(nen)
        for v in nenBen { v.contentMode = .scaleToFill; v.isHidden = true; canhV.addSubview(v) }
        for v in [duoiV, trenV] { v.isUserInteractionEnabled = false; v.backgroundColor = .clear }
        canhV.addSubview(duoiV)
        fx.isOpaque = false; fx.backgroundColor = .clear; fx.isUserInteractionEnabled = false
        fx.tiLe = Net.sc
        fx.layer.contentsFormat = .RGBA8Uint
        fx.ve = { [weak self] g in self?.veFx(g) }
        canhV.addSubview(fx); canhV.addSubview(trenV)
        for l in [san, tren] { l.anchorPoint = .zero; l.bounds = CGRect(x: 0, y: 0, width: 390, height: 790); l.position = .zero }
        duoiV.layer.addSublayer(san); trenV.layer.addSublayer(tren)
        for l in [nhaG, domG, noiG] { san.addSublayer(l) }
        toi.backgroundColor = UIColor(hex: "#AA070929")
        canhV.addSubview(toi)
        // ảnh nền 5 trang: giải mã sẵn ở luồng nền để chuyển trang không khựng
        for k in 0..<5 { nenAnh[k] = Res.image("mo/obnen\(k).webp") }
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            var r: [Int: UIImage] = [:]
            for k in 0..<5 { if let i = Res.image("mo/obnen\(k).webp")?.preparingForDisplay() { r[k] = i } }
            DispatchQueue.main.async { guard let s = self else { return }; for (k, i) in r { s.nenAnh[k] = i }; s.nen.image = s.nenAnh[max(0, s.page)]; for v in s.nenBen { v.image = s.nen.image } }
        }

        // hàng trên: Bỏ qua (trái), loa (phải)
        boQua = Nut(Chu.T("boqua"), kieu: .vang) { [weak self] in self?.ketThuc() }
        loa = Nut("", kieu: .vang) { [weak self] in
            guard let s = self else { return }
            let bat = s.doiAm?() ?? true
            s.chu()
            if bat { s.sfx.play("go", vol: 0.9 * 0.8) }
        }
        loaAnh.contentMode = .scaleAspectFit; loaAnh.isUserInteractionEnabled = false
        loa.addSubview(loaAnh)
        // chữ dưới cảnh
        h2.textAlignment = .center; h2.numberOfLines = 0; h2.textColor = UIColor(hex: "#FFEDBD")
        Ui.shadow(h2, UIColor(hex: "#955131"), dy: 2)
        p.textAlignment = .center; p.numberOfLines = 0; p.textColor = UIColor(hex: "#E2E7FF")
        chuV.addSubview(h2); chuV.addSubview(p)
        chuV.isUserInteractionEnabled = false
        Ui.shadow(chuV, UIColor(hex: "#01051D"), dy: 3, r: 3); chuV.layer.shadowOpacity = 0.9
        // chấm trang 1–4
        for i in 1...4 {
            let b = UIControl()
            let c = CAGradientLayer(); c.cornerRadius = 4.5
            b.layer.addSublayer(c); chams.append(c)
            b.addAction(UIAction { [weak self] _ in self?.datTrang(i) }, for: .touchUpInside)
            b.isAccessibilityElement = true; b.accessibilityTraits = .button
            buoc.addSubview(b); buocs.append(b)
        }
        tiep = Nut(Chu.T("tiep"), kieu: .vang) { [weak self] in self?.toi(1) }
        // hai vùng chạm đèn của trang 2
        for i in 0..<2 {
            let b = UIButton(type: .custom)
            b.addAction(UIAction { [weak self] _ in self?.thap(i) }, for: .touchUpInside)
            denNut.append(b); addSubview(b)
        }
        for v in [chuV, buoc, tiep!, boQua!, loa!] as [UIView] { addSubview(v) }
        ongV.isUserInteractionEnabled = false; ongV.backgroundColor = .clear
        addSubview(ongV)

        let pan = UIPanGestureRecognizer(target: self, action: #selector(keo(_:)))
        pan.cancelsTouchesInView = false
        addGestureRecognizer(pan)

        datTrang(trang)
    }
    required init?(coder: NSCoder) { fatalError() }

    // ---------- vòng đời ----------
    override func didMoveToWindow() {
        super.didMoveToWindow()
        link?.invalidate(); link = nil
        guard window != nil, !done else { return }
        if calm { capNhat(); return }
        let l = CADisplayLink(target: Nhip(self), selector: #selector(Nhip.tick(_:)))
        l.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
        l.add(to: .main, forMode: .common)
        link = l
    }
    deinit { link?.invalidate() }

    private final class Nhip { weak var c: GioiThieu?; init(_ c: GioiThieu) { self.c = c }
        @objc func tick(_ l: CADisplayLink) { c?.capNhat(); c?.doKhung(l) } }

    // ---------- bố cục ----------
    private func cao(_ n: Nut, _ h: CGFloat) {
        for c in n.constraints where c.firstAttribute == .height && (c.firstItem as? UIView) === n && c.secondItem == nil { c.constant = h }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let W = bounds.width, H = bounds.height, sa = safeAreaInsets
        guard W > 10, H > 10 else { return }
        let W0 = rongC, X0 = lechC
        for v in [canhV, fx, toi] { v.frame = bounds }
        for v in [nen, duoiV, trenV] { v.frame = CGRect(x: X0, y: 0, width: W0, height: H) }
        for (i, v) in nenBen.enumerated() {
            v.isHidden = X0 < 1; v.transform = .identity
            v.frame = CGRect(x: i == 0 ? X0 - W0 * Dp.GIAN + 0.5 : X0 + W0 - 0.5, y: 0, width: W0 * Dp.GIAN, height: H)
            v.transform = CGAffineTransform(scaleX: -1, y: 1)
        }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        for l in [san, tren] { l.position = .zero; l.setAffineTransform(CGAffineTransform(scaleX: W0 / 390, y: H / 790)) }
        CATransaction.commit()
        // hàng trên
        let ht = min(px(48), max(42, 0.061 * H))
        boQua.label.font = .systemFont(ofSize: px(16), weight: .black)
        let bw = max(px(84), boQua.label.intrinsicContentSize.width + px(30))
        cao(boQua, ht); boQua.frame = CGRect(x: px(15), y: sa.top + px(10), width: bw, height: ht)
        cao(loa, ht); loa.frame = CGRect(x: W - px(15) - ht, y: sa.top + px(10), width: ht, height: ht)
        let li = ht * 0.76   // 21/12: loa 76% nút
        loaAnh.frame = CGRect(x: (ht - li) / 2, y: (ht - li) / 2 - 1.5, width: li, height: li)
        // nút dưới cùng
        let hn = min(px(57), max(46, 0.0645 * H))
        tiep.label.font = .systemFont(ofSize: min(px(21), max(17, 0.049 * W0)), weight: .black)
        cao(tiep, hn); tiep.frame = CGRect(x: X0 + 0.12 * W0, y: H - max(0.0425 * H, sa.bottom + 12) - hn, width: 0.76 * W0, height: hn)
        // tên trang và câu dưới
        h2.font = .systemFont(ofSize: page == 0 ? min(0.0612 * W, 0.031 * H) : min(0.0715 * W, 0.0358 * H), weight: .black)
        p.font = .systemFont(ofSize: min(0.047 * W, 0.0232 * H), weight: .heavy)
        let cw = W * 0.93
        let s2 = h2.sizeThatFits(CGSize(width: cw, height: 400))
        let sp = p.isHidden ? .zero : p.sizeThatFits(CGSize(width: cw * 0.96, height: 400))
        let gap = p.isHidden ? 0 : 0.0105 * H
        let ch = ceil(s2.height + gap + sp.height)
        let day = H * (1 - (page == 0 ? 0.169 : 0.167))
        chuV.frame = CGRect(x: 0.035 * W, y: day - ch, width: cw, height: ch)
        h2.frame = CGRect(x: 0, y: 0, width: cw, height: ceil(s2.height))
        p.frame = CGRect(x: cw * 0.02, y: ceil(s2.height) + gap, width: cw * 0.96, height: ceil(sp.height))
        // chấm trang
        let bh = 0.047 * H
        buoc.frame = CGRect(x: 0, y: H * (1 - 0.116) - bh, width: W, height: bh)
        for (i, b) in buocs.enumerated() { b.frame = CGRect(x: W / 2 - px(60) + CGFloat(i) * px(30), y: 0, width: px(30), height: bh) }
        veCham()
        // vùng chạm hai đèn
        for (i, b) in denNut.enumerated() { b.frame = CGRect(x: X0 + 0.65 * W0, y: (i == 0 ? 0.348 : 0.516) * H, width: 0.24 * W0, height: 0.17 * H) }
        // bảng chọn ngôn ngữ và đom đóm to ló trên mép bảng
        if let c = bang {
            bangRong?.constant = min(dp(346), W * 0.92)
            let hb = min(px(53), max(40, 0.061 * H))
            for n in ngus { cao(n, hb); n.label.font = .systemFont(ofSize: min(0.047 * W, 0.024 * H), weight: .black) }
            c.layoutIfNeeded()
            let s = c.frame.width * 0.32
            ongV.frame = CGRect(x: c.frame.minX + c.frame.width * 0.34, y: c.frame.minY - 0.82 * s, width: s, height: s)
        }
    }

    private func veCham() {
        CATransaction.begin(); CATransaction.setDisableActions(true)
        for (i, c) in chams.enumerated() {
            let b = buocs[i].bounds, on = i + 1 == page, w: CGFloat = px(on ? 23 : 9)
            c.frame = CGRect(x: (b.width - w) / 2, y: (b.height - px(9)) / 2, width: w, height: px(9)); c.cornerRadius = px(4.5)
            c.colors = on ? [UIColor(hex: "#FFF8AF").cgColor, UIColor(hex: "#FFAE38").cgColor] : [UIColor(hex: "#57658D").cgColor, UIColor(hex: "#57658D").cgColor]
            c.shadowColor = UIColor(hex: "#FFA340").cgColor; c.shadowRadius = 4.5; c.shadowOffset = .zero; c.shadowOpacity = on ? 0.47 : 0
        }
        CATransaction.commit()
    }

    // ---------- chữ ----------
    private func word(_ i: Int) -> String? {
        let w = GioiThieu.WORD[Chu.ngu] ?? GioiThieu.WORD["en"]!
        return i < w.count ? w[i] : nil
    }
    private func chu() {
        boQua.label.text = Chu.T("boqua"); boQua.accessibilityLabel = boQua.label.text
        let am = coAm?() ?? true
        loaAnh.image = kit.img(am ? "xamon" : "xamoff"); loa.accessibilityLabel = Chu.T(am ? "a_tat" : "a_bat")
        h2.text = page > 0 ? word(page - 1) : Chu.T("phude")
        p.isHidden = page <= 0
        p.text = page > 0 ? (word(7 + page) ?? Chu.T("ob\(page)")) : ""
        if Chu.ngu == "vi" && page == 2 {
            p.text = lit[0] == nil ? "Chạm đèn đỏ để gọi đom đóm đỏ bay tới." : lit[1] == nil ? "Chạm đèn xanh để gọi chú còn lại nhé!" : "Mỗi chú bay đến đèn cùng màu!"
        }
        tiep.label.text = page == 0 ? Chu.T("batdau") : page == 4 ? Chu.T("xong") : Chu.T("tiep")
        tiep.accessibilityLabel = tiep.label.text
        for (i, b) in buocs.enumerated() { b.accessibilityLabel = word(i); b.accessibilityTraits = i + 1 == page ? [.button, .selected] : .button }
        for (i, b) in denNut.enumerated() { b.accessibilityLabel = word(6 + i) }
        setNeedsLayout()
    }

    // ---------- chuyển trang ----------
    /** goto của web. n: -1 chọn ngôn ngữ, 0 chào, 1–4 bốn trang giới thiệu. */
    private func datTrang(_ n: Int) {
        if done { return }
        if !calm && page != n && age > 0 { chupCu() }
        page = n; begin = CACurrentMediaTime(); age = 0; prev = -1; lit = [nil, nil]
        Do.man(n == -1 ? "language" : "intro")
        buoc.isHidden = n < 1; boQua.isHidden = n < 1 || n == 4
        tiep.isHidden = n == -1; chuV.isHidden = n == -1
        for b in denNut { b.isHidden = n != 2 }
        toi.isHidden = n != -1; ongV.isHidden = n != -1
        nen.image = nenAnh[max(0, n)]; for v in nenBen { v.image = nen.image }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        dungNha(max(0, n)); dungDom(max(0, n)); dungNoi(n)
        CATransaction.commit()
        if n == -1 { dungBang(hieuUng: !calm) } else { bang?.removeFromSuperview(); bang = nil; ngus = [] }
        chu(); veCham()
        if n == -1 { sfx.play("chuong", rate: 1.1, vol: 0.9 * 0.52) } else { sfx.play("go", rate: 1 + Float(n) * 0.05, vol: 0.9 * 0.7) }
        if n != -1 && !calm {
            chuV.alpha = 0; chuV.transform = CGAffineTransform(translationX: 0, y: 10)
            UIView.animate(withDuration: 0.42, delay: 0, options: [.curveEaseOut, .allowUserInteraction]) { self.chuV.alpha = 1; self.chuV.transform = .identity }
        }
        layoutIfNeeded()
        capNhat()
        #if DEBUG
        if n == 2 && UserDefaults.standard.bool(forKey: "gtThap") {
            let b = begin
            after(1.6) { [weak self] in if self?.begin == b { self?.thap(0) } }
            after(3.6) { [weak self] in if self?.begin == b { self?.thap(1) } }
        }
        #endif
    }

    /** Khung cũ mờ dần trong 0,36 giây, giữa chừng loé một quầng vàng lớn (old + shine của web). */
    private func chupCu() {
        guard let s = canhV.snapshotView(afterScreenUpdates: false) else { return }
        s.frame = canhV.frame; s.isUserInteractionEnabled = false
        insertSubview(s, aboveSubview: canhV)
        let q = CALayer(); q.contents = CanhThang.quang("#ffde94", 256); q.compositingFilter = "plusL"
        let sx = rongC / 390, sy = bounds.height / 790
        q.frame = CGRect(x: lechC + (195 - 400) * sx, y: (385 - 400) * sy, width: 800 * sx, height: 800 * sy); q.opacity = 0
        canhV.layer.addSublayer(q)
        let a = CAKeyframeAnimation(keyPath: "opacity")
        a.values = (0...12).map { NSNumber(value: Double(0.22 * sin(.pi * GioiThieu.ease(CGFloat($0) / 12)))) }
        a.duration = 0.36
        CATransaction.begin(); CATransaction.setCompletionBlock { q.removeFromSuperlayer() }
        q.add(a, forKey: "o")
        CATransaction.commit()
        UIView.animate(withDuration: 0.36, delay: 0, options: [.curveEaseInOut]) { s.alpha = 0 } completion: { _ in s.removeFromSuperview() }
    }

    /** forward của web: nút dưới cùng. */
    private func toi(_ d: Int) {
        if done { return }
        if page == 4 { ketThuc(); return }
        datTrang(page == 0 ? -1 : page + 1)
    }
    @objc private func keo(_ g: UIPanGestureRecognizer) {
        guard g.state == .ended, page >= 1, !done else { return }
        let dx = g.translation(in: self).x
        if dx > 50 && page > 1 { datTrang(page - 1) }
        if dx < -50 && page < 4 { datTrang(page + 1) }
    }
    /** light của web: chạm đèn trang 2. */
    private func thap(_ i: Int) {
        guard page == 2, !done, lit[i] == nil else { return }
        lit[i] = max(age, CGFloat(CACurrentMediaTime() - begin))
        sfx.play(i == 1 ? "on_b" : "on_r", pan: 0.45, vol: 0.9 * 0.95)
        Rung.buzz("light")
        chu()
        if calm { capNhat() }
    }
    /** finish của web: chuông, mờ dần 0,39 giây rồi gỡ. */
    private func ketThuc() {
        if done { return }
        done = true
        link?.invalidate(); link = nil
        sfx.play("chuong", vol: 0.9 * 0.75)
        isUserInteractionEnabled = false
        if calm { removeFromSuperview(); xong?(); return }
        UIView.animate(withDuration: 0.39, animations: { self.alpha = 0 }) { _ in self.removeFromSuperview(); self.xong?() }
    }

    // ---------- trang chọn ngôn ngữ ----------
    private func dungBang(hieuUng: Bool) {
        bang?.removeFromSuperview()
        let ds = UIStackView(); ds.axis = .vertical; ds.spacing = min(px(11), max(6, 0.011 * bounds.height))
        ngus = []
        for (m, ten) in Chu.ngus {
            let n = Nut(ten, kieu: .tim) { [weak self] in self?.chonNgu(m) }
            if m == Chu.ngu {
                n.layer.borderWidth = 2; n.layer.borderColor = UIColor(hex: "#FFCC67").cgColor; n.layer.cornerRadius = dp(15)
                n.label.textColor = UIColor(hex: "#FFDE8D")
                n.accessibilityTraits = [.button, .selected]
            }
            ds.addArrangedSubview(n); ngus.append(n)
        }
        let ok = Nut(Chu.T("tieptuc"), kieu: .vang) { [weak self] in self?.ketThuc() }
        let c = Ui.card(Chu.T("chonngu"), [ds, ok], gap: 14)
        c.stack.setCustomSpacing(dp(18), after: ds)
        c.translatesAutoresizingMaskIntoConstraints = false
        insertSubview(c, belowSubview: ongV)
        let r = c.widthAnchor.constraint(equalToConstant: min(dp(346), bounds.width * 0.92))
        NSLayoutConstraint.activate([r, c.centerXAnchor.constraint(equalTo: centerXAnchor),
                                     NSLayoutConstraint(item: c, attribute: .centerY, relatedBy: .equal, toItem: self, attribute: .bottom, multiplier: 0.52, constant: 0)])
        bang = c; bangRong = r
        if ong == nil {
            let o = Bo(3, kit: kit, canh: canhAnh)
            ongV.layer.addSublayer(o.goc); ong = o
        }
        setNeedsLayout(); layoutIfNeeded()
        if hieuUng {
            for v in [c, ongV] {
                v.alpha = 0; v.transform = CGAffineTransform(scaleX: 0.95, y: 0.95)
                UIView.animate(withDuration: 0.27) { v.alpha = 1; v.transform = .identity }
            }
        }
    }
    private func chonNgu(_ m: String) {
        guard m != Chu.ngu else { return }
        Do.su("language_change", ["from": Chu.ngu, "to": m]); Do.nguoi("app_language", m)
        Chu.chon(m)
        sfx.play("go", rate: 1.24, vol: 0.9 * 0.62)
        dungBang(hieuUng: false)
        chu()
    }

    // ---------- dựng cảnh ----------
    private lazy var canhAnh: CGImage? = {
        guard let cb = kit.img("canh"), let cg = cb.cgImage else { return nil }
        return cg.cropping(to: CGRect(x: cg.width / 2, y: 0, width: cg.width - cg.width / 2, height: cg.height))
    }()
    private lazy var warm = GameView.radial(UIColor(255, 196, 110), 160).cgImage
    private lazy var trang = GameView.radial(.white, 64).cgImage
    private lazy var bongAnh = GameView.radial(UIColor(10, 7, 28), 64, al: [1, 0.79, 0.38, 0.07, 0], loc: [0, 0.28, 0.54, 0.82, 1]).cgImage
    private lazy var chanDen = GameView.radial(UIColor(5, 9, 24), 64, al: [0.57, 0.33, 0], loc: [0, 0.5, 1]).cgImage
    private lazy var dots: [UIImage] = LIT.map { GameView.radial($0, 96) }

    /** Quầng cộng sáng (shine của web): bán kính r, tâm ở gốc của lớp. */
    private func lopSang(_ c: String, _ r: CGFloat, _ a: Float = 1) -> CALayer {
        let l = CALayer(); l.contents = CanhThang.quang(c, r > 24 ? 128 : 48); l.compositingFilter = "plusL"
        l.bounds = CGRect(x: 0, y: 0, width: 2 * r, height: 2 * r); l.opacity = a
        return l
    }
    /** Bóng tròn dẹt trên mặt đất (groundShade của web). */
    private func lopBong(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ a: Float) -> CALayer {
        let l = CALayer(); l.contents = bongAnh
        l.bounds = CGRect(x: 0, y: 0, width: 2 * rx, height: 2 * ry); l.position = CGPoint(x: x, y: y); l.opacity = a
        return l
    }
    /** Ảnh đứng, đáy ở (x, y), rộng w (artAt của web). */
    private func lopAnh(_ k: String, _ img: UIImage?, _ x: CGFloat, _ y: CGFloat, w: CGFloat? = nil, h: CGFloat? = nil) -> CALayer {
        let l = CALayer(); l.contents = (img ?? kit.img(k))?.cgImage
        let r = kit.ratio(k), hh = h ?? (w ?? 50) / r, ww = w ?? hh * r
        l.anchorPoint = CGPoint(x: kit.anchorX(k), y: 1)
        l.bounds = CGRect(x: 0, y: 0, width: ww, height: hh); l.position = CGPoint(x: x, y: y)
        l.minificationFilter = .trilinear
        return l
    }

    /** Ảnh nhà nấm: bản tối (nhân .53/.56/.78) phủ bản sáng (.92/.90/1) đậm theo sang (veNha của web). */
    private static var nhaAnh: [Int: CGImage] = [:]
    private func anhNha(_ sang: CGFloat) -> CGImage? {
        let key = Int(sang * 100)
        if let i = GioiThieu.nhaAnh[key] { return i }
        guard let src = kit.img("nha") else { return nil }
        let a = src.multiplied(.mul([0.53, 0.56, 0.78])), b = src.multiplied(.mul([0.92, 0.90, 1]))
        let f = UIGraphicsImageRendererFormat(); f.scale = src.scale; f.opaque = false; f.preferredRange = .standard
        let i = UIGraphicsImageRenderer(size: src.size, format: f).image { _ in a.draw(at: .zero); b.draw(at: .zero, blendMode: .normal, alpha: sang) }.cgImage
        GioiThieu.nhaAnh[key] = i
        return i
    }

    /** cottage của web: quầng vàng lớn sau nhà, nhà nấm, hai cửa sổ ấm, cổng xoáy trong khung cửa. */
    private func dungNha(_ k: Int) {
        nhaG.sublayers?.forEach { $0.removeFromSuperlayer() }
        cuaSo = []; cong = nil
        let (X, Y, Wn) = GioiThieu.NHA[k], f = Wn / GioiThieu.NR
        nhaF = f; nhaSang = k == 1 ? 0.49 : 0.81
        nhaG.position = CGPoint(x: X, y: Y)
        let q = lopSang("#ffd68f", Wn * 0.82); q.position = CGPoint(x: 0, y: -0.44 * Wn)
        nhaG.addSublayer(q); nhaQuang = q
        let hn = Wn / kit.ratio("nha")
        let anh = CALayer(); anh.contents = anhNha(nhaSang)
        anh.frame = CGRect(x: -Wn / 2, y: -hn + 0.01 * f, width: Wn, height: hn); anh.minificationFilter = .trilinear
        nhaG.addSublayer(anh)
        for x: CGFloat in [-0.706, 0.706] {
            let l = CALayer(); l.contents = warm; l.compositingFilter = "plusL"
            let r = 0.46 * f
            l.frame = CGRect(x: x * f - r, y: -0.85 * f - r, width: 2 * r, height: 2 * r)
            nhaG.addSublayer(l); cuaSo.append(l)
        }
        // cổng xoáy (paintPortal), lớp dùng chung với cảnh thắng
        let cua = CongXoay(f: f, sang: nhaSang, calm: calm)
        nhaG.addSublayer(cua); cong = cua
    }

    /** Mỗi khung: quầng sau nhà thở, cửa sổ ấm nhấp nháy, xoáy quay, vòng hút vào; trang 3 loé sáng mỗi lần một chú về nhà. */
    private func veNha(_ t: CGFloat) {
        let flash: CGFloat = max(0, page) == 3 ? [1.07, 1.56, 2.05].map { exp(-abs(t - $0) * 8) }.max()! : 0
        nhaQuang?.opacity = Float(0.075 + 0.045 * sin(t * 1.8) + flash * 0.17)
        let hutP = calm ? 0 : t * 0.48, hut = 0.07 + 0.93 * flash, nhip = 0.5 + 0.5 * sin(t * 2)
        let wa = Float((0.14 + 0.49 * nhaSang) * (0.9 + 0.1 * nhip))
        for l in cuaSo { l.opacity = wa }
        cong?.ve(hutP: hutP, hut: hut, nhip: nhip)
    }

    /** flecks của web: 22 hạt vàng trôi và nhấp nháy, 12 ngôi sao bốn cánh trên trời. Chạy bằng hoạt ảnh lặp của Core Animation. */
    private func dungDom(_ k: Int) {
        domG.sublayers?.forEach { $0.removeFromSuperlayer() }
        let h = GioiThieu.NHA[k].1
        for j in 0..<22 {
            let J = CGFloat(j)
            let x0 = CGFloat((j * 239 + 17) % 390), y0 = h - 39 + (J * 91.6).truncatingRemainder(dividingBy: 568 - h + 39)
            let g = CALayer(); g.position = CGPoint(x: x0, y: y0)
            let q = lopSang("#ffdf69", 11)
            let d = CALayer(); d.backgroundColor = UIColor(hex: "#FFE794").cgColor
            d.bounds = CGRect(x: 0, y: 0, width: 2.86, height: 2.86); d.cornerRadius = 1.43
            g.addSublayer(q); g.addSublayer(d); domG.addSublayer(g)
            func v(_ t: CGFloat) -> CGFloat { pow(0.5 + 0.5 * cos(2.2 * t + 1.7 * J), 2) }
            lap(g, "position.x", 2 * .pi / 0.48) { x0 + 12 * sin(0.48 * $0 + J) }
            lap(g, "position.y", 2 * .pi / 0.95) { y0 + 6 * cos(0.95 * $0 + 2 * J) }
            lap(q, "transform.scale", 2 * .pi / 2.2) { (5 + 6 * v($0)) / 11 }
            lap(q, "opacity", 2 * .pi / 2.2) { 0.13 + 0.42 * v($0) }
            lap(d, "transform.scale", 2 * .pi / 2.2) { (0.43 + v($0)) / 1.43 }
        }
        var tr = CGAffineTransform(scaleX: 2.75, y: 2.75)
        let sao = CanhThang.GLINT.copy(using: &tr)
        for j in 0..<12 {
            let J = CGFloat(j)
            let l = CAShapeLayer(); l.path = sao; l.fillColor = UIColor(hex: "#FFF0A3").cgColor
            l.position = CGPoint(x: 16 + (J * 137.6).truncatingRemainder(dividingBy: 350), y: 23 + (J * 67.6).truncatingRemainder(dividingBy: h * 0.61))
            domG.addSublayer(l)
            lap(l, "transform.scale", 2 * .pi / 1.6) { (0.55 + 1.1 * (1 + cos(1.6 * $0 + J))) / 2.75 }
        }
    }
    /** Hoạt ảnh lặp chu kỳ T theo hàm f(t); Reduce Motion: đứng yên ở giá trị của khung tĩnh. */
    private func lap(_ l: CALayer, _ key: String, _ T: CGFloat, _ f: (CGFloat) -> CGFloat) {
        let tc: CGFloat = max(0, page) == 3 ? 2.9 : 3.3
        if calm { l.setValue(NSNumber(value: Double(f(tc))), forKeyPath: key); return }
        l.setValue(NSNumber(value: Double(f(0))), forKeyPath: key)
        let n = max(16, Int(T * 8))
        let a = CAKeyframeAnimation(keyPath: key)
        a.values = (0...n).map { NSNumber(value: Double(f(T * CGFloat($0) / CGFloat(n)))) }
        a.duration = CFTimeInterval(T); a.repeatCount = .infinity; a.isRemovedOnCompletion = false
        l.add(a, forKey: key)
    }

    /** Lớp riêng của từng trang. */
    private func dungNoi(_ n: Int) {
        noiG.sublayers?.forEach { $0.removeFromSuperlayer() }
        tren.sublayers?.forEach { $0.removeFromSuperlayer() }
        bos = []; bongs = []; hoi = []; den = []; mats = []; vong = []; vongAn = nil; tay = nil; giots = []; dos = []; bongDo = []; tim = nil
        func bo(_ k: Int) -> Bo { let b = Bo(k, kit: kit, canh: canhAnh); bos.append(b); return b }
        switch max(0, n) {
        case 0:
            for (_, x, y, z) in GioiThieu.CHAO { noiG.addSublayer(lopBong(x, y + 56 * z, 42 * z, 10 * z, 0.32)) }
            for (c, _, _, _) in GioiThieu.CHAO { noiG.addSublayer(bo(c).goc) }
        case 1:
            for _ in 0..<3 { let b = lopBong(0, 0, 1, 1, 0.37); noiG.addSublayer(b); bongs.append(b) }
            for (_, k, _, _, _) in GioiThieu.LAC { noiG.addSublayer(bo(k).goc) }
            if let (img, O) = GioiThieu.anhHoi() {
                for _ in 0..<3 {
                    let l = CALayer(); l.contents = img.cgImage
                    l.bounds = CGRect(origin: .zero, size: img.size)
                    l.anchorPoint = CGPoint(x: (O.x - 8) / img.size.width, y: O.y / img.size.height)
                    l.isHidden = true
                    noiG.addSublayer(l); hoi.append(l)
                }
            }
        case 2:
            for i in 0..<2 {
                let y = 382 + 132 * CGFloat(i), k = i * 2, id = i == 1 ? "denb" : "denr"
                let g = CALayer(); g.position = CGPoint(x: 299, y: y + 6)
                let ch = CALayer(); ch.contents = chanDen; ch.frame = CGRect(x: -34, y: -9, width: 60, height: 18)
                g.addSublayer(ch)
                g.addSublayer(lopAnh(id + "0", nil, 0, 0, w: 49))
                let s = lopAnh(id + "1", nil, 0, 0, w: 49); g.addSublayer(s)
                noiG.addSublayer(g)
                let q = [lopSang(GioiThieu.COLS[k], 64, 0.59), lopSang("#fff8c2", 17, 0.85)]
                for l in q { l.position = CGPoint(x: 299, y: y - 36); l.isHidden = true; noiG.addSublayer(l) }
                den.append((g, s, q))
            }
            for _ in 0..<2 { let b = lopBong(0, 0, 27, 8, 0.37); noiG.addSublayer(b); bongs.append(b) }
            for i in 0..<2 { noiG.addSublayer(bo(i * 2).goc) }
            // lỗ soi quanh đèn (lessonMask), vòng sáng lan, vòng ấn, bàn tay
            for row in 0..<2 {
                let l = CALayer(); l.frame = CGRect(x: 0, y: 0, width: 390, height: 790); l.opacity = 0
                l.contents = row < GioiThieu.matAnh.count ? GioiThieu.matAnh[row] : nil
                if lechC >= 1 {   // iPad: phần tối phủ luôn hai bên cảnh
                    for x in [CGFloat(-390), 390] {   // kéo dài cột điểm ngoài cùng của mặt nạ
                        let b = CALayer(); b.frame = CGRect(x: x, y: 0, width: 390, height: 790)
                        b.contentsRect = CGRect(x: x < 0 ? 0.002 : 0.994, y: 0, width: 0.004, height: 1); b.contents = l.contents; l.addSublayer(b)
                    }
                }
                tren.addSublayer(l); mats.append(l)
            }
            if GioiThieu.matAnh.count < 2 {
                DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                    let a = (0..<2).map { GioiThieu.taoMat($0) }
                    DispatchQueue.main.async {
                        GioiThieu.matAnh = a.compactMap { $0 }
                        guard let s = self, s.page == 2, s.mats.count == 2, GioiThieu.matAnh.count == 2 else { return }
                        for (i, l) in s.mats.enumerated() { l.contents = GioiThieu.matAnh[i]; l.sublayers?.forEach { $0.contents = l.contents } }
                    }
                }
            }
            for _ in 0..<2 {
                let l = CAShapeLayer(); l.fillColor = nil; l.strokeColor = UIColor(hex: "#FFE2A0").cgColor
                l.path = CGPath(ellipseIn: CGRect(x: -42, y: -42, width: 84, height: 84), transform: nil)
                l.isHidden = true; tren.addSublayer(l); vong.append(l)
            }
            let va = CAShapeLayer(); va.fillColor = nil; va.strokeColor = UIColor.white.cgColor
            va.path = CGPath(ellipseIn: CGRect(x: -28.6, y: -28.6, width: 57.2, height: 57.2), transform: nil)
            va.isHidden = true; tren.addSublayer(va); vongAn = va
            let tg = CALayer(); tg.isHidden = true
            let h = max(51, min(76, GioiThieu.GU * 1.29)), w = h * kit.ratio("tay0"), dx = -w * 0.412, dy = -h * 0.006
            let bong = CALayer(); bong.contents = kit.img("tay0")?.multiplied(.mul([0.02, 0.031, 0.11])).cgImage
            bong.frame = CGRect(x: dx + 0.038 * GioiThieu.GU, y: dy + 0.066 * GioiThieu.GU, width: w, height: h); bong.opacity = 0.26
            let im = CALayer(); im.contents = kit.img("tay0")?.cgImage; im.frame = CGRect(x: dx, y: dy, width: w, height: h)
            im.minificationFilter = .trilinear
            tg.addSublayer(bong); tg.addSublayer(im)
            tren.addSublayer(tg); tay = tg
        case 3:
            for k in [3, 2, 0] { noiG.addSublayer(bo(k).goc) }
            for k in [3, 2, 0] { noiG.addSublayer(bo(k).goc) }
            let img = GioiThieu.anhTim
            let l = CALayer(); l.contents = img.cgImage; l.bounds = CGRect(origin: .zero, size: img.size)
            l.anchorPoint = CGPoint(x: 30 / img.size.width, y: 32 / img.size.height); l.isHidden = true
            noiG.addSublayer(l); tim = l
        default:
            let gi = kit.img("giot")
            for (_, id, x, y, h) in GioiThieu.DO {
                let w = h * kit.ratio(id) / 50, dep = min(0.19, w * 0.155, h / 50 * 0.21) * 50
                let b = lopBong(x + 0.012 * w * 50, y - 0.13 * dep, w * 50 * 0.535, dep * 1.18, 0.3)
                b.isHidden = true; noiG.addSublayer(b); bongDo.append(b)
            }
            for (_, id, x, y, h) in GioiThieu.DO {
                let l = lopAnh(id, kit.img(id)?.multiplied(.mul([0.9, 0.92, 1])), x, y, h: h)
                l.isHidden = true; noiG.addSublayer(l); dos.append(l)
            }
            for _ in GioiThieu.DO {
                let l = lopAnh("giot", gi, 0, 0, w: 24); l.isHidden = true
                noiG.addSublayer(l); giots.append(l)
            }
            for (_, k, _, _) in GioiThieu.VUON { noiG.addSublayer(bo(k).goc) }
        }
    }

    private static let CHAO: [(Int, CGFloat, CGFloat, CGFloat)] = [(0, 80, 498, 0.91), (2, 307, 478, 0.86), (3, 195, 538, 1.17)]
    private static let LAC: [(Int, Int, CGFloat, CGFloat, CGFloat)] = [(0, 0, 228, 486, 0.96), (1, 3, 103, 396, 0.80), (2, 2, 304, 393, 0.74)]
    private static let DO: [(Int, String, CGFloat, CGFloat, CGFloat)] = [(0, "c1_4", 79, 363, 67), (1, "c1_5", 310, 516, 59), (2, "m1_7", 203, 429, 101)]
    private static let VUON: [(Int, Int, CGFloat, CGFloat)] = [(0, 3, 88, 273), (1, 0, 316, 429), (2, 2, 119, 445)]

    // ---------- mỗi khung ----------
    fileprivate func capNhat() {
        if done { return }
        let t0 = CGFloat(CACurrentMediaTime() - begin)
        age = t0
        suKien(t0)
        let t: CGFloat = calm ? (page == 3 ? 2.9 : 3.3) : t0
        CATransaction.begin(); CATransaction.setDisableActions(true)
        veNha(t)
        switch max(0, page) {
        case 0: chao(t)
        case 1: lac(t)
        case 2: ghep(t)
        case 3: veNhaVe(t)
        default: vuon(t)
        }
        if page < 0, let o = ong {
            let s = ongV.bounds.width / 300
            o.goc.position = CGPoint(x: ongV.bounds.midX, y: (148 + (calm ? 0 : 9 * sin(t * 2.55))) * s)
            o.goc.setAffineTransform(CGAffineTransform(scaleX: 2.45 * s, y: 2.45 * s))
            o.hinh(t, 4, calm: calm)
        }
        CATransaction.commit()
        tFx = t
        let can = fxCan(t)
        if can || fxCo { fx.setNeedsDisplay() }
        fxCo = can
    }

    /** events của web: tiếng theo mốc thời gian của từng trang (chuông tổng hợp của web chưa có tiếng tương ứng, bỏ qua). */
    private func suKien(_ t: CGFloat) {
        func at(_ x: CGFloat) -> Bool { prev < x && x <= t }
        if page == 3 && at(1.07 + 2 * 0.49) { sfx.play("cua", vol: 0.9 * 0.57) }
        if page == 4 {
            if at(0.24) { sfx.play("suong", vol: 0.9 * 0.65) }
            for i in 0..<3 where at(0.66 + CGFloat(i) * 0.52) { sfx.play("dat", rate: 1 + Float(i) * 0.12, vol: 0.9 * 0.36) }
        }
        prev = t
    }

    /** Trang chào (và nền của trang chọn ngôn ngữ): ba chú đom đóm vui đứng chờ. */
    private func chao(_ t: CGFloat) {
        for (i, (_, x, y, z)) in GioiThieu.CHAO.enumerated() where i < bos.count {
            bos[i].dat(x, y, z, (x - 195) * 0.0014, t, 4, calm: calm)
        }
    }
    /** lost: ba chú lạc lối lượn qua lại, lần lượt hiện dấu hỏi. */
    private func lac(_ t: CGFloat) {
        let search = (t * 0.73).truncatingRemainder(dividingBy: 3)
        for (i, (_, k, x, y, z)) in GioiThieu.LAC.enumerated() where i < bos.count {
            let K = CGFloat(k)
            let xx = x + 10 * sin(t * 1.34 + K), yy = y + 7 * cos(t * 1.08 + K)
            if i < bongs.count {
                bongs[i].position = CGPoint(x: xx, y: y + 49 * z)
                bongs[i].bounds = CGRect(x: 0, y: 0, width: 74 * z, height: 20 * z)
            }
            bos[i].dat(xx, yy, z, sin(t * 1.42 + K) * 0.18, t, 2, calm: calm)
            guard i < hoi.count else { continue }
            let I = CGFloat(i)
            if search >= I && search < I + 1 {
                let v = search - I
                hoi[i].isHidden = false
                hoi[i].opacity = Float(calm ? 1 : GioiThieu.cl(sin(.pi * v) * 2))
                hoi[i].position = CGPoint(x: xx + 17, y: yy - 49 * z - v * 13)
                hoi[i].setAffineTransform(CGAffineTransform(rotationAngle: 0.17))
            } else { hoi[i].isHidden = true }
        }
    }
    /** match: chạm đèn thì đèn nảy, đàn cùng màu bay tới; đèn chưa thắp có lỗ soi, vòng sáng và bàn tay chỉ. */
    private func ghep(_ t: CGFloat) {
        guard den.count == 2, bos.count == 2, bongs.count == 2 else { return }
        let active = lit.firstIndex(where: { $0 == nil }) ?? -1
        let last: CGFloat? = active >= 0 ? lit[1 - active] : nil
        let delay = last.map { $0 + 1.09 } ?? 0
        let cueOn = calm || t >= delay
        for i in 0..<2 {
            let y = 382 + 132 * CGFloat(i)
            let dt: CGFloat = lit[i] == nil ? -1 : calm ? 2 : t - lit[i]!
            let u = GioiThieu.ease(dt / 1.08), x = 81 + 151 * u
            let b: CGFloat = dt < 0 || calm ? 0 : 0.12 * sin(dt * 19) * exp(-dt * 5)
            den[i].goc.setAffineTransform(CGAffineTransform(scaleX: 1 - b * 0.4, y: 1 + b))
            den[i].sang.opacity = Float(dt < 0 ? 0.10 + 0.07 * cos(3 * t) : 1)
            for q in den[i].quang { q.isHidden = dt < 0 }
            bongs[i].position = CGPoint(x: x, y: y + 6)
            let mood = dt < 0 ? 5 : dt < 0.2 ? 6 : dt < 1.12 ? 7 : dt < 1.72 ? 4 : 1
            bos[i].dat(x, y - 27 - 15 * sin(.pi * u), 0.68, 0.2 * sin(.pi * u), t, mood, calm: calm)
        }
        for l in mats { l.opacity = 0 }
        if !calm, mats.count == 2 {
            let lastRow = lit[0] == nil ? 1 : lit[1] == nil ? 0 : (lit[1]! > lit[0]! ? 1 : 0)
            if let press = lit[lastRow], t - press < 0.30, lastRow == 0 || (lit[0] != nil && press - lit[0]! > 1.09) {
                mats[lastRow].opacity = Float(GioiThieu.cl(1 - (t - press) / 0.30))
            }
        }
        if active >= 0 && cueOn { chiDen(active, t, delay) } else { for l in vong { l.isHidden = true }; vongAn?.isHidden = true; tay?.isHidden = true }
    }
    /** guideLamp của web: lỗ soi hiện dần trong 0,3 giây, hai vòng vàng lan ra, bàn tay ấn lên đèn, mỗi lần ấn có vòng trắng. */
    private func chiDen(_ row: Int, _ t: CGFloat, _ delay: CGFloat) {
        let local = calm ? 0.48 : t - delay
        guard local >= 0, mats.count == 2 else { return }
        let U = GioiThieu.GU, x: CGFloat = 299, y = 346 + 132 * CGFloat(row)
        mats[row].opacity = Float(calm ? 1 : GioiThieu.ease(local / 0.3))
        let tr = calm ? 0.3 : (local * 0.75).truncatingRemainder(dividingBy: 1)
        for (j, l) in vong.enumerated() {
            let q = j == 0 ? tr : (tr + 0.5).truncatingRemainder(dividingBy: 1)
            let s = (0.42 + q * 0.34) * U / 42
            l.isHidden = false; l.position = CGPoint(x: x, y: y)
            l.setAffineTransform(CGAffineTransform(scaleX: s, y: s)); l.lineWidth = 0.036 * U / s
            l.opacity = Float(0.8 * (1 - q) * min(1, q * 6))
        }
        let th = calm ? 0.45 : (local * 0.8).truncatingRemainder(dividingBy: 1)
        func ra(_ u: CGFloat) -> CGFloat { 1 - pow(1 - max(0, min(1, u)), 3) }
        let d: CGFloat = th < 0.32 ? 1 - ra(th / 0.32) : th < 0.58 ? 0 : ra((th - 0.58) / 0.42)
        if let va = vongAn {
            if !calm && th > 0.28 && th < 0.75 {
                let q = (th - 0.28) / 0.47, s = (0.10 + q * 0.42) * U / 28.6
                va.isHidden = false; va.position = CGPoint(x: x, y: y + 0.04 * U)
                va.setAffineTransform(CGAffineTransform(scaleX: s, y: s)); va.lineWidth = 0.05 * U / s
                va.opacity = Float(0.9 * (1 - q))
            } else { va.isHidden = true }
        }
        if let tg = tay {
            tg.isHidden = false
            tg.position = CGPoint(x: x + d * 0.19 * U, y: y + (0.04 + d * 0.29) * U)
            tg.setAffineTransform(CGAffineTransform(scaleX: 1, y: 1 - 0.045 * (1 - d)).concatenating(CGAffineTransform(rotationAngle: -0.39)))
        }
    }
    /** homecoming: ba chú bay vào cửa nhà kèm vệt sáng, loé ở cửa, rồi hiện lại trên mái; trái tim bật lên. */
    private func veNhaVe(_ t: CGFloat) {
        guard bos.count == 6 else { return }
        for i in 0..<3 {
            let I = CGFloat(i), a = t - 0.49 * I, u = GioiThieu.ease((a - 0.15) / 1.02)
            let p = GioiThieu.duongVe(i, u)
            bos[i].dat(p.x, p.y, 0.76 * (1 - GioiThieu.ease((u - 0.48) / 0.52)), 0.16 * sin(.pi * u), t, u > 0.25 ? 7 : 4, calm: calm)
            let sc = GioiThieu.ease((a - 1.14) / 0.55)
            let xx: CGFloat = [195, 306, 81][i], yy: CGFloat = [89, 154, 169][i]
            bos[3 + i].dat(195 + (xx - 195) * sc, 259 + (yy - 259) * sc, 0.61 * sc, (xx - 195) * 0.001, t, 4, calm: calm)
        }
        if let l = tim {
            let pop = GioiThieu.ease((t - 1.99) / 0.34)
            l.isHidden = pop <= 0
            if pop > 0 {
                l.position = CGPoint(x: 195, y: 292 - 34 * pop + 3 * cos(t * 3))
                l.setAffineTransform(CGAffineTransform(scaleX: pop, y: pop))
            }
        }
    }
    /** pos của homecoming: từ lối đi lượn lên cửa nhà (195, 302). */
    fileprivate static func duongVe(_ i: Int, _ v: CGFloat) -> CGPoint {
        let bend = ease((v - 0.43) / 0.23)
        return CGPoint(x: 90 + (22 + 88 * CGFloat(i)) * (1 - ease(v / 0.30)) + 105 * bend,
                       y: 502 - 82 * ease((v - 0.25) / 0.23) - 118 * ease((v - 0.63) / 0.37))
    }
    /** garden: giọt sương bay vòng tới chỗ trống, đồ trang trí mọc lên có nảy, ba chú lượn quanh. */
    private func vuon(_ t: CGFloat) {
        guard dos.count == 3, giots.count == 3, bos.count == 3 else { return }
        for (i, (_, _, x, y, h)) in GioiThieu.DO.enumerated() {
            let a = t - 0.66 - CGFloat(i) * 0.52, u = GioiThieu.cl(a / 0.46)
            if a < 0 && a > -0.65 {
                let v = GioiThieu.ease(1 + a / 0.65)
                giots[i].isHidden = false
                giots[i].position = CGPoint(x: 195 + (x - 195) * v, y: 218 + (y - 218) * v - 67 * sin(.pi * v))
            } else { giots[i].isHidden = true }
            if u <= 0 { dos[i].isHidden = true; bongDo[i].isHidden = true; continue }
            let s = GioiThieu.ease(u) + 0.27 * sin(.pi * u)
            dos[i].isHidden = false; dos[i].setAffineTransform(CGAffineTransform(scaleX: s, y: s))
            bongDo[i].isHidden = false; bongDo[i].setAffineTransform(CGAffineTransform(scaleX: s, y: s))
        }
        for (i, (_, k, x, y)) in GioiThieu.VUON.enumerated() {
            let I = CGFloat(i), a = t - 0.66 - I * 0.52
            bos[i].dat(x + 10 * cos(t * 1.6 + I), y + 7 * sin(t * 2.2 + I), 0.54, 0.13 * sin(t + I), t, a < 0 ? 5 : a < 0.6 ? 7 : 4, calm: calm)
            _ = k
        }
    }

    // ---------- lớp vẽ: vệt sáng, chùm sao, vòng lan, mũi tên ----------
    private func fxCan(_ t: CGFloat) -> Bool {
        switch page {
        case 2:
            let active = lit.firstIndex(where: { $0 == nil }) ?? -1
            if active >= 0 { return true }
            return !calm && lit.contains { ($0 ?? -9) > t - 1.7 }
        case 3: return !calm && t < 2.8
        case 4: return !calm && t < 2.5
        default: return false
        }
    }
    private func veFx(_ g: CGContext) {
        guard fxCo, bounds.width > 0 else { return }
        g.translateBy(x: lechC, y: 0); g.scaleBy(x: rongC / 390, y: bounds.height / 790)
        let t = tFx
        switch page {
        case 2:
            let active = lit.firstIndex(where: { $0 == nil }) ?? -1
            let last: CGFloat? = active >= 0 ? lit[1 - active] : nil
            let cueOn = calm || t >= (last.map { $0 + 1.09 } ?? 0)
            for i in 0..<2 {
                let y = 382 + 132 * CGFloat(i), k = i * 2, col = GioiThieu.COLS[k]
                guard let li = lit[i] else {
                    if i == active && cueOn { vet(g, y, k, t) }
                    continue
                }
                let dt = calm ? 2 : t - li
                if !calm && dt < 0.95 { aura(g, 299, y - 36 + 0.3 * GioiThieu.GU, 3.9 * GioiThieu.GU, dt / 0.95, i == 1 ? [0.26, 0.72, 1] : [1, 0.29, 0.31], 0.54) }
                burst(g, 299, y - 36, dt / 0.62, col, 51); burst(g, 232, y - 16, (dt - 1) / 0.53, col, 35)
                for j in 1...16 {
                    let v = GioiThieu.ease((dt - 0.024 * CGFloat(j)) / 1.08)
                    if v > 0 && v < 1 { shine(g, 81 + 151 * v, y - 4 - 12 * sin(.pi * v) + 4 * sin(CGFloat(j) * 2.3), 8, col, 0.82) }
                }
            }
        case 3:
            for i in 0..<3 {
                let a = t - 0.49 * CGFloat(i), col = GioiThieu.COLS[[3, 2, 0][i]]
                for j in 1...15 {
                    let v = GioiThieu.ease((a - 0.15 - CGFloat(j) * 0.019) / 1.02)
                    if v <= 0 || v >= 1 { continue }
                    let p = GioiThieu.duongVe(i, v)
                    shine(g, p.x + 4 * sin(CGFloat(j)), p.y + 20 * (1 - v), 9, col, 0.68)
                }
                burst(g, 195, 302, (a - 1.01) / 0.72, col, 63)
            }
        case 4:
            for (i, (_, _, x, y, h)) in GioiThieu.DO.enumerated() {
                let a = t - 0.66 - CGFloat(i) * 0.52
                burst(g, x, y - h * 0.48, a / 0.7, "#ffde6b", 56)
            }
        default: break
        }
    }
    private func shine(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ c: String, _ a: CGFloat) {
        if a <= 0.004 || r <= 0 { return }
        guard let im = CanhThang.quang(c, r > 24 ? 128 : 48) else { return }
        g.saveGState(); g.setAlpha(min(1, a)); g.setBlendMode(.plusLighter)
        g.draw(im, in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
        g.restoreGState()
    }
    private func glint(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ c: String) {
        if r <= 0 { return }
        g.saveGState(); g.translateBy(x: x, y: y); g.scaleBy(x: r, y: r)
        g.addPath(CanhThang.GLINT); g.setFillColor(DuongTG.hx(c)); g.fillPath()
        g.restoreGState()
    }
    /** burst của web: 19 ngôi sao bốn cánh toả ra rồi rơi nhẹ, xen màu đàn và trắng kem. */
    private func burst(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ u: CGFloat, _ col: String, _ r: CGFloat) {
        if u < 0 || u >= 1 || calm { return }
        g.saveGState(); g.setAlpha(1 - u * u)
        for j in 0..<19 {
            let a = CGFloat(j) * 2.4, d = (0.42 + CGFloat(j % 7) / 9) * r * (1 - pow(1 - u, 3))
            glint(g, x + cos(a) * d, y + sin(a) * d + u * u * 23, (1 - u) * CGFloat(j % 4 + 2), j % 2 == 1 ? col : "#fffbdd")
        }
        g.restoreGState()
    }
    /** aura8 của web: vòng sáng mảnh lan ra từ đèn vừa thắp, có quầng mờ hai bên, cộng sáng. */
    private func aura(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ q: CGFloat, _ col: [CGFloat], _ power: CGFloat) {
        let u = 1 - pow(1 - q, 2.6), r = u * 0.86, th = 0.11 - 0.094 * u, light = power * pow(1 - q, 1.25)
        var cs: [CGFloat] = [], loc: [CGFloat] = []
        for i in 0...60 {
            let d = CGFloat(i) / 60, dist = d - r, spec = exp(-pow(dist / th, 2)), halo = exp(-abs(dist) * 5.4)
            let lum = (1.02 * spec + 0.48 * halo + 0.095 * GioiThieu.cl((r - d) / max(0.001, 0.8 * r)) * (1 - u)) * light * GioiThieu.cl((1 - d) * 5)
            for v in col { cs.append(v + (1 - v) * spec * 0.55) }
            cs.append(GioiThieu.cl(lum)); loc.append(d)
        }
        guard let gr = CGGradient(colorSpace: CGColorSpaceCreateDeviceRGB(), colorComponents: cs, locations: loc, count: loc.count) else { return }
        g.saveGState(); g.setBlendMode(.plusLighter)
        g.clip(to: CGRect(x: x - w, y: y - w, width: 2 * w, height: 2 * w))
        g.drawRadialGradient(gr, startCenter: CGPoint(x: x, y: y), startRadius: 0, endCenter: CGPoint(x: x, y: y), endRadius: w, options: [])
        g.restoreGState()
    }
    private func nhat(_ c: Int, _ t: CGFloat) -> UIColor {
        let l = LIT[c].rgbArray0
        return UIColor(red: l[0] + (1 - l[0]) * t, green: l[1] + (250 / 255 - l[1]) * t, blue: l[2] + (232 / 255 - l[2]) * t, alpha: 1)
    }
    /** vet của web trên lối thẳng từ (90, y) dài 3,9 ô 47 điểm: mũi tên mảnh màu đàn trôi tới đèn, mỗi mũi có hai hạt ngọc theo sau. */
    private func vet(_ g: CGContext, _ y: CGFloat, _ c: Int, _ t: CGFloat) {
        let end: CGFloat = 3.9 - 0.08 - 0.06, start = min(0.4, end * 0.31), span = end - start
        let now: CGFloat = calm ? 0 : t, manh: CGFloat = 0.98
        let tint = nhat(c, 0.34).cgColor, core = nhat(c, 0.82)
        func sm(_ v0: CGFloat) -> CGFloat { let v = max(0, min(1, v0)); return v * v * (3 - 2 * v) }
        let step = span / max(2, (span / 0.96).rounded())
        let offset = calm ? step * 0.5 : (now * 0.84).truncatingRemainder(dividingBy: step)
        let width = min(0.125, max(0.094, 4.8 / 47), span * 0.25)
        g.saveGState(); g.translateBy(x: 90, y: y); g.scaleBy(x: 47, y: 47)
        for s in stride(from: start + offset, to: end, by: step) {
            let pulse: CGFloat = calm ? 0.65 : 0.5 + 0.5 * cos((s - now * 1.66) * 2.15)
            let a = manh * sm((s - start) / 0.3) * sm((end - s) / 0.28) * (0.77 + 0.23 * pulse)
            if a < 0.015 { continue }
            for n in 1...2 {
                let d = s - CGFloat(n) * 0.194
                if d <= start { break }
                let r = (n == 1 ? 0.034 : 0.021) * (0.89 + 0.17 * pulse), al = a * (n == 1 ? 0.83 : 0.55) * sm((d - start) / 0.16)
                dots[c].veO(g, CGRect(x: d - r * 3.6, y: -r * 3.6, width: r * 7.2, height: r * 7.2), .plusLighter, min(1, al))
                g.setFillColor(core.withAlphaComponent(min(1, al)).cgColor); g.fillEllipse(in: CGRect(x: d - r, y: -r, width: 2 * r, height: 2 * r))
            }
            g.saveGState(); g.translateBy(x: s, y: 0); g.scaleBy(x: width, y: width)
            dots[c].veO(g, CGRect(x: -2.35, y: -2.35, width: 4.7, height: 4.7), .plusLighter, min(1, a * (0.42 + 0.19 * pulse)))
            g.addPath(GameView.CHEVRON); g.setStrokeColor(tint); g.setLineWidth(0.5); g.setLineJoin(.round); g.setLineCap(.round)
            g.setAlpha(a * 0.45); g.strokePath()
            g.addPath(GameView.CHEVRON); g.setFillColor(core.cgColor); g.setAlpha(min(1, a)); g.fillPath()
            g.restoreGState()
        }
        g.restoreGState()
    }

    // ---------- ảnh vẽ sẵn ----------
    fileprivate static func cl(_ x: CGFloat) -> CGFloat { min(1, max(0, x)) }
    /** ease của phần giới thiệu web: smoothstep. */
    fileprivate static func ease(_ t: CGFloat) -> CGFloat { let c = cl(t); return c * c * (3 - 2 * c) }

    /** Lỗ soi quanh đèn hàng row (lessonMask của web): nền tối .64, khoét mờ quanh đèn, quanh lối từ đàn tới đèn; tan dần ở phần dưới. */
    private static var matAnh: [CGImage] = []
    private static let ciCtx = CIContext(options: [.cacheIntermediates: false])
    fileprivate static func taoMat(_ row: Int) -> CGImage? {
        let u = GU, x = 299 / u, y = (346 + 132 * CGFloat(row)) / u, track = (382 + 132 * CGFloat(row)) / u
        let start = CGPoint(x: 81 / u, y: track - 0.42)
        let right = x * u + u * 1.6 > 390
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = false; f.preferredRange = .standard
        let sz = CGSize(width: 780, height: 1580)
        let lo = UIGraphicsImageRenderer(size: sz, format: f).image { ctx in
            let g = ctx.cgContext
            g.scaleBy(x: 2 * u, y: 2 * u); g.setFillColor(UIColor.white.cgColor); g.setStrokeColor(UIColor.white.cgColor)
            func tron(_ a: CGFloat, _ b: CGFloat, _ r: CGFloat) { g.fillEllipse(in: CGRect(x: a - r, y: b - r, width: 2 * r, height: 2 * r)) }
            tron(x, y, 1.05); tron(x + (right ? -0.6 : 0.6), y + 0.95, 0.95)
            g.setLineWidth(1.05); g.setLineCap(.round); g.setLineJoin(.round)
            g.move(to: CGPoint(x: start.x, y: track)); g.addLine(to: CGPoint(x: x, y: track)); g.addLine(to: CGPoint(x: x, y: y)); g.strokePath()
            tron(start.x, start.y, 0.9)
        }
        guard let ci = CIImage(image: lo) else { return nil }
        let mo = ci.applyingGaussianBlur(sigma: Double(2 * u * 0.11)).cropped(to: ci.extent)
        guard let moCG = ciCtx.createCGImage(mo, from: ci.extent) else { return nil }
        return UIGraphicsImageRenderer(size: sz, format: f).image { ctx in
            let g = ctx.cgContext
            g.setFillColor(UIColor(red: 6 / 255, green: 9 / 255, blue: 30 / 255, alpha: 0.64).cgColor); g.fill(CGRect(origin: .zero, size: sz))
            g.saveGState(); g.translateBy(x: 0, y: sz.height); g.scaleBy(x: 1, y: -1)
            g.setBlendMode(.destinationOut); g.draw(moCG, in: CGRect(origin: .zero, size: sz)); g.restoreGState()
            let gr = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor.clear.cgColor, UIColor.black.cgColor] as CFArray, locations: [0, 1])!
            g.saveGState(); g.setBlendMode(.destinationOut); g.clip(to: CGRect(x: 0, y: 1030, width: 780, height: 550))
            g.drawLinearGradient(gr, start: CGPoint(x: 0, y: 1030), end: CGPoint(x: 0, y: 1190), options: [.drawsAfterEndLocation])
            g.restoreGState()
        }.cgImage
    }

    /** Dấu hỏi trang 1: chữ đậm 28, viền tím sẫm 5, ruột vàng kem. Trả về ảnh và gốc chữ (đường chân chữ) trong ảnh. */
    private static var hoiAnh: (UIImage, CGPoint)?
    fileprivate static func anhHoi() -> (UIImage, CGPoint)? {
        if let h = hoiAnh { return h }
        let font = UIFont.systemFont(ofSize: 28, weight: .black) as CTFont
        var ch: [UniChar] = Array("?".utf16), gl = [CGGlyph](repeating: 0, count: 1)
        guard CTFontGetGlyphsForCharacters(font, &ch, &gl, 1), let path = CTFontCreatePathForGlyph(font, gl[0], nil) else { return nil }
        let bb = path.boundingBoxOfPath, pad: CGFloat = 4
        let f = UIGraphicsImageRendererFormat(); f.scale = UIScreen.main.scale; f.opaque = false; f.preferredRange = .standard
        let img = UIGraphicsImageRenderer(size: CGSize(width: bb.width + 2 * pad, height: bb.height + 2 * pad), format: f).image { ctx in
            let g = ctx.cgContext
            g.translateBy(x: pad - bb.minX, y: pad + bb.maxY); g.scaleBy(x: 1, y: -1)
            g.addPath(path); g.setLineJoin(.round); g.setLineWidth(5); g.setStrokeColor(UIColor(hex: "#3D213F").cgColor); g.strokePath()
            g.addPath(path); g.setFillColor(UIColor(hex: "#FFE3A0").cgColor); g.fillPath()
        }
        let r = (img, CGPoint(x: pad - bb.minX, y: pad + bb.maxY))
        hoiAnh = r
        return r
    }

    /** Trái tim trang 3: tô hồng chuyển đỏ, viền vàng 3, vệt sáng, ngôi sao nhỏ ở góc (homecoming của web). Gốc (24, 24) nằm ở (30, 32) của ảnh. */
    fileprivate static let anhTim: UIImage = {
        let f = UIGraphicsImageRendererFormat(); f.scale = UIScreen.main.scale; f.opaque = false; f.preferredRange = .standard
        return UIGraphicsImageRenderer(size: CGSize(width: 60, height: 56), format: f).image { ctx in
            let g = ctx.cgContext
            g.translateBy(x: 6, y: 8)
            let tim = CaiDat.duong("M24 42C20 40 4 29 4 16C4 5 17 1 24 11C31 1 44 5 44 16C44 29 28 40 24 42Z")
            g.saveGState(); g.addPath(tim); g.clip()
            let gr = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: ["#ffb2a5", "#ff6476", "#e33559"].map { DuongTG.hx($0) } as CFArray, locations: [0, 0.5, 1])!
            g.drawLinearGradient(gr, start: CGPoint(x: 0, y: 5), end: CGPoint(x: 0, y: 42), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            g.restoreGState()
            g.setLineJoin(.round); g.setLineCap(.round)
            g.addPath(tim); g.setStrokeColor(DuongTG.hx("#ffe39a")); g.setLineWidth(3); g.strokePath()
            g.addPath(CaiDat.duong("M9 17Q10 9 17 11")); g.setStrokeColor(DuongTG.hx("#fff5d2")); g.setLineWidth(2.7); g.strokePath()
            g.translateBy(x: 45, y: 3); g.scaleBy(x: 5, y: 5)
            g.addPath(CanhThang.GLINT); g.setFillColor(DuongTG.hx("#fff0a3")); g.fillPath()
        }
    }()

    // ---------- đo khung hình (bản thử) ----------
    #if DEBUG
    private var doBD: CFTimeInterval = 0, doT0: CFTimeInterval = 0, doN = 0, doMax: CFTimeInterval = 0, doLast: CFTimeInterval = 0, doXong = false
    #endif
    /** Bản thử -doGT 1: bỏ 1 giây đầu, đo 6 giây khung hình của trang đang mở, ghi một dòng vào Documents/fps-gt.txt. */
    fileprivate func doKhung(_ l: CADisplayLink) {
        #if DEBUG
        defer { doLast = l.timestamp }
        guard !doXong, doLast > 0, UserDefaults.standard.bool(forKey: "doGT") else { return }
        if doBD == 0 { doBD = l.timestamp }
        if l.timestamp - doBD < 1 { return }
        if doT0 == 0 { doT0 = l.timestamp; return }
        doN += 1; doMax = max(doMax, l.timestamp - doLast)
        guard l.timestamp - doT0 >= 6 else { return }
        doXong = true
        let dong = String(format: "%@ | trang %d | %.1f khung/giây | khung chậm nhất %.1f ms\n", ISO8601DateFormatter().string(from: Date()), page, Double(doN) / (l.timestamp - doT0), doMax * 1000)
        if let d = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
            let f = d.appendingPathComponent("fps-gt.txt")
            if let h = try? FileHandle(forWritingTo: f) { h.seekToEndOfFile(); h.write(dong.data(using: .utf8)!); h.closeFile() } else { try? dong.write(to: f, atomically: true, encoding: .utf8) }
        }
        print("FPS GT", dong)
        #endif
    }
}

/** Một chú đom đóm của phần giới thiệu: quầng màu dưới bụng, hai cánh vỗ, thân (ảnh dd của bộ hình: 0 mặt thường, 1 mặt vui), quầng bụng.
 *  Toạ độ trong lớp theo đơn vị của firefly61 trên web (thân cao khoảng 93). */
private final class Bo {
    let goc = CALayer(), quang = CALayer(), than = CALayer(), bung = CALayer()
    let canh = [CALayer(), CALayer()]
    let k: Int
    private let kit: Kit
    private var mat = -1

    init(_ k: Int, kit: Kit, canh anh: CGImage?) {
        self.k = k; self.kit = kit
        let q = CanhThang.quang(GioiThieu.COLS[k], 128)
        quang.contents = q; quang.compositingFilter = "plusL"
        quang.bounds = CGRect(x: 0, y: 0, width: 102, height: 102); quang.position = CGPoint(x: 0, y: 34); quang.opacity = 0.65
        goc.addSublayer(quang)
        for c in canh {
            c.contents = anh; c.anchorPoint = CGPoint(x: 0, y: 0.5)
            c.bounds = CGRect(x: 0, y: 0, width: 61, height: 41.48); c.position = CGPoint(x: 0, y: -3); c.opacity = 0.68
            goc.addSublayer(c)
        }
        let kk = "dd\(COL[k])0"
        than.bounds = CGRect(x: 0, y: 0, width: 93 * kit.ratio(kk), height: 93)   // firefly61 cao từ râu (-46) tới đáy bụng (47)
        than.anchorPoint = CGPoint(x: kit.anchorX(kk), y: 0.5); than.position = .zero
        than.minificationFilter = .trilinear
        goc.addSublayer(than)
        bung.contents = q; bung.compositingFilter = "plusL"
        bung.bounds = CGRect(x: 0, y: 0, width: 54, height: 54); bung.position = CGPoint(x: 0, y: 39)
        goc.addSublayer(bung)
    }

    /** bug của web: lắc lư theo nhịp riêng, nghiêng bank, cỡ z, ở (x, y) trong khung 390 × 790. */
    func dat(_ x: CGFloat, _ y: CGFloat, _ z: CGFloat, _ bank: CGFloat, _ t: CGFloat, _ mood: Int, calm: Bool) {
        if z < 0.02 { goc.isHidden = true; return }
        goc.isHidden = false
        let a = t * (2.6 - CGFloat(k) * 0.15) + CGFloat(k) * 1.65
        goc.position = CGPoint(x: x + (calm ? 0 : 3 * z * cos(a * 0.74)), y: y + (calm ? 0 : 5 * sin(a) * z))
        goc.setAffineTransform(CGAffineTransform(scaleX: z, y: z).rotated(by: bank + (calm ? 0 : sin(a * 0.69) * 0.066)))
        hinh(t, mood, calm: calm)
    }

    /** actor + firefly61 của web: nét mặt theo tâm trạng (vui, lo, chờ, bay), cánh vỗ nhanh khi bay, bụng sáng theo nhịp. */
    func hinh(_ t: CGFloat, _ mood: Int, calm: Bool) {
        let K = CGFloat(k)
        let fl: CGFloat = calm ? 0.6 : 0.52 + 0.43 * sin((mood == 7 ? 35 : 15.2) * t + K * 4.3)
        let glow: CGFloat = calm ? 0.5 : 0.5 + 0.5 * sin(2.86 * t + K * 1.62)
        let s1 = (43 + glow * 8) / 51
        quang.setAffineTransform(CGAffineTransform(scaleX: s1, y: s1))
        let s2 = (21 + glow * 6) / 27
        bung.setAffineTransform(CGAffineTransform(scaleX: s2, y: s2)); bung.opacity = Float(0.43 + glow * 0.34)
        let th = -0.30 - 0.30 * fl
        for (i, c) in canh.enumerated() {
            c.setAffineTransform(CGAffineTransform(rotationAngle: th).concatenating(CGAffineTransform(scaleX: i == 0 ? -1 : 1, y: 1)))
        }
        let (face, joy) = Bo.matTheo(k, t, mood, calm)
        let m = face == 1 || joy ? 1 : face == 3 ? 3 : 0
        if m != mat { mat = m; than.contents = kit.img("dd\(COL[k])\(m)")?.cgImage }
    }

    /** faceFor của web: 0 mặt thường, 1 vui, 2 lo, 3 chớp mắt; joy là ăn mừng. Chớp mắt giữ nguyên ảnh đang hiện. */
    static func matTheo(_ k: Int, _ t: CGFloat, _ mood: Int, _ calm: Bool) -> (Int, Bool) {
        if calm { return (mood == 2 ? 2 : 0, false) }
        let rate: [CGFloat] = [1.09, 0.93, 0.96, 1.03], phase: [CGFloat] = [0.34, 1.9, 2.36, 4.12]
        let i = min(3, max(0, k))
        let u = (t * rate[i] + phase[i]).truncatingRemainder(dividingBy: 6.1)
        let blink = u < 0.135 || (u > 3.14 && u < 3.26)
        var face = 0, joy = false
        switch mood {
        case 2: face = u < 1.9 || (u > 3.65 && u < 4.54) ? 2 : 0
        case 5: face = u > 2.28 && u < 2.95 ? 2 : 0
        case 6: face = 2
        case 7: face = 1
        default:
            joy = mood == 4 && (u < 1.23 || (u > 4.3 && u < 5.5))
            face = (u > 2.25 && u < 3.18) || (mood == 1 && u < 1.1) ? 1 : 0
        }
        return (blink ? 3 : face, joy && !blink)
    }
}

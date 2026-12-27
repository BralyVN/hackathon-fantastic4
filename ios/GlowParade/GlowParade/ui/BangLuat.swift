import UIKit
import AVFoundation

/** Bảng Luật chơi (nút "?" trong màn và ở khu vườn). Bố cục của gói thiết kế 22/12 (§3, rulesPlayer của bản web): video 39:61 bên trái,
 *  cột chọn bài bên phải, thanh tiến độ vàng cao 3, hết bài thì tự sang bài kế; dưới là một câu ngắn của bài đang xem.
 *  Năm bài đầu là Màn 1–5; tiếp theo là các luật đã gặp, như thẻ vuốt của bản Android (đồng hồ cát, một chiều, cổng, vòng nấm, tách màu, nến).
 *  Luật chưa xem có chấm đỏ trên nút chọn và ở nút "?" (Progress.luatDa ghi các bài đã xem); luật có trong màn đang chơi có nhãn xanh trên video.
 *  Các tệp mp4 trong assets/vid quay từ chính app bằng cờ -quay (QuayLuat), không có chữ nên dùng chung cho mọi ngôn ngữ. */
enum BangLuat {
    /** Màn (đếm từ 0) gặp từng luật mới, như LUAT_MOI của bản Android. */
    static let LUAT_MOI: [Int: String] = [9: "mang", 10: "tim", 15: "xanh", 30: "gio", 40: "mui", 1: "cong", 2: "vong", 70: "tach", 80: "nen"]
    /** Khoá của năm bài Màn 1–5. Ba bài trong HOC_ROI vừa học xong ngay trong màn dạy nên không báo "mới". */
    static let BAI = ["t0", "doi", "mang", "nhuong", "mau"]
    private static let HOC_ROI: Set<String> = ["t0", "doi", "nhuong"]

    struct The { let k: String; let v: String; let ten: String; let c: String; let phu: String?; var co = false }

    /** Chu.plain của bản Android: bỏ thẻ HTML, <br> thành xuống dòng. */
    static func plain(_ s: String) -> String {
        s.replacingOccurrences(of: "<br\\s*/?>", with: "\n", options: .regularExpression)
         .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
    }
    private static func top(_ app: AppHost) -> Int { max(app.current + 1, app.progress.soThang() + 1) }
    private static var B: [String: Any] { Chu.raw("the_l") as? [String: Any] ?? [:] }
    static func s(_ k: String) -> String { plain(B[k] as? String ?? "") }

    /** Các bài đã mở, theo thứ tự gặp; co: các luật có trong màn đang chơi (GameView.coTrongMan). */
    static func ds(_ app: AppHost, co: Set<String>) -> [The] {
        let top = top(app)
        func mo(_ k: String) -> Bool { LUAT_MOI.contains { $0.value == k && $0.key + 1 <= top } }
        func t(_ k: String) -> String { plain(Chu.T(k)) }
        let bai = B["bai"] as? [String] ?? [], ten = B["ten_"] as? [String: Any] ?? [:]
        var out = [The]()
        for i in 0..<min(5, max(1, top)) where (i != 2 && i != 4) || top >= 10 {   // mạng nhện và ghép màu: từ Level 10
            var phu: String?
            if i == 2 && mo("mang") { phu = t("lm_mang") }
            // Công thức dùng khoảng trắng không ngắt: mỗi công thức không gãy giữa chừng, dấu chấm nằm cuối dòng
            if i == 4 { phu = [s("cam"), mo("tim") ? t("lm_tim") : "", mo("xanh") ? t("lm_xanh") : ""].filter { !$0.isEmpty }.map { $0.replacingOccurrences(of: " ", with: "\u{00A0}") }.joined(separator: "\u{00A0}· ") }
            out.append(The(k: BAI[i], v: "\(i + 1)", ten: bai[safe: i] ?? "", c: s(["c0", "c1", "c2", "c4", "c5"][i]), phu: phu))
        }
        for k in ["gio", "mui", "cong", "vong", "tach", "nen"] where mo(k) { out.append(The(k: k, v: k, ten: ten[k] as? String ?? "", c: t("lm_" + k), phu: nil)) }
        for i in out.indices { out[i].co = co.contains(out[i].k) }
        return out
    }
    private static func laMoi(_ k: String, _ da: Set<String>) -> Bool { !HOC_ROI.contains(k) && !da.contains(k) }

    /** Có bài chưa xem không (chấm đỏ ở nút "?"). */
    static func coMoi(_ app: AppHost) -> Bool { let da = app.progress.luatDa; return ds(app, co: []).contains { laMoi($0.k, da) } }

    /** bai: đang ở màn dạy thứ mấy (0…4) thì mở thẳng bài đó. daXem: gọi mỗi khi một bài mới được xem. */
    static func bang(_ app: AppHost, co: Set<String>, bai: Int? = nil, daXem: @escaping () -> Void, xong: @escaping () -> Void) -> Card {
        let k = Khoi(app, ds(app, co: co), bai: bai, daXem: daXem)
        let c = Ui.card(Chu.T("luat"), [k, Ui.nut(Chu.T("xong"), chinh: true) { k.dung(); xong() }])
        c.onBack = { k.dung(); xong() }
        return c
    }

    // ---------- video bên trái, cột chọn bài bên phải, câu ngắn ở dưới ----------
    final class Khoi: UIView, UIScrollViewDelegate {
        private let app: AppHost
        private let ds: [The]
        private let daXem: () -> Void
        private var da: Set<String>
        private let man = ManVideo()
        private let cot = UIScrollView(), hang = UIStackView(), moMep = CAGradientLayer()
        private var nuts = [NutBai]()
        private let khungChu = UIView(), cau = UILabel(), phu = UILabel()
        private var caoChu: NSLayoutConstraint!
        private var rongCu: CGFloat = 0
        private var nhanCo = UIView()
        private(set) var cur = -1
        private var calm: Bool { UIAccessibility.isReduceMotionEnabled }

        init(_ app: AppHost, _ ds: [The], bai: Int?, daXem: @escaping () -> Void) {
            self.app = app; self.ds = ds; self.daXem = daXem; da = app.progress.luatDa
            super.init(frame: .zero)
            hang.axis = .vertical; hang.spacing = dp(6)
            cot.showsVerticalScrollIndicator = false; cot.alwaysBounceVertical = false; cot.delegate = self; cot.addSubview(hang)
            for (i, d) in ds.enumerated() {
                let b = NutBai(i + 1, d.ten, moi: laMoi(d.k, da)); b.tag = i
                b.addTarget(self, action: #selector(chon(_:)), for: .touchUpInside)
                nuts.append(b); hang.addArrangedSubview(b)
            }
            cau.font = UIFont.systemFont(ofSize: dp(15), weight: .heavy); cau.textColor = UIColor(hex: "#E5E7FD")
            phu.font = UIFont.systemFont(ofSize: dp(13.5), weight: .bold); phu.textColor = UIColor(hex: "#B9C3EA")
            for l in [cau, phu] { l.numberOfLines = 0; l.textAlignment = .center; khungChu.addSubview(l) }
            let vach = [Khoi.vach(0xFFDD9D, 0x42), Khoi.vach(0xC2CEFF, 0x24), Khoi.vach(0xFFDD9D, 0x42)]
            for v in [man, cot, khungChu] + vach { v.translatesAutoresizingMaskIntoConstraints = false; addSubview(v) }
            hang.translatesAutoresizingMaskIntoConstraints = false
            let tl: CGFloat = 1.48 / 2.48, g = dp(10)
            caoChu = khungChu.heightAnchor.constraint(equalToConstant: dp(50))
            for v in vach { v.leadingAnchor.constraint(equalTo: leadingAnchor).isActive = true; v.trailingAnchor.constraint(equalTo: trailingAnchor).isActive = true }
            NSLayoutConstraint.activate([
                vach[0].topAnchor.constraint(equalTo: topAnchor),
                man.topAnchor.constraint(equalTo: vach[0].bottomAnchor, constant: g), man.leadingAnchor.constraint(equalTo: leadingAnchor, constant: dp(2)),
                man.widthAnchor.constraint(equalTo: widthAnchor, multiplier: tl, constant: -(g + dp(4)) * tl), man.heightAnchor.constraint(equalTo: man.widthAnchor, multiplier: 61 / 39),
                cot.leadingAnchor.constraint(equalTo: man.trailingAnchor, constant: g), cot.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -dp(2)),
                cot.topAnchor.constraint(equalTo: man.topAnchor), cot.bottomAnchor.constraint(equalTo: man.bottomAnchor),
                hang.leadingAnchor.constraint(equalTo: cot.contentLayoutGuide.leadingAnchor), hang.trailingAnchor.constraint(equalTo: cot.contentLayoutGuide.trailingAnchor),
                hang.topAnchor.constraint(equalTo: cot.contentLayoutGuide.topAnchor), hang.bottomAnchor.constraint(equalTo: cot.contentLayoutGuide.bottomAnchor, constant: -dp(2)),
                hang.widthAnchor.constraint(equalTo: cot.frameLayoutGuide.widthAnchor),
                vach[1].topAnchor.constraint(equalTo: man.bottomAnchor, constant: dp(12)),
                khungChu.topAnchor.constraint(equalTo: vach[1].bottomAnchor, constant: g), khungChu.leadingAnchor.constraint(equalTo: leadingAnchor, constant: dp(4)),
                khungChu.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -dp(4)), caoChu,
                vach[2].topAnchor.constraint(equalTo: khungChu.bottomAnchor, constant: g), vach[2].bottomAnchor.constraint(equalTo: bottomAnchor),
            ])
            nhanCo = Khoi.nhan(BangLuat.s("nay"), "#3FA764"); nhanCo.isHidden = true; nhanCo.isUserInteractionEnabled = false; man.addSubview(nhanCo)
            nhanCo.frame.origin = CGPoint(x: dp(8), y: dp(8))
            man.het = { [weak self] in guard let s = self, !s.calm, s.cur + 1 < s.ds.count else { return }; s.mo(s.cur + 1, chay: true) }
            // mở bài nào trước: màn dạy → bài của màn đó; rồi luật có trong màn mà chưa xem; luật mới nhất có trong màn; bài chưa xem; bài đầu
            let dau = bai.map { min($0, ds.count - 1) } ?? ds.firstIndex { $0.co && laMoi($0.k, da) } ?? ds.lastIndex { $0.co } ?? ds.firstIndex { laMoi($0.k, da) } ?? 0
            mo(dau, chay: !calm)
        }
        required init?(coder: NSCoder) { fatalError() }

        private static func vach(_ c: Int, _ a: CGFloat) -> UIView {
            let v = UIView(); v.backgroundColor = UIColor(rgb: c, a: a / 255); v.heightAnchor.constraint(equalToConstant: 1).isActive = true; return v
        }
        private static func nhan(_ t: String, _ nen: String) -> UIView {
            let l = Ui.text(11.5, bold: true, color: .white, t)
            let s = l.sizeThatFits(CGSize(width: 300, height: 40))
            let v = UIView(frame: CGRect(x: 0, y: 0, width: ceil(s.width) + dp(18), height: ceil(s.height) + dp(5)))
            v.backgroundColor = UIColor(hex: nen); v.layer.cornerRadius = v.bounds.height / 2
            v.layer.shadowColor = UIColor.black.cgColor; v.layer.shadowOpacity = 0.3; v.layer.shadowRadius = dp(2); v.layer.shadowOffset = CGSize(width: 0, height: dp(1))
            l.frame = CGRect(x: dp(9), y: dp(2), width: ceil(s.width), height: ceil(s.height)); v.addSubview(l)
            return v
        }

        // khung chữ cao theo câu dài nhất, để bảng không nhảy cỡ khi đổi bài
        private func doChu(_ d: The, _ w: CGFloat) -> (CGFloat, CGFloat) {
            func h(_ s: String, _ l: UILabel) -> CGFloat {
                s.isEmpty ? 0 : ceil((s as NSString).boundingRect(with: CGSize(width: w, height: .greatestFiniteMagnitude), options: [.usesLineFragmentOrigin, .usesFontLeading], attributes: [.font: l.font!], context: nil).height)
            }
            return (h(d.c, cau), h(d.phu ?? "", phu))
        }
        override func layoutSubviews() {
            super.layoutSubviews()
            let w = khungChu.bounds.width
            if w > 0 {
                if w != rongCu {
                    rongCu = w
                    caoChu.constant = ds.map { d -> CGFloat in let (a, b) = doChu(d, w); return a + (b > 0 ? b + dp(5) : 0) }.max() ?? 0
                }
                let (a, b) = doChu(ds[cur], w), cao = a + (b > 0 ? b + dp(5) : 0), y = max(0, (caoChu.constant - cao) / 2)
                cau.frame = CGRect(x: 0, y: y, width: w, height: a); phu.frame = CGRect(x: 0, y: y + a + dp(5), width: w, height: b)
            }
            // ít bài thì cột đứng giữa chiều cao video; nhiều bài thì cuộn, mép còn bài bị khuất thì mờ dần
            cot.layoutIfNeeded()
            let du = cot.bounds.height - hang.bounds.height
            cot.contentInset.top = max(0, du / 2)
            if du > 0 { cot.contentOffset.y = -du / 2 }
            veMep()
        }
        func scrollViewDidScroll(_ s: UIScrollView) { veMep() }
        private func veMep() {
            let H = cot.bounds.height, an = cot.contentSize.height - H
            guard H > 0, an > 1 else { cot.layer.mask = nil; return }
            let y = cot.contentOffset.y, m = dp(22) / H, tren = min(1, max(0, y / dp(16))), duoi = min(1, max(0, (an - y) / dp(16)))
            CATransaction.begin(); CATransaction.setDisableActions(true)
            moMep.frame = cot.bounds
            moMep.colors = [UIColor(white: 0, alpha: 1 - tren), .black, .black, UIColor(white: 0, alpha: 1 - duoi)].map { $0.cgColor }
            moMep.locations = [0, NSNumber(value: Double(m)), NSNumber(value: Double(1 - m)), 1]
            cot.layer.mask = moMep
            CATransaction.commit()
        }

        @objc private func chon(_ b: UIControl) { app.sfx.play("go", vol: 0.4); if b.tag == cur { man.lai() } else { mo(b.tag, chay: true) } }
        private func mo(_ n: Int, chay: Bool) {
            guard ds.indices.contains(n) else { return }
            cur = n
            let d = ds[n]
            for (i, b) in nuts.enumerated() { b.isSelected = i == n }
            cau.text = d.c; phu.text = d.phu ?? ""; nhanCo.isHidden = !d.co
            man.dat(d.v, ten: d.ten, phat: BangLuat.s("phat"), dung: BangLuat.s("tamdung"), chay: chay)
            if !da.contains(d.k) { da.insert(d.k); app.progress.luatDa = da; daXem() }
            nuts[n].moi = false
            setNeedsLayout()
            DispatchQueue.main.async { [weak self] in   // cuộn cho nút của bài đang xem hiện trọn trong cột
                guard let s = self, s.cot.contentSize.height > s.cot.bounds.height + 1 else { return }
                s.cot.scrollRectToVisible(s.nuts[n].frame.insetBy(dx: 0, dy: -dp(24)), animated: s.window != nil)
            }
        }
        /** Dừng video (đóng bảng). */
        func dung() { man.bo() }
        override func willMove(toWindow w: UIWindow?) { super.willMove(toWindow: w); if w == nil { dung() } }
    }

    /** Nút chọn bài: cao ít nhất 44, bo 12, số trong vòng tròn, chữ 13 rất đậm. Đang chọn thì vàng, chữ nâu. */
    final class NutBai: UIControl {
        private let mat = CAGradientLayer(), go = CALayer(), so = UILabel(), chu = UILabel(), cham = UIView()
        var moi: Bool { didSet { cham.isHidden = !moi } }
        init(_ n: Int, _ ten: String, moi: Bool) {
            self.moi = moi
            super.init(frame: .zero)
            for l in [go, mat] { l.cornerRadius = dp(12); layer.addSublayer(l) }
            mat.locations = [0, 0.58, 1]
            so.text = "\(n)"; so.textAlignment = .center; so.layer.cornerRadius = dp(10.5); so.layer.masksToBounds = true
            so.font = UIFont.systemFont(ofSize: dp(12.5), weight: .black); so.textColor = UIColor(hex: "#FFF1C7")
            chu.text = ten; chu.numberOfLines = 2; chu.font = UIFont.systemFont(ofSize: dp(13), weight: .heavy)
            chu.adjustsFontSizeToFitWidth = true; chu.minimumScaleFactor = 0.75
            for v in [so, chu] { v.translatesAutoresizingMaskIntoConstraints = false; v.isUserInteractionEnabled = false; addSubview(v) }
            cham.backgroundColor = UIColor(hex: "#FF5F6B"); cham.layer.cornerRadius = dp(4.5); cham.layer.borderWidth = 1; cham.layer.borderColor = UIColor(hex: "#1C294C").cgColor
            cham.isUserInteractionEnabled = false; cham.isHidden = !moi; addSubview(cham)
            NSLayoutConstraint.activate([
                heightAnchor.constraint(greaterThanOrEqualToConstant: dp(44)),
                so.leadingAnchor.constraint(equalTo: leadingAnchor, constant: dp(6)), so.centerYAnchor.constraint(equalTo: centerYAnchor),
                so.widthAnchor.constraint(equalToConstant: dp(21)), so.heightAnchor.constraint(equalToConstant: dp(21)),
                chu.leadingAnchor.constraint(equalTo: so.trailingAnchor, constant: dp(6)), chu.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -dp(4)),
                chu.topAnchor.constraint(greaterThanOrEqualTo: topAnchor, constant: dp(5)), chu.centerYAnchor.constraint(equalTo: centerYAnchor),
            ])
            isAccessibilityElement = true; accessibilityLabel = ten; accessibilityTraits = .button
            to()
        }
        required init?(coder: NSCoder) { fatalError() }
        private func to() {
            CATransaction.begin(); CATransaction.setDisableActions(true)
            mat.colors = (isSelected ? ["#FFF0A6", "#FFBC4F", "#F69B36"] : ["#26385B", "#26385B", "#26385B"]).map { UIColor(hex: $0).cgColor }
            go.backgroundColor = UIColor(hex: isSelected ? "#A1501B" : "#0D1834").cgColor
            CATransaction.commit()
            chu.textColor = UIColor(hex: isSelected ? "#592709" : "#E1E8FF")
            so.backgroundColor = isSelected ? UIColor(hex: "#853E19") : UIColor(rgb: 0x081435, a: 0.38)
            accessibilityTraits = isSelected ? [.button, .selected] : .button
        }
        override var isSelected: Bool { didSet { to() } }
        override var isHighlighted: Bool { didSet { alpha = isHighlighted ? 0.8 : 1 } }
        override func layoutSubviews() {
            super.layoutSubviews()
            CATransaction.begin(); CATransaction.setDisableActions(true)
            mat.frame = bounds; go.frame = bounds.offsetBy(dx: 0, dy: dp(2))
            CATransaction.commit()
            cham.frame = CGRect(x: bounds.width - dp(11), y: dp(2), width: dp(9), height: dp(9))
        }
    }

    /** Màn video 39:61 bo 15, tắt tiếng. Chạm để dừng / phát; dừng thì tối nhẹ và hiện nút tam giác. Thanh tiến độ vàng cao 3 ở đáy.
     *  Tự dừng khi app xuống nền. Tệp hỏng hay thiếu thì để nền xanh đêm. */
    final class ManVideo: UIControl {
        private let khung = UIView(), pl = AVPlayerLayer(), thanh = CALayer(), toi = UIView(), nutP = CAShapeLayer(), tamGiac = CAShapeLayer()
        private var player: AVPlayer?
        private var theoDoi: Any?
        private var nghe = [NSObjectProtocol]()
        private var nhan = ("", "", "")
        /** Gọi khi chạy hết bài. */
        var het: (() -> Void)?
        private var dangChay = false { didSet { toi.isHidden = dangChay; accessibilityLabel = (dangChay ? nhan.2 : nhan.1) + " · " + nhan.0 } }

        init() {
            super.init(frame: .zero)
            layer.shadowColor = UIColor(rgb: 0x020821).cgColor; layer.shadowOpacity = 0.46; layer.shadowRadius = 3; layer.shadowOffset = CGSize(width: 0, height: 2)
            khung.backgroundColor = UIColor(hex: "#0A1430"); khung.layer.cornerRadius = dp(15); khung.clipsToBounds = true; khung.isUserInteractionEnabled = false
            addSubview(khung)
            pl.videoGravity = .resizeAspectFill; khung.layer.addSublayer(pl)
            toi.backgroundColor = UIColor(rgb: 0x06102B, a: 0.22); khung.addSubview(toi)
            nutP.fillColor = UIColor(rgb: 0x0C193C, a: 0.87).cgColor; nutP.strokeColor = UIColor(hex: "#FFDB86").cgColor; nutP.lineWidth = dp(1.5)
            tamGiac.fillColor = UIColor(hex: "#FFF1C2").cgColor
            toi.layer.addSublayer(nutP); toi.layer.addSublayer(tamGiac)
            thanh.backgroundColor = UIColor(hex: "#FFCC59").cgColor; thanh.anchorPoint = CGPoint(x: 0, y: 0.5); khung.layer.addSublayer(thanh)
            addTarget(self, action: #selector(cham), for: .touchUpInside)
            isAccessibilityElement = true; accessibilityTraits = .button
            nghe.append(NotificationCenter.default.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in self?.dungLai() })
        }
        required init?(coder: NSCoder) { fatalError() }
        deinit { bo(); for n in nghe { NotificationCenter.default.removeObserver(n) } }

        override func layoutSubviews() {
            super.layoutSubviews()
            CATransaction.begin(); CATransaction.setDisableActions(true)
            khung.frame = bounds; pl.frame = bounds; toi.frame = bounds
            layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: dp(15)).cgPath
            thanh.bounds = CGRect(x: 0, y: 0, width: bounds.width, height: dp(3)); thanh.position = CGPoint(x: 0, y: bounds.height - dp(1.5))
            let c = CGPoint(x: bounds.midX, y: bounds.midY), r = dp(22)
            nutP.path = UIBezierPath(ovalIn: CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)).cgPath
            let t = UIBezierPath(), w = dp(16), h = dp(19), x = c.x - w / 2 + dp(2)
            t.move(to: CGPoint(x: x, y: c.y - h / 2)); t.addLine(to: CGPoint(x: x + w, y: c.y)); t.addLine(to: CGPoint(x: x, y: c.y + h / 2)); t.close()
            tamGiac.path = t.cgPath
            CATransaction.commit()
        }
        private func keo(_ u: Double) {
            CATransaction.begin(); CATransaction.setDisableActions(true)
            thanh.setAffineTransform(CGAffineTransform(scaleX: max(0.0001, min(1, CGFloat(u))), y: 1))
            CATransaction.commit()
        }
        func dat(_ key: String, ten: String, phat: String, dung: String, chay: Bool) {
            nhan = (ten, phat, dung); keo(0)
            let u = Res.url("vid/\(key).mp4")
            guard FileManager.default.fileExists(atPath: u.path) else { dangChay = false; return }
            if player == nil {
                let p = AVPlayer(); p.isMuted = true; p.preventsDisplaySleepDuringVideoPlayback = false; p.actionAtItemEnd = .pause
                theoDoi = p.addPeriodicTimeObserver(forInterval: CMTime(value: 1, timescale: 30), queue: .main) { [weak self] t in
                    guard let d = self?.player?.currentItem?.duration.seconds, d.isFinite, d > 0 else { return }
                    self?.keo(t.seconds / d)
                }
                nghe.append(NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: nil, queue: .main) { [weak self] n in
                    guard let s = self, let i = n.object as? AVPlayerItem, i === s.player?.currentItem else { return }
                    s.keo(1); s.dangChay = false; s.het?()
                })
                player = p; pl.player = p
            }
            player?.replaceCurrentItem(with: AVPlayerItem(url: u))
            if chay { player?.play() }
            dangChay = chay
        }
        /** Phát lại từ đầu bài đang mở. */
        func lai() { player?.seek(to: .zero, toleranceBefore: .zero, toleranceAfter: .zero); player?.play(); dangChay = player != nil }
        @objc private func cham() {
            guard let p = player else { return }
            if dangChay { dungLai(); return }
            if let i = p.currentItem, i.duration.isNumeric, p.currentTime() >= i.duration { lai() } else { p.play(); dangChay = true }
        }
        private func dungLai() { player?.pause(); dangChay = false }
        /** Bỏ hẳn máy phát (đóng bảng). */
        func bo() {
            if let t = theoDoi { player?.removeTimeObserver(t); theoDoi = nil }
            player?.pause(); player = nil; pl.player = nil
        }
    }
}

import UIKit
import AVFoundation

/** Bảng Luật chơi dạng thẻ vuốt (ui/TheLuat.kt + Intro.helpCard của bản Android, base 6.1 F20; nút "?" trên thanh trên).
 *  Mỗi thẻ: video ngắn lặp lại, tắt tiếng (các tệp mp4 trong assets/vid, quay từ giao diện 19/12) + tên luật + một câu ngắn.
 *  Chỉ hiện các luật đã gặp; luật có trong màn đang chơi xếp lên đầu và có nhãn xanh "Có trong màn này";
 *  thẻ chưa xem có nhãn đỏ "Mới" và chấm đỏ ở nút "?" (Progress.luatDa ghi các thẻ đã xem). */
enum BangLuat {
    /** Màn (đếm từ 0) gặp từng luật mới, như LUAT_MOI của bản Android. */
    static let LUAT_MOI: [Int: String] = [9: "mang", 10: "tim", 15: "xanh", 30: "gio", 40: "mui", 50: "cong", 60: "vong", 70: "tach", 80: "nen"]
    /** Màn mở từng thẻ ôn lại sáu điều học ở năm màn đầu (Hinh.MAN_THE của bản Android). */
    static let MAN_THE = [1, 2, 3, 3, 4, 5]

    struct The { let k: String; let v: String; let c: String; let phu: String?; var co = false }

    /** Chu.plain của bản Android: bỏ thẻ HTML, <br> thành xuống dòng. */
    static func plain(_ s: String) -> String {
        s.replacingOccurrences(of: "<br\\s*/?>", with: "\n", options: .regularExpression)
         .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
    }
    private static func top(_ app: AppHost) -> Int { app.progress.moHet ? app.levels.count : max(app.current + 1, app.progress.soThang() + 1) }
    private static var B: [String: Any] { Chu.raw("the_l") as? [String: Any] ?? [:] }
    private static func s(_ k: String) -> String { plain(B[k] as? String ?? "") }

    /** Các thẻ đã mở; co: các luật có trong màn đang chơi (GameView.coTrongMan) — xếp lên đầu, giữ thứ tự các thẻ còn lại. */
    static func ds(_ app: AppHost, co: Set<String>) -> [The] {
        let top = top(app)
        func mo(_ k: String) -> Bool { LUAT_MOI.contains { $0.value == k && $0.key + 1 <= top } }
        func t(_ k: String) -> String { plain(Chu.T(k)) }
        var out = [The]()
        if MAN_THE[2] <= top { out.append(The(k: "mang", v: "t2", c: s("c2"), phu: mo("mang") ? t("lm_mang") : nil)) }
        if MAN_THE[5] <= top {
            let phu = [s("cam"), mo("tim") ? t("lm_tim") : "", mo("xanh") ? t("lm_xanh") : ""].filter { !$0.isEmpty }.joined(separator: " · ")
            out.append(The(k: "mau", v: "t5", c: s("c5"), phu: phu))
        }
        for k in ["gio", "mui", "cong", "vong", "tach", "nen"] where mo(k) { out.append(The(k: k, v: k, c: t("lm_" + k), phu: nil)) }
        if out.isEmpty { out.append(The(k: "t0", v: "t0", c: s("c0"), phu: nil)) }   // Màn 1–2: một thẻ cơ bản
        for i in out.indices { out[i].co = co.contains(out[i].k) }
        return out.filter { $0.co } + out.filter { !$0.co }
    }

    /** Có thẻ chưa xem không (chấm đỏ ở nút "?"). */
    static func coMoi(_ app: AppHost) -> Bool { let da = app.progress.luatDa; return ds(app, co: []).contains { !da.contains($0.k) } }

    /** Bảng Luật chơi mở từ màn chơi (tuMan): khối thẻ vuốt và nút Xong. daXem: gọi mỗi khi một thẻ mới được xem. */
    static func bang(_ app: AppHost, co: Set<String>, daXem: @escaping () -> Void, xong: @escaping () -> Void) -> Card {
        let k = Khoi(app, ds(app, co: co), daXem: daXem)
        let c = Ui.card(Chu.T("luat"), [k, Ui.nut(Chu.T("xong"), chinh: true) { k.dung(); xong() }])
        c.onBack = { k.dung(); xong() }
        return c
    }

    // ---------- khối thẻ vuốt + hàng ‹ chấm › ----------
    final class Khoi: UIView, UIScrollViewDelegate {
        private let app: AppHost
        private let ds: [The]
        private let daXem: () -> Void
        private var da: Set<String>
        private let cuon = UIScrollView()
        private let hang = UIStackView()
        private var vids = [VidBox]()
        private var nhanMoi = [UIView?]()
        private let dots = UIStackView()
        private var dotW = [NSLayoutConstraint]()
        private let truoc = NutTron(phai: false), sau = NutTron(phai: true)
        private(set) var cur = -1

        init(_ app: AppHost, _ ds: [The], daXem: @escaping () -> Void) {
            self.app = app; self.ds = ds; self.daXem = daXem; da = app.progress.luatDa
            super.init(frame: .zero)
            let ten = BangLuat.B["ten_"] as? [String: Any] ?? [:]
            cuon.isPagingEnabled = true; cuon.showsHorizontalScrollIndicator = false; cuon.delegate = self; cuon.clipsToBounds = true
            hang.axis = .horizontal; hang.alignment = .fill; hang.distribution = .fillEqually
            cuon.addSubview(hang); addSubview(cuon)
            for v in [cuon, hang] as [UIView] { v.translatesAutoresizingMaskIntoConstraints = false }
            NSLayoutConstraint.activate([
                cuon.topAnchor.constraint(equalTo: topAnchor), cuon.leadingAnchor.constraint(equalTo: leadingAnchor), cuon.trailingAnchor.constraint(equalTo: trailingAnchor),
                hang.topAnchor.constraint(equalTo: cuon.contentLayoutGuide.topAnchor), hang.bottomAnchor.constraint(equalTo: cuon.contentLayoutGuide.bottomAnchor),
                hang.leadingAnchor.constraint(equalTo: cuon.contentLayoutGuide.leadingAnchor), hang.trailingAnchor.constraint(equalTo: cuon.contentLayoutGuide.trailingAnchor),
                cuon.heightAnchor.constraint(equalTo: hang.heightAnchor)])
            for d in ds {
                let page = UIStackView(); page.axis = .vertical; page.alignment = .center; page.spacing = 0
                page.isLayoutMarginsRelativeArrangement = true; page.layoutMargins = UIEdgeInsets(top: 0, left: dp(6), bottom: 0, right: dp(6))
                // khung ảnh hổ phách bo 20, video bo 16 bên trong
                let anh = KhungVang()
                let vb = VidBox(d.v); vids.append(vb)
                anh.addSubview(vb); vb.translatesAutoresizingMaskIntoConstraints = false
                NSLayoutConstraint.activate([vb.topAnchor.constraint(equalTo: anh.topAnchor, constant: dp(4)), vb.leadingAnchor.constraint(equalTo: anh.leadingAnchor, constant: dp(4)),
                                             vb.trailingAnchor.constraint(equalTo: anh.trailingAnchor, constant: -dp(4)), vb.bottomAnchor.constraint(equalTo: anh.bottomAnchor, constant: -dp(4)),
                                             vb.widthAnchor.constraint(equalToConstant: dp(192 * 480 / 500)), vb.heightAnchor.constraint(equalToConstant: dp(192))])
                if d.co { let n = Khoi.nhan(BangLuat.s("nay"), "#3FA764"); anh.addSubview(n); n.frame.origin = CGPoint(x: dp(10), y: dp(10)) }
                var moi: UIView?
                if !da.contains(d.k) {
                    let n = Khoi.nhan(BangLuat.s("moi"), "#FF5F6B"), w = n.bounds.width, h = n.bounds.height
                    anh.addSubview(n); n.translatesAutoresizingMaskIntoConstraints = false
                    NSLayoutConstraint.activate([n.topAnchor.constraint(equalTo: anh.topAnchor, constant: dp(8)), n.trailingAnchor.constraint(equalTo: anh.trailingAnchor, constant: -dp(8)),
                                                 n.widthAnchor.constraint(equalToConstant: w), n.heightAnchor.constraint(equalToConstant: h)])
                    moi = n
                }
                nhanMoi.append(moi)
                page.addArrangedSubview(anh)
                let tl = Ui.text(18, bold: true, color: UIColor(hex: "#FFE3A0"), center: true, ten[d.k] as? String ?? "")
                Ui.shadow(tl, UIColor(hex: "#75401C"), dy: dp(2))
                tl.numberOfLines = 0
                page.addArrangedSubview(tl); page.setCustomSpacing(dp(5), after: anh); page.setCustomSpacing(dp(5), after: tl)
                let cl = Ui.text(15, bold: true, color: UIColor(hex: "#DEE5FF"), center: true, plain(d.c)); cl.numberOfLines = 0
                page.addArrangedSubview(cl)
                if let p = d.phu, !p.isEmpty {
                    let pl = Ui.text(13.5, bold: true, color: UIColor(hex: "#B9C3EA"), center: true, p); pl.numberOfLines = 0
                    page.setCustomSpacing(dp(6), after: cl); page.addArrangedSubview(pl)
                }
                for v in page.arrangedSubviews where v is UILabel { v.widthAnchor.constraint(equalTo: page.layoutMarginsGuide.widthAnchor).isActive = true }
                page.setCustomSpacing(dp(10), after: anh)
                // canh trên: thẻ ngắn hơn thì phần dư nằm dưới
                let o = UIView(); o.addSubview(page); page.translatesAutoresizingMaskIntoConstraints = false
                NSLayoutConstraint.activate([page.topAnchor.constraint(equalTo: o.topAnchor), page.leadingAnchor.constraint(equalTo: o.leadingAnchor),
                                             page.trailingAnchor.constraint(equalTo: o.trailingAnchor), page.bottomAnchor.constraint(lessThanOrEqualTo: o.bottomAnchor)])
                hang.addArrangedSubview(o)
                o.widthAnchor.constraint(equalTo: cuon.frameLayoutGuide.widthAnchor).isActive = true
            }
            // hàng ‹ chấm ›
            dots.axis = .horizontal; dots.spacing = dp(6); dots.alignment = .center
            for i in ds.indices {
                let d = UIControl(); d.layer.cornerRadius = dp(4); d.tag = i
                d.addTarget(self, action: #selector(chamDot(_:)), for: .touchUpInside)
                d.heightAnchor.constraint(equalToConstant: dp(8)).isActive = true
                let w = d.widthAnchor.constraint(equalToConstant: dp(8)); w.isActive = true; dotW.append(w)
                dots.addArrangedSubview(d)
            }
            truoc.addTarget(self, action: #selector(lui), for: .touchUpInside)
            sau.addTarget(self, action: #selector(toi), for: .touchUpInside)
            let giua = UIView(); giua.addSubview(dots); dots.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([dots.centerXAnchor.constraint(equalTo: giua.centerXAnchor), dots.centerYAnchor.constraint(equalTo: giua.centerYAnchor)])
            let nav = UIStackView(arrangedSubviews: [truoc, giua, sau]); nav.axis = .horizontal; nav.alignment = .center
            for b in [truoc, sau] { b.widthAnchor.constraint(equalToConstant: dp(44)).isActive = true; b.heightAnchor.constraint(equalToConstant: dp(47)).isActive = true }
            addSubview(nav); nav.translatesAutoresizingMaskIntoConstraints = false
            NSLayoutConstraint.activate([nav.topAnchor.constraint(equalTo: cuon.bottomAnchor, constant: dp(12)), nav.leadingAnchor.constraint(equalTo: leadingAnchor, constant: dp(6)),
                                         nav.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -dp(6)), nav.bottomAnchor.constraint(equalTo: bottomAnchor)])
            nav.isHidden = ds.count < 2
        }
        required init?(coder: NSCoder) { fatalError() }

        private static func nhan(_ t: String, _ nen: String) -> UIView {
            let l = Ui.text(12.5, bold: true, color: .white, t)
            let s = l.sizeThatFits(CGSize(width: 300, height: 40))
            let v = UIView(frame: CGRect(x: 0, y: 0, width: ceil(s.width) + dp(20), height: ceil(s.height) + dp(5)))
            v.backgroundColor = UIColor(hex: nen); v.layer.cornerRadius = v.bounds.height / 2
            v.layer.shadowColor = UIColor.black.cgColor; v.layer.shadowOpacity = 0.3; v.layer.shadowRadius = dp(2); v.layer.shadowOffset = CGSize(width: 0, height: dp(1))
            l.frame = CGRect(x: dp(10), y: dp(2), width: ceil(s.width), height: ceil(s.height)); v.addSubview(l)
            return v
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            if cur < 0 && cuon.bounds.width > 0 { toiTrang(0) }
        }

        @objc private func chamDot(_ d: UIControl) { app.sfx.play("go", vol: 0.4); di(d.tag) }
        @objc private func lui() { app.sfx.play("go", vol: 0.4); di(cur - 1) }
        @objc private func toi() { app.sfx.play("go", vol: 0.4); di(cur + 1) }
        func di(_ n: Int) {
            let k = max(0, min(ds.count - 1, n))
            cuon.setContentOffset(CGPoint(x: CGFloat(k) * cuon.bounds.width, y: 0), animated: true)
            toiTrang(k)
        }
        func scrollViewDidEndDecelerating(_ s: UIScrollView) {
            guard s.bounds.width > 0 else { return }
            toiTrang(Int((s.contentOffset.x / s.bounds.width).rounded()))
        }
        private func toiTrang(_ n: Int) {
            if n == cur || n < 0 || n >= ds.count { return }
            cur = n
            for (i, v) in vids.enumerated() { if i == n { v.play() } else { v.stop() } }
            let k = ds[n].k
            if !da.contains(k) {
                da.insert(k); app.progress.luatDa = da; daXem()
                if let m = nhanMoi[n] { after(1.2) { UIView.animate(withDuration: 0.4) { m.alpha = 0 } } }
            }
            veDots(n)
        }
        private func veDots(_ n: Int) {
            for (i, d) in dots.arrangedSubviews.enumerated() {
                dotW[i].constant = dp(i == n ? 22 : 8)
                d.backgroundColor = UIColor(hex: i == n ? "#FFD278" : !da.contains(ds[i].k) ? "#FF5F6B" : "#4D5A8C")
            }
            truoc.alpha = n == 0 ? 0.28 : 1; truoc.isEnabled = n > 0
            sau.alpha = n == ds.count - 1 ? 0.28 : 1; sau.isEnabled = n < ds.count - 1
            UIView.animate(withDuration: 0.2) { self.dots.layoutIfNeeded() }
        }
        /** Dừng mọi video (đóng bảng). */
        func dung() { for v in vids { v.stop() } }
        override func willMove(toWindow w: UIWindow?) { super.willMove(toWindow: w); if w == nil { dung() } }
    }

    /** Khung hổ phách quanh video: chuyển màu #F6D58A → #C98A3A, bo 20, bóng nhẹ. */
    final class KhungVang: UIView {
        private let g = CAGradientLayer()
        override init(frame: CGRect) {
            super.init(frame: frame)
            g.colors = [UIColor(hex: "#F6D58A").cgColor, UIColor(hex: "#C98A3A").cgColor]
            g.startPoint = CGPoint(x: 0, y: 0); g.endPoint = CGPoint(x: 1, y: 1); g.cornerRadius = dp(20)
            layer.addSublayer(g)
            layer.shadowColor = UIColor.black.cgColor; layer.shadowOpacity = 0.35; layer.shadowRadius = dp(4); layer.shadowOffset = CGSize(width: 0, height: dp(2))
        }
        required init?(coder: NSCoder) { fatalError() }
        override func layoutSubviews() { super.layoutSubviews(); CATransaction.begin(); CATransaction.setDisableActions(true); g.frame = bounds; CATransaction.commit() }
    }

    /** Ô video lặp lại, tắt tiếng; tệp hỏng hay thiếu thì để nền xanh đêm. */
    final class VidBox: UIView {
        private let key: String
        private var player: AVQueuePlayer?
        private var looper: AVPlayerLooper?
        private let pl = AVPlayerLayer()
        init(_ key: String) {
            self.key = key
            super.init(frame: .zero)
            backgroundColor = UIColor(hex: "#12244A"); layer.cornerRadius = dp(16); clipsToBounds = true
            pl.videoGravity = .resizeAspectFill
            layer.addSublayer(pl)
        }
        required init?(coder: NSCoder) { fatalError() }
        override func layoutSubviews() { super.layoutSubviews(); CATransaction.begin(); CATransaction.setDisableActions(true); pl.frame = bounds; CATransaction.commit() }
        func play() {
            if player == nil {
                let u = Res.url("vid/\(key).mp4")
                guard FileManager.default.fileExists(atPath: u.path) else { return }
                let p = AVQueuePlayer(); p.isMuted = true; p.preventsDisplaySleepDuringVideoPlayback = false
                looper = AVPlayerLooper(player: p, templateItem: AVPlayerItem(url: u))
                player = p; pl.player = p
            }
            player?.play()
        }
        func stop() { player?.pause(); looper?.disableLooping(); looper = nil; player = nil; pl.player = nil }
    }

    /** Nút tròn ‹ › tím (F32 .tlb): #8875bd → #685099 → #4b347b, viền #c8b5f7, gờ #20163f. */
    final class NutTron: UIControl {
        private let go = CALayer(), mat = CAGradientLayer(), mui = CAShapeLayer()
        private let phai: Bool
        init(phai: Bool) {
            self.phai = phai
            super.init(frame: .zero)
            go.backgroundColor = UIColor(hex: "#20163F").cgColor
            mat.colors = ["#8875BD", "#685099", "#4B347B"].map { UIColor(hex: $0).cgColor }
            mat.borderColor = UIColor(hex: "#C8B5F7").cgColor; mat.borderWidth = dp(1.5)
            mui.strokeColor = UIColor(hex: "#FFF3D2").cgColor; mui.fillColor = nil; mui.lineCap = .round; mui.lineJoin = .round; mui.lineWidth = dp(3.2)
            for l in [go, mat, mui] { layer.addSublayer(l) }
            accessibilityLabel = phai ? "›" : "‹"
        }
        required init?(coder: NSCoder) { fatalError() }
        override func layoutSubviews() {
            super.layoutSubviews()
            CATransaction.begin(); CATransaction.setDisableActions(true)
            let s = min(bounds.width, bounds.height - dp(3))
            let r = CGRect(x: (bounds.width - s) / 2, y: 0, width: s, height: s)
            go.frame = r.offsetBy(dx: 0, dy: dp(3)); go.cornerRadius = s / 2
            mat.frame = r; mat.cornerRadius = s / 2
            let k = s / 44, p = UIBezierPath(), ox = r.midX - 10 * k, oy = r.midY - 10 * k
            if phai { p.move(to: CGPoint(x: ox + 7.5 * k, y: oy + 4 * k)); p.addLine(to: CGPoint(x: ox + 13.5 * k, y: oy + 10 * k)); p.addLine(to: CGPoint(x: ox + 7.5 * k, y: oy + 16 * k)) }
            else { p.move(to: CGPoint(x: ox + 12.5 * k, y: oy + 4 * k)); p.addLine(to: CGPoint(x: ox + 6.5 * k, y: oy + 10 * k)); p.addLine(to: CGPoint(x: ox + 12.5 * k, y: oy + 16 * k)) }
            mui.path = p.cgPath
            CATransaction.commit()
        }
        override var isHighlighted: Bool { didSet { transform = isHighlighted ? CGAffineTransform(scaleX: 0.92, y: 0.92) : .identity } }
    }
}

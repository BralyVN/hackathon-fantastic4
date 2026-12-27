// Màn Home: bản đồ vẽ tay cuộn dọc, 5 khu nối nhau, nút level nằm trên đường đi, trang trí ngay trên bản đồ (theo Home 6 ngày 25/12).
// Thay cho khu vườn cũ (GardenScreen, bản Debug còn xem được bằng -vuonCu 1). Phần khay món và chỗ đặt ở HomeTrangTri.swift.
import UIKit

final class HomeMoi: UIView {
    private let app: AppHost, art: GardenArt
    private let cuonV = CuonNut(), tren = CAGradientLayer(), duoi = CAGradientLayer()
    private let mepTren = CAGradientLayer(), mepDuoi = CAGradientLayer()   // hai đầu bản đồ tan vào nền
    private var doms = [CALayer](), nuts = [NutLevel](), chams = [CALayer]()
    /// Nunito Black như bản thiết kế (giấy phép OFL). Ba tệp: chữ cơ bản, dấu tiếng Việt, Latin mở rộng; chữ khác (Hindi…) lùi về phông máy.
    private static let nunito: [UIFontDescriptor] = (0..<3).compactMap { i in
        guard let d = Res.data("phong/nunito\(i).woff2"),
              let a = CTFontManagerCreateFontDescriptorsFromData(d as CFData) as? [CTFontDescriptor], let x = a.first else { return nil }
        return (x as UIFontDescriptor).addingAttributes([UIFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String): [2003265652: 950]])
    }
    static func chu(_ s: CGFloat) -> UIFont {
        guard let a = nunito.first else { let f = UIFont.systemFont(ofSize: s, weight: .black); return f.fontDescriptor.withDesign(.rounded).map { UIFont(descriptor: $0, size: s) } ?? f }
        return UIFont(descriptor: a.addingAttributes([.cascadeList: Array(nunito.dropFirst())]), size: s)
    }
    /// Một khu trên bản đồ: tranh nền, 20 nút, 38 chấm nối, dải mây + biển tên ở mép dưới (khu 1 không có).
    private struct Khu { let h: CGFloat, cho: [CGPoint], cham: [CGPoint], dat: [CGRect]; let nen = UIImageView(); var may: DaiMay?, bien: BienKhu?; var y: CGFloat = 0 }
    private var ks = [Khu](), dangNap = Set<Int>()
    private let moDau = UIVisualEffectView(effect: UIBlurEffect(style: .dark)), moMat = CAGradientLayer()
    private let dem = UIView(), demNen = UIImageView(), demGiot = UIImageView(), demSo: UILabel = { let l = Ui.text(17, bold: true, color: Ui.PAPER_TEXT); l.font = HomeMoi.chu(dp(17)); return l }()
    private var hoi: Phim!, cd: Phim!, trang: GardenGoBtn!, choi: GardenGoBtn!
    private let hang = UIView(), hangNen = CAGradientLayer()
    private var khu = [GardenKhuNut](), khuXem = -1
    /** Lần mở tới vào thẳng phần trang trí (bấm "Ra vườn trang trí" ở thẻ thắng). */
    static var moTrang = false
    private let thap: WinInfo?, hetMan: Bool, vaoTrang = HomeMoi.moTrang
    /** Đang mở khay trang trí hay bảng Chọn khu: chưa mời bật lời nhắc. */
    var dangBan: Bool { trangTri || bangKhu != nil || quaMoi }
    private weak var bangKhu: BangKhu?
    private var suongHien = 0   // số trên bộ đếm, chậm hơn tiến độ trong lúc giọt sương đang bay
    private let chamLuat = UIView()
    private var toi = 0, daCuon = false, M: CGFloat = 0
    // trang trí: đang bật hay không, chỗ đang chọn, món đang cầm
    private var chos = [ChoDat](), khay: KhayMon!, trangTri = false, choChon: Int?, monChon: String?
    private let baoV = UIView(), baoChu = UILabel(), chamDo = UIView(); private var baoLan = 0
    private var pr: Progress { app.progress }

    init(app: AppHost, thap: WinInfo? = nil) {
        app.progress.nhap = nil; self.app = app; self.thap = thap; hetMan = (0..<app.levels.count).allSatisfy { app.progress.stars($0) > 0 }; art = GardenArt.lay(app.kit, app.levels)
        super.init(frame: .zero)
        backgroundColor = UIColor(hex: "#060d24"); accessibilityViewIsModal = true
        let ten = (Chu.raw("tg") as? [Any] ?? []).map { ($0 as? String) ?? "" }
        for o in (Res.json("vuon/home.json") as? [[String: Any]] ?? []) {
            ks.append(Khu(h: GardenData.so(o["h"], 4), cho: (o["cho"] as? [Any] ?? []).map { GardenData.pt($0) }, cham: (o["cham"] as? [Any] ?? []).map { GardenData.pt($0) }, dat: (o["dat"] as? [[NSNumber]] ?? []).map { CGRect(x: $0[0].doubleValue, y: $0[1].doubleValue, width: $0[2].doubleValue, height: $0[3].doubleValue) }))
        }
        toi = (0..<app.levels.count).first { app.progress.stars($0) <= 0 } ?? app.levels.count - 1
        cuonV.contentInsetAdjustmentBehavior = .never; cuonV.showsVerticalScrollIndicator = false; cuonV.delegate = self
        addSubview(cuonV)
        for k in ks.indices { ks[k].nen.contentMode = .scaleToFill; ks[k].nen.backgroundColor = UIColor(hex: ["#0f3b33", "#6f8fb5", "#5c1746", "#06373f", "#7d4038"][k]); cuonV.addSubview(ks[k].nen) }
        mepTren.colors = ["#060d24", "#060d2400"].map { DuongTG.hx($0) }; mepDuoi.colors = ["#060d2400", "#060d24"].map { DuongTG.hx($0) }
        cuonV.layer.addSublayer(mepTren); cuonV.layer.addSublayer(mepDuoi)
        // mây và biển nằm trên mọi tranh, dưới nút level
        let mau: [[String]] = [[], ["#3d7f92", "#1d5573", "#2c7089", "#0d2b52"], ["#8d5ba6", "#5b3a86", "#7a4a9b", "#2c1a5c"], ["#3f7488", "#2b4c78", "#335f80", "#241a52"], ["#8b6183", "#5a417a", "#7a5480", "#1f1a55"]]
        for k in ks.indices.dropFirst() {
            let xong = (k * 20..<k * 20 + 20).filter { app.progress.stars($0) > 0 }.count
            let m = DaiMay(mau[k]), b = BienKhu(art, anh: anhKhu(k), ten: Chu.T("hk_ten", ["n": k + 1, "t": tenKhu(k)]), dem: Chu.T("hk_dem", ["a": xong, "b": 20]))
            cuonV.addSubview(m); cuonV.addSubview(b); ks[k].may = m; ks[k].bien = b
        }
        let lo = ["#b9713a", "#a9692d", "#c26a9c", "#3f8a80", "#b06a38"]
        for k in ks.indices { for d in 0..<ks[k].cham.count {
            let l = CALayer(), sang = k * 20 + d / 2 < toi
            l.backgroundColor = UIColor(hex: sang ? "#fffbe0" : lo[k]).cgColor
            if sang { l.shadowColor = UIColor(hex: "#ffd76a").cgColor; l.shadowOpacity = 1; l.shadowOffset = .zero; l.shadowRadius = 3 } else { l.borderColor = UIColor(white: 0, alpha: 0.14).cgColor; l.borderWidth = 1 }
            cuonV.layer.addSublayer(l); chams.append(l)
        } }
        let lanDau = pr.chuaVuon && pr.xongDau
        pr.chuyenVuonCu()
        // lần đầu ra bản đồ: tặng Chậu hoa, vào kho ngay nên tắt máy lúc này vẫn còn quà
        if pr.vi.optInt("vv") < 2 {
            if lanDau { pr.vi.j("co").put("chau", 1); pr.vi.put("qua", 1) }
            pr.vi.put("vv", 2); pr.save()
        }
        #if DEBUG
        if UserDefaults.standard.integer(forKey: "quaLai") == 1 { pr.vi.j("co").put("chau", 1); pr.vi.j("h").keys.forEach { pr.vi.j("h").remove($0) }; pr.vi.put("qua", 1); pr.save() }   // -quaLai 1: xem lại đoạn tặng quà
        #endif
        quaMoi = pr.vi.optInt("qua") == 1 && coQua   // qua: 1 = đã tặng nhưng chưa xem thẻ quà (kể cả khi tắt app giữa chừng), 2 = đã xem
        #if DEBUG
        thuDat()
        #endif
        for w in ks.indices { for j in ks[w].dat.indices { let c = ChoDat(art, khu: w, j: j); c.addTarget(self, action: #selector(bamCho(_:)), for: .touchUpInside); cuonV.addSubview(c); chos.append(c) } }
        for i in (0..<min(app.levels.count, ks.count * 20)).reversed() {
            let n = NutLevel(so: i + 1, sao: app.progress.stars(i), kieu: app.progress.stars(i) > 0 ? .qua : i == toi ? .toi : .khoa, kit: app.kit, loe: art.loe("#fff2ad"), quang: art.sang("#ffc94d"))
            n.addTarget(self, action: #selector(bam(_:)), for: .touchUpInside); n.tag = i
            cuonV.addSubview(n); nuts.append(n)
        }
        // quầng chập chờn đúng chỗ các đốm sáng trong tranh khu 1
        for (k, z) in [(0.34, 0.077), (0.822, 0.226), (0.08, 1.073), (0.883, 1.016), (0.09, 1.53), (0.902, 2.592), (0.09, 3.49)].enumerated() {
            let l = CALayer(); l.contents = art.sang("#ffe27a"); l.setValue(CGPoint(x: z.0, y: z.1), forKey: "cho"); cuonV.layer.addSublayer(l); doms.append(l)
            let a = CAKeyframeAnimation(keyPath: "opacity"); a.values = [0.25, 1, 0.25]; a.duration = 2.4 + Double(k % 3) * 0.7; a.repeatCount = .infinity; a.beginTime = Double(k) * 0.4; a.isRemovedOnCompletion = false; l.add(a, forKey: "nhay")
        }

        tren.colors = ["#071230d8", "#0a1738a0", "#0a173800"].map { DuongTG.hx($0) }; tren.locations = [0, 0.6, 1]
        moMat.colors = [UIColor.black.cgColor, UIColor.black.cgColor, UIColor.clear.cgColor]; moMat.locations = [0, 0.55, 1]; moDau.isUserInteractionEnabled = false
        let che = UIView(); che.layer.addSublayer(moMat); moDau.mask = che; moDau.alpha = 0.8; addSubview(moDau)
        duoi.colors = ["#070f2800", "#070f28d0", "#070f28f2"].map { DuongTG.hx($0) }; duoi.locations = [0, 0.5, 1]
        layer.addSublayer(tren); layer.addSublayer(duoi)
        demNen.image = art.cat9("nvien", 64, 22); demGiot.image = art.giot; demGiot.contentMode = .scaleAspectFit; suongHien = app.progress.suong - (thap.map { $0.reward.n + $0.reward.vung } ?? 0); demSo.numberOfLines = 1
        dem.isAccessibilityElement = true; dem.accessibilityTraits = .button; dem.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(bamSuong)))
        for v in [demNen, demGiot, demSo] as [UIView] { dem.addSubview(v) }
        addSubview(dem)
        hoi = Phim("xhelp", desc: Chu.T("a_luat")) { [weak self] in self?.app.moLuatVuon { [weak self] in self?.chamLuat.isHidden = self.map { !BangLuat.coMoi($0.app) } ?? true } }
        cd = Phim("xhelp", desc: Chu.T("a_cd")) { [weak self] in (self?.app as? GameController).map { CaiDat.mo($0) } }
        cd.ico.image = GardenBanhRang.anhPhim
        addSubview(hoi); addSubview(cd)
        chamLuat.backgroundColor = UIColor(hex: "#ff5a4f"); chamLuat.layer.borderColor = UIColor(hex: "#2c2145").cgColor; chamLuat.layer.borderWidth = dp(2); chamLuat.isUserInteractionEnabled = false; chamLuat.isHidden = !BangLuat.coMoi(app); addSubview(chamLuat)
        hangNen.colors = ["#27375bfa", "#141f40fa", "#101632fa"].map { DuongTG.hx($0) }
        hang.layer.addSublayer(hangNen); hang.layer.borderWidth = dp(1); hang.layer.borderColor = UIColor(hex: "#d29a52").cgColor
        for p in ks.indices {
            let b = GardenKhuNut(anh: anhKhu(p), khoa: app.kit.img("ikhoa")); b.tag = p; b.addTarget(self, action: #selector(sangKhu(_:)), for: .touchUpInside)
            b.accessibilityLabel = ten.indices.contains(p * 2) ? ten[p * 2] : nil; hang.addSubview(b); khu.append(b)
        }
        addSubview(hang)
        trang = GardenGoBtn(art) { [weak self] in self?.batTrang(true) }; trang.kieu(1, nil); trang.chu.font = HomeMoi.chu(dp(16.5)); trang.chu.text = Chu.T("trangtri")
        choi = GardenGoBtn(art) { [weak self] in guard let s = self else { return }; s.app.sfx.play("go"); s.app.playLevel(s.hetMan ? 0 : s.toi) }; choi.chu.font = HomeMoi.chu(dp(20)); choi.chu.text = hetMan ? Chu.T("choi1") : Chu.T("choiman", ["n": toi + 1])
        app.nauTruoc(hetMan ? 0 : toi)
        trang.accessibilityLabel = trang.chu.text; choi.accessibilityLabel = choi.chu.text
        addSubview(trang); addSubview(choi)
        chamDo.backgroundColor = UIColor(hex: "#ff5a4f"); chamDo.layer.borderColor = UIColor(hex: "#2c2145").cgColor; chamDo.layer.borderWidth = dp(2); chamDo.isUserInteractionEnabled = false; addSubview(chamDo)
        khay = KhayMon(art); khay.isHidden = true; addSubview(khay)
        khay.xong = { [weak self] in self?.batTrang(false) }; khay.chamMon = { [weak self] in self?.bamMon($0) }; khay.cat = { [weak self] in self?.catMon() }
        baoV.backgroundColor = UIColor(red: 14 / 255, green: 24 / 255, blue: 48 / 255, alpha: 0.95); baoV.layer.cornerRadius = dp(14); baoV.alpha = 0; baoV.isUserInteractionEnabled = false
        tay.image = app.kit.img("tay0"); tay.contentMode = .scaleAspectFit; tay.isHidden = true; tay.isUserInteractionEnabled = false; tay.layer.shadowColor = UIColor(hex: "#05081c").cgColor; tay.layer.shadowOpacity = 0.4; tay.layer.shadowRadius = dp(4); tay.layer.shadowOffset = CGSize(width: 0, height: dp(4)); addSubview(tay)
        khay.cuon = { [weak self] in self?.datTay() }
        baoChu.font = HomeMoi.chu(dp(14)); baoChu.textColor = .white; baoChu.textAlignment = .center; baoChu.numberOfLines = 0; baoV.addSubview(baoChu); addSubview(baoV)
        veCho()
    }
    private func tenKhu(_ w: Int) -> String { let t = Chu.raw("tg") as? [Any] ?? []; return t.indices.contains(w * 2) ? t[w * 2] as? String ?? "" : "" }
    /// Chậu hoa được tặng mà chưa đặt lần nào: chấm đỏ trên nút Trang trí khi xem khu 1.
    private var quaMoi = false
    private var coQua: Bool { pr.coMon(0, "chau") && pr.vi.j("h").keys.isEmpty }
    required init?(coder: NSCoder) { fatalError() }
    private func anhKhu(_ p: Int) -> UIImage? { p == 3 ? Res.image("vuon/khu4.png") : app.kit.img("tg\(p * 2)") }
    @objc private func bam(_ n: NutLevel) { if trangTri { return }; if n.kieu == .khoa { app.haptic("rigid"); bao(Chu.T("truoc", ["n": toi + 1])) } else { app.sfx.play("go"); app.playLevel(n.tag) } }
    /// Chạm thanh khu: trượt tới đầu khu đó (khu có level đang chơi thì tới đúng level).
    @objc private func sangKhu(_ b: GardenKhuNut) {
        app.sfx.play("go")
        if b.tag == khuXem, !trangTri { moBangKhu(); return }
        denKhu(b.tag)
    }
    private func denKhu(_ w: Int) { cuonV.setContentOffset(CGPoint(x: 0, y: chinhGiua(w == toi / 20 && !hetMan ? toi : w * 20 + 2)), animated: true) }
    private func soThang(_ w: Int) -> Int { (w * 20..<w * 20 + 20).filter { pr.stars($0) > 0 }.count }
    /// Chạm khu đang xem: bảng 5 khu với số level đã thắng.
    private func moBangKhu() {
        let v = BangKhu(ks.indices.map { w in BangKhu.Dong(anh: anhKhu(w), ten: tenKhu(w), xong: soThang(w), mo: w <= toi / 20, chon: w == khuXem) })
        v.frame = bounds; v.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        v.chon = { [weak self] w in self?.app.sfx.play("go"); self?.denKhu(w) }
        addSubview(v); bangKhu = v; v.hien()
    }
    /// Chạm bộ đếm: kiếm và tiêu hạt sương thế nào.
    @objc private func bamSuong() { app.sfx.play("go"); app.showCard(Cards.hatSuong(app)) }

    // ---------- vừa thắng về bản đồ ----------
    private var daMung = false
    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil, !daMung else { return }
        daMung = true
        HomeMoi.moTrang = false
        after(0.35) { [weak self] in self?.mung() }
        if vaoTrang { after(2.2) { [weak self] in guard let s = self, s.window != nil, !s.dangBan else { return }; s.batTrang(true) } }
    }
    /// Vừa thắng level cuối của một khu và khu kế vừa mở (bấm "Ra vườn trang trí" thì ở lại khu vừa xong vì chỗ trống nằm ở đó).
    private var sangKhuMoi: Bool { thap.map { $0.moi && !vaoTrang && !hetMan && toi == $0.i + 1 && toi % 20 == 0 } ?? false }
    private func mung() {
        guard window != nil else { return }
        let calm = UIAccessibility.isReduceMotionEnabled
        if let th = thap {
            let n = th.reward.n + th.reward.vung, moi = sangKhuMoi
            if moi { app.sfx.play("chuong"); app.haptic("heavy"); if !calm { for x in nuts where x.tag / 20 == toi / 20 { x.nay(Double(x.tag % 20) * 0.055, sao: false) } } }
            else if !calm { nuts.first { $0.tag == th.i }?.nay(0, sao: true) }
            if n > 0 {
                bao(moi ? Chu.T("hk_mo", ["t": tenKhu(toi / 20), "n": n]) : Chu.T("hk_thang", ["i": th.i + 1, "n": n]))
                if calm || moi { denSuong() } else { baySuong(th.i) }
            }
        }
        if quaMoi { after(thap == nil ? 0.3 : 2.2) { [weak self] in self?.theQua() } }
    }

    // ---------- tặng Chậu hoa và dạy trang trí lần đầu ----------
    /// Thẻ quà: Chậu hoa, "Trang trí" (vào dạy luôn) hoặc "Để sau" (lần tới bấm Trang trí thì dạy).
    private func theQua() {
        guard window != nil, quaMoi, !trangTri, bangKhu == nil else { return }
        let mh = dp(Dp.man.height / dp(1) <= 700 ? 118 : 150), hinh = UIView(), mon = HinhMon(art, "chau"), q = UIImageView(image: UIImage(cgImage: art.sang("#ffc94d")))
        mon.u = dp(1); q.contentMode = .scaleToFill
        for v in [q, mon] as [UIView] { v.translatesAutoresizingMaskIntoConstraints = false; hinh.addSubview(v); v.centerXAnchor.constraint(equalTo: hinh.centerXAnchor).isActive = true; v.centerYAnchor.constraint(equalTo: hinh.centerYAnchor).isActive = true }
        NSLayoutConstraint.activate([hinh.heightAnchor.constraint(equalToConstant: mh + dp(16)), mon.widthAnchor.constraint(equalToConstant: mh), mon.heightAnchor.constraint(equalToConstant: mh), q.widthAnchor.constraint(equalToConstant: mh * 1.9), q.heightAnchor.constraint(equalToConstant: mh * 1.5)])
        var xong = false
        func dong(_ trang: Bool) {
            if xong { return }; xong = true
            quaMoi = false; pr.vi.put("qua", 2); pr.save(); app.sfx.play("go"); app.showCard(nil)
            if trang { if khuXem != 0 { cuonV.contentOffset.y = chinhGiua(min(toi, 19)) }; batTrang(true) }
            else { bao(Chu.T("hk_qua"), 3.4) }
        }
        let the = Ui.card(Chu.T("qua"), [hinh, Ui.text(19, bold: true, color: Ui.TEXT, center: true, Chu.sub("do", "chau")), Ui.text(14, bold: true, color: Ui.SOFT, center: true, Chu.T("quachu")),
                                         Ui.nut(Chu.T("trangtri"), chinh: true) { dong(true) }, Ui.nut(Chu.T("tb_sau"), chinh: false) { dong(false) }])
        the.onBack = { dong(false) }
        app.showCard(the); app.sfx.play("dau"); app.haptic("medium")
        if !UIAccessibility.isReduceMotionEnabled {
            mon.transform = CGAffineTransform(translationX: 0, y: -mh * 0.7).scaledBy(x: 0.5, y: 0.5); mon.alpha = 0
            UIView.animate(withDuration: 0.75, delay: 0.15, usingSpringWithDamping: 0.6, initialSpringVelocity: 0.4, options: .allowUserInteraction) { mon.transform = .identity; mon.alpha = 1 }
        }
    }
    /// Bàn tay dạy trang trí: chỉ Chậu hoa trong khay, chọn món rồi thì chỉ một chỗ sáng. Không khoá thao tác nào; đặt xong một món là thôi.
    private let tay = UIImageView(); private var dayTrang = false, choTay = 0
    private func datTay() {
        var dich: CGPoint?
        if dayTrang, trangTri, khuXem == 0 {
            if monChon != nil { if let c = chos.first(where: { $0.khu == 0 && $0.j == choTay }) { dich = c.convert(CGPoint(x: c.bounds.midX, y: c.bounds.midY), to: self) } }
            else if let r = khay.khungMon("chau") { let z = khay.convert(r, to: self); if z.midX > dp(20), z.midX < bounds.width - dp(20) { dich = CGPoint(x: z.midX, y: z.minY + z.height * 0.42) } }
        }
        guard let d = dich else { tay.isHidden = true; return }
        let h = dp(66), w = h * 0.67; tay.bounds = CGRect(x: 0, y: 0, width: w, height: h); tay.center = CGPoint(x: d.x - w * 0.412 + w / 2, y: d.y + h / 2)
        if tay.isHidden { tay.isHidden = false; tay.alpha = 0; UIView.animate(withDuration: 0.2) { self.tay.alpha = 1 } }
        if tay.layer.animation(forKey: "cham") == nil, !UIAccessibility.isReduceMotionEnabled {
            let a = CABasicAnimation(keyPath: "transform.translation.y"); a.fromValue = dp(9); a.toValue = 0; a.duration = 0.5; a.autoreverses = true; a.repeatCount = .infinity; a.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut); a.isRemovedOnCompletion = false; tay.layer.add(a, forKey: "cham")
        }
    }
    /// Năm giọt sương bay từ level vừa thắng lên bộ đếm, giọt cuối tới thì số tăng.
    private func baySuong(_ i: Int) {
        let z = P(i), tu = CGPoint(x: z.x, y: z.y - cuonV.contentOffset.y - dp(15)), den = dem.convert(demGiot.center, to: self)
        for j in 0..<5 {
            let v = UIImageView(image: art.giot); v.contentMode = .scaleAspectFit; v.bounds = CGRect(x: 0, y: 0, width: dp(20), height: dp(22)); v.center = tu; v.alpha = 0; insertSubview(v, belowSubview: khay)
            UIView.animateKeyframes(withDuration: 0.67, delay: Double(j) * 0.095, options: .calculationModeCubic) {
                UIView.addKeyframe(withRelativeStartTime: 0, relativeDuration: 0.26) { v.alpha = 1; v.center = CGPoint(x: tu.x + CGFloat(j - 2) * dp(19), y: tu.y - dp(48)) }
                UIView.addKeyframe(withRelativeStartTime: 0.26, relativeDuration: 0.74) { v.center = den; v.transform = CGAffineTransform(scaleX: 0.7, y: 0.7) }
            } completion: { [weak self] _ in v.removeFromSuperview(); if j == 4 { self?.denSuong() } }
        }
    }
    private func denSuong() {
        suongHien = pr.suong; veCho(); app.sfx.play("suong")
        if UIAccessibility.isReduceMotionEnabled { return }
        let a = CAKeyframeAnimation(keyPath: "transform.scale"); a.values = [1, 1.12, 1]; a.duration = 0.3; dem.layer.add(a, forKey: "nay")
    }

    // ---------- trang trí ----------
    #if DEBUG
    /// -homeDat "0.0:chau,0.1:tho": đặt sẵn món; -homeKho "0:denda": có sẵn trong kho; -homeSuong n: số hạt sương; -homeTrang 1: vào thẳng phần trang trí (chỉ với -khongLuu 2)
    private func thuDat() {
        let ud = UserDefaults.standard; guard ud.integer(forKey: "khongLuu") == 2 else { return }
        if ud.integer(forKey: "thuChuyenVuon") == 1 { Progress.thuChuyen(app.levels) }
        for z in (ud.string(forKey: "homeDat") ?? "").split(separator: ",") { let a = z.split(separator: ":"); guard a.count == 2, let w = Int(a[0].prefix(1)) else { continue }; pr.vi.j("co").put(pr.maMon(w, String(a[1])), 1); pr.vi.j("h").put(String(a[0]), String(a[1])) }
        for z in (ud.string(forKey: "homeKho") ?? "").split(separator: ",") { let a = z.split(separator: ":"); guard a.count == 2, let w = Int(a[0]) else { continue }; pr.vi.j("co").put(pr.maMon(w, String(a[1])), 1) }
        if ud.object(forKey: "homeSuong") != nil { pr.vi.put("s", ud.integer(forKey: "homeSuong")) }
    }
    #endif
    private func veCho() {
        for c in chos {
            let sua = trangTri && c.khu == khuXem, mo = pr.choMo(c.khu, c.j), m = pr.monCho(c.khu, c.j)
            c.isHidden = !(m != nil && mo) && !(sua && (mo || c.j < 7)); if c.isHidden { continue }
            c.dat(m != nil && mo ? .mon(m!) : mo ? .trong : .khoa(pr.manMoCho(c.khu, c.j)), sua: sua, chon: sua && choChon == c.j)
            datKhung(c)
        }
        demSo.text = "\(suongHien)"; dem.accessibilityLabel = Chu.T("co", ["a": suongHien]); chamDo.isHidden = !(coQua && max(0, khuXem) == 0) || trangTri; setNeedsLayout()
    }
    /// Món: đáy khung ở đúng điểm đặt; chỗ trống, chỗ khoá: bầu dục nằm giữa khung đó.
    private func datKhung(_ c: ChoDat) {
        guard M > 0 else { return }
        let z = ks[c.khu].dat[c.j], u = M / 390, w = z.width * M, h = z.height * M, x = (bounds.width - M) / 2 + z.minX * M, y = ks[c.khu].y + z.minY * M, l = ChoDat.LE * u
        var r: CGRect; if case .mon = c.kieu { r = CGRect(x: x - w / 2, y: y - h, width: w, height: h) } else { let e = min(54 * u, h - 15 * u); r = CGRect(x: x - w / 2, y: y - h / 2 - e / 2, width: w, height: e) }
        r = r.insetBy(dx: -l, dy: -l); c.u = u; c.bounds = CGRect(origin: .zero, size: r.size); c.center = CGPoint(x: r.midX, y: r.midY)
    }
    private func napKhay(giuCho: Bool) {
        let w = max(0, khuXem), sel = choChon.flatMap { pr.monCho(w, $0) }, tong = pr.tongNhap()
        let s = pr.suong - pr.tongNhap(tru: choChon.map { (w, $0) })   // còn tiêu được bao nhiêu, kể cả khi đổi món đang chọn
        func ten(_ k: String) -> String { Chu.sub("do", k) }
        let the = pr.khoHome(w).map { x -> (Int, KhayMon.The) in
            let k = x.mon.k, t = pr.coMon(w, k) ? (pr.choCua(w, k) != nil ? 3 : 0) : pr.choCua(w, k) != nil || s >= x.mon.gia ? 1 : 2
            return (x.bac, KhayMon.The(mon: x.mon, nhan: x.bac == 2 ? tenKhu(x.khu) : nil, trangThai: t, chon: k == monChon || k == sel))
        }.enumerated().sorted { a, b in   // món đúng chủ đề khu đứng trước, rồi món dùng chung, rồi món của khu khác (gom theo khu); trong mỗi nhóm: trong kho, mua được, thiếu hạt, đã đặt; rồi theo giá
            let x = a.element.1, y = b.element.1, p = a.element.0, q = b.element.0
            if p != q { return p < q }
            if p == 2 { return (x.trangThai == 0) != (y.trangThai == 0) ? x.trangThai == 0 : a.offset < b.offset }
            if x.trangThai != y.trangThai { return x.trangThai < y.trangThai }
            return x.mon.gia != y.mon.gia ? x.mon.gia < y.mon.gia : a.offset < b.offset
        }.map { $0.element.1 }
        let dau = choChon != nil ? (sel.map { Chu.T("tt_doi", ["t": ten($0)]) } ?? Chu.T("tt_cho")) : monChon.map { Chu.T("tt_dat", ["t": ten($0)]) } ?? Chu.T("tt_chon")
        khay.nap(dau: dau, nho: tong > 0 ? Chu.T("tt_tong", ["n": tong]) : Chu.T("tt_dem", ["t": tenKhu(w), "a": pr.soDat(w), "b": Progress.SO_CHO]), cho: tong > 0, suong: pr.suong, con: s, the: the, cat: sel.map { Chu.T(pr.coMon(w, $0) ? "tt_cat" : "tt_bo", ["t": ten($0)]) }, giuCho: giuCho)
    }
    private var caoKhay: CGFloat { trangTri ? khay.cao(GardenScreen.leDuoi(safeAreaInsets.bottom) * 0.6) : 0 }
    private func capNhat(giuCho: Bool = true) { suongHien = pr.suong; napKhay(giuCho: giuCho); veCho(); setNeedsLayout() }
    private func batTrang(_ b: Bool) {
        let w = max(0, khuXem); trangTri = b; choChon = nil; monChon = nil
        let tra = b ? 0 : chot(); if b { pr.moNhap() }
        dayTrang = b && coQua && w == 0
        app.sfx.play(tra > 0 ? "suong" : "go"); capNhat(giuCho: false); if tra > 0 { app.haptic("medium"); bao(Chu.T("tt_datru", ["n": tra])) }
        khay.isHidden = false; for v in [trang, choi] as [UIView] { v.isUserInteractionEnabled = !b }
        if !b { after(3.2) { [weak self] in if let s = self, s.window != nil { s.app.moiNhac() } } }   // trang trí xong mới mời bật lời nhắc
        let nhanh = UIAccessibility.isReduceMotionEnabled
        layoutIfNeeded(); if b { khay.transform = CGAffineTransform(translationX: 0, y: khay.bounds.height) }
        UIView.animate(withDuration: nhanh ? 0 : 0.22, delay: 0, options: [.curveEaseOut, .beginFromCurrentState]) {
            self.khay.transform = b ? .identity : CGAffineTransform(translationX: 0, y: self.khay.bounds.height)
            for v in [self.trang, self.choi] as [UIView] { v.alpha = b ? 0 : 1 }
        } completion: { _ in if !self.trangTri { self.khay.isHidden = true } }
        if b {
            // đứng gần chỗ đang xem: ưu tiên chỗ mở còn trống gần nhất, không có thì chỗ mở gần nhất
            let giua = cuonV.contentOffset.y + (hang.frame.maxY + bounds.height - caoKhay) / 2, mo = (0..<Progress.SO_CHO).filter { pr.choMo(w, $0) }, trong = mo.filter { pr.monCho(w, $0) == nil }
            if let j = (trong.isEmpty ? mo : trong).min(by: { abs(ks[w].y + ks[w].dat[$0].minY * M - giua) < abs(ks[w].y + ks[w].dat[$1].minY * M - giua) }) { choTay = j; hienCho(j) }
            else { dayTrang = false; hienCho(0); bao(Chu.T("tt_mo", ["n": w * 20 + 1])) }
        }
        datTay()
        UIAccessibility.post(notification: .screenChanged, argument: b ? khay : trang)
    }
    /// Cuộn vừa đủ để chỗ j nằm giữa thanh khu và khay.
    private func hienCho(_ j: Int) {
        let z = ks[max(0, khuXem)], y = z.y + z.dat[j].minY * M, h = z.dat[j].height * M, t = cuonV.contentOffset.y, tran = hang.frame.maxY + dp(12), day = bounds.height - caoKhay - dp(22)
        var m = t; if y > t + day { m = y - day }; if y - h < m + tran { m = y - h - tran }
        if m != t { cuonV.setContentOffset(CGPoint(x: 0, y: min(cuonV.contentSize.height + caoKhay - bounds.height, max(0, m))), animated: true) }
    }
    @objc private func bamCho(_ c: ChoDat) {
        if !trangTri || c.khu != khuXem { if case .mon(let m) = c.kieu { bao(Chu.T("tt_chamdoi", ["t": Chu.sub("do", m)])) }; return }
        if case .khoa(let n) = c.kieu { app.haptic("rigid"); bao(Chu.T("tt_mo", ["n": n])); return }
        if let k = monChon { dat(k, c.j); return }
        app.sfx.play("go"); choChon = choChon == c.j ? nil : c.j; capNhat(giuCho: false); if choChon != nil { layoutIfNeeded(); hienCho(c.j) }
    }
    private func bamMon(_ k: String) {
        guard let m = Progress.monHome(k) else { return }
        if let j = choChon { dat(k, j); return }
        let con = pr.suong - pr.tongNhap(); if !pr.coMon(khuXem, k), pr.choCua(khuXem, k) == nil, con < m.gia { app.haptic("rigid"); bao(Chu.T("tt_conthieu", ["n": m.gia - con])); return }
        app.sfx.play("go"); monChon = monChon == k ? nil : k; capNhat()
    }
    private func dat(_ k: String, _ j: Int) {
        guard let m = Progress.monHome(k) else { return }
        let w = khuXem; if pr.monCho(w, j) == k { choChon = nil; monChon = nil; capNhat(); return }
        let kq = pr.datHome(w, j, k), giu = choChon != nil && !dayTrang   // chọn chỗ trước: giữ chỗ đó để chạm món khác là đổi thử ngay
        if kq == 0 { app.haptic("rigid"); bao(Chu.T("tt_conthieu", ["n": max(0, m.gia - pr.suong + pr.tongNhap(tru: (w, j)))])); return }
        let day = dayTrang; dayTrang = false
        choChon = giu ? j : nil; monChon = nil; capNhat(giuCho: !day); if giu { layoutIfNeeded(); hienCho(j) }; app.sfx.play("dat"); app.haptic("medium")
        bao(Chu.T(day ? "daco" : "tt_daxong", ["t": m.ten]))
        if !UIAccessibility.isReduceMotionEnabled, let c = chos.first(where: { $0.khu == w && $0.j == j }) {
            c.transform = CGAffineTransform(scaleX: 0.7, y: 0.7); UIView.animate(withDuration: 0.45, delay: 0, usingSpringWithDamping: 0.5, initialSpringVelocity: 0.6, options: .allowUserInteraction) { c.transform = .identity }
        }
    }
    private func catMon() {
        guard let j = choChon, let k = pr.monCho(khuXem, j) else { return }
        let co = pr.coMon(khuXem, k)
        pr.catHome(khuXem, j); choChon = nil; capNhat(); app.sfx.play("lui"); if co { bao(Chu.T("tt_dacat", ["t": Chu.sub("do", k)])) }
    }
    /// Bấm Xong: mua và lưu những gì đang xếp thử, ghi sự kiện theo kết quả cuối. Trả về số hạt sương đã trừ.
    private func chot() -> Int {
        let (cu, mua) = pr.chotHome(), moi = pr.vi.j("h")
        for x in mua { Do.su("spend_virtual_currency", ["virtual_currency_name": "dew", "value": x.mon.gia, "item_name": "decor_\(x.mon.k)", "balance_after": x.con]) }
        for w in ks.indices { for j in 0..<Progress.SO_CHO {
            let o = "\(w).\(j)", a = cu.optString(o), b = moi.optString(o); if a == b { continue }
            func con(_ h: JObj, _ k: String) -> Bool { (0..<Progress.SO_CHO).contains { h.optString("\(w).\($0)") == k } }
            if !b.isEmpty { ghi(w, j, b, mua.contains { $0.w == w && $0.j == j } ? "buy_place" : con(cu, b) ? "move" : "place_owned") }
            if !a.isEmpty, !con(moi, a) { ghi(w, j, a, "store") }
        } }
        return mua.reduce(0) { $0 + $1.mon.gia }
    }
    private func ghi(_ w: Int, _ j: Int, _ k: String, _ a: String) {
        Do.su("decor_place", ["garden": w + 1, "corner": j < 7 ? Progress.bend(w)[j][0] / 3 + 1 : 5, "slot": j + 1, "item": k, "action": a, "price": Progress.monHome(k)?.gia])
        Do.nguoi("decor_count", String(pr.vi.j("h").keys.count))
    }
    private func bao(_ t: String, _ giay: Double = 2.1) {
        baoLan += 1; let l = baoLan; baoChu.text = t; setNeedsLayout(); layoutIfNeeded(); UIAccessibility.post(notification: .announcement, argument: t)
        UIView.animate(withDuration: 0.15) { self.baoV.alpha = 1 }
        DispatchQueue.main.asyncAfter(deadline: .now() + giay) { [weak self] in guard let s = self, s.baoLan == l else { return }; UIView.animate(withDuration: 0.2) { s.baoV.alpha = 0 } }
    }
    private func P(_ i: Int) -> CGPoint { let k = ks[i / 20], c = k.cho[i % 20]; return CGPoint(x: (bounds.width - M) / 2 + c.x * M, y: k.y + c.y * M) }
    private func chinhGiua(_ i: Int, _ t: CGFloat = 0.52) -> CGFloat { min(cuonV.contentSize.height - bounds.height, max(0, P(i).y - bounds.height * t)) }

    override func layoutSubviews() {
        super.layoutSubviews()
        let W = bounds.width, H = bounds.height, sa = safeAreaInsets
        guard W > 10, !ks.isEmpty else { return }
        CATransaction.begin(); CATransaction.setDisableActions(true); defer { CATransaction.commit() }
        M = min(W, dp(660)); let x0 = (W - M) / 2   // iPad và iPhone Duo để dọc (rộng nhất khoảng 634): bản đồ phủ kín bề ngang
        cuonV.frame = bounds
        var y = sa.top + dp(69) + GardenScreen.coNut(W) + dp(2)   // đỉnh khu 5 bắt đầu ngay dưới thanh khu
        for k in ks.indices.reversed() { ks[k].y = y; ks[k].nen.frame = CGRect(x: x0, y: y, width: M, height: M * ks[k].h); y += M * ks[k].h }
        mepTren.frame = CGRect(x: x0, y: ks[ks.count - 1].y, width: M, height: M * 0.09); mepDuoi.frame = CGRect(x: x0, y: y - M * 0.11, width: M, height: M * 0.11 + 1)
        cuonV.contentSize = CGSize(width: W, height: y + dp(58) + GardenScreen.leDuoi(sa.bottom))
        for n in nuts { let s = M * (n.kieu == .toi ? 0.158 : n.kieu == .qua ? 0.139 : 0.119); n.bounds = CGRect(x: 0, y: 0, width: s, height: s * 0.9); let z = P(n.tag); n.center = CGPoint(x: z.x, y: z.y + s * 0.1) }
        var q = 0
        for k in ks.indices { for (d, c) in ks[k].cham.enumerated() {
            let r = M * (k * 20 + d / 2 < toi ? 0.0065 : 0.0062), l = chams[q]; q += 1
            l.cornerRadius = r; l.frame = CGRect(x: x0 + c.x * M - r, y: ks[k].y + c.y * M - r, width: 2 * r, height: 2 * r); if l.shadowOpacity > 0 { l.shadowPath = CGPath(ellipseIn: l.bounds, transform: nil) }
        } }
        for l in doms { let z = l.value(forKey: "cho") as! CGPoint, r = M * 0.028; l.frame = CGRect(x: x0 + z.x * M - r, y: ks[0].y + z.y * M - r, width: 2 * r, height: 2 * r) }
        for k in ks.indices.dropFirst() {   // ranh giới = đáy khu k
            let b = ks[k].y + M * ks[k].h, mh = M * 0.24
            ks[k].may?.frame = CGRect(x: x0, y: b - M * 0.105, width: M, height: mh); ks[k].bien?.dat(W / 2, b)
        }
        // hàng trên, hàng khu, hàng dưới
        let y0 = sa.top + dp(6), vw = ceil(demSo.sizeThatFits(CGSize(width: 999, height: 44)).width)
        dem.frame = CGRect(x: sa.left + dp(16), y: y0, width: dp(58) + vw, height: dp(44)); demNen.frame = dem.bounds
        demGiot.frame = CGRect(x: dp(15), y: dp(10), width: dp(22), height: dp(24)); demSo.frame = CGRect(x: dp(43), y: 0, width: vw, height: dp(44))
        cd.frame = CGRect(x: W - sa.right - px(58), y: y0 + dp(22) - px(24), width: px(48), height: px(48)); hoi.frame = cd.frame.offsetBy(dx: -px(48), dy: 0)
        chamLuat.frame = CGRect(x: hoi.frame.maxX - dp(12), y: hoi.frame.minY - dp(1), width: dp(13), height: dp(13)); chamLuat.layer.cornerRadius = dp(6.5)
        let nw = GardenScreen.coNut(W), kw = min(dp(304), W - dp(16)), kh = nw + dp(11)
        hang.frame = CGRect(x: (W - kw) / 2, y: y0 + dp(52), width: kw, height: kh); hang.layer.cornerRadius = kh / 2
        hangNen.frame = hang.bounds; hangNen.cornerRadius = kh / 2
        for (p, b) in khu.enumerated() { b.bounds = CGRect(x: 0, y: 0, width: nw, height: nw); b.center = CGPoint(x: dp(9) + nw / 2 + CGFloat(p) * (kw - dp(18) - nw) / 4, y: kh / 2) }
        tren.frame = CGRect(x: 0, y: 0, width: W, height: hang.frame.maxY + dp(20)); moDau.frame = tren.frame; moDau.mask?.frame = moDau.bounds; moMat.frame = moDau.bounds
        let bh = dp(84) + GardenScreen.leDuoi(sa.bottom); duoi.frame = CGRect(x: 0, y: H - bh, width: W, height: bh)
        let r = min(W - dp(32), dp(520)), tw = (r - dp(13)) / 2.35, by = H - GardenScreen.leDuoi(sa.bottom) - dp(50)
        trang.frame = CGRect(x: (W - r) / 2, y: by, width: tw, height: dp(50)); choi.frame = CGRect(x: trang.frame.maxX + dp(13), y: by, width: r - tw - dp(13), height: dp(50))
        chamDo.frame = CGRect(x: trang.frame.maxX - dp(10), y: trang.frame.minY - dp(4), width: dp(14), height: dp(14)); chamDo.layer.cornerRadius = dp(7)
        let kc = khay.cao(GardenScreen.leDuoi(sa.bottom) * 0.6); khay.bounds = CGRect(x: 0, y: 0, width: W, height: kc); khay.center = CGPoint(x: W / 2, y: H - kc / 2)
        cuonV.contentInset.bottom = trangTri ? max(0, kc - (H - by)) : 0
        let bs = baoChu.sizeThatFits(CGSize(width: min(W, dp(390)) - dp(64), height: 200)); baoV.frame = CGRect(x: (W - bs.width) / 2 - dp(14), y: hang.frame.maxY + dp(10), width: bs.width + dp(28), height: bs.height + dp(16)); baoChu.frame = CGRect(x: dp(14), y: dp(8), width: bs.width + 1, height: bs.height)
        for c in chos where !c.isHidden { datKhung(c) }
        if dayTrang { khay.layoutIfNeeded() }; datTay()
        if !daCuon {
            daCuon = true
            // -homeCuon 0..1: chụp ở chỗ khác (0 = đỉnh, 1 = đáy), -homeLevel n: đưa level n vào giữa (-homeCao 0..1: ở độ cao khác); mặc định là level đang tới
            cuonV.contentOffset.y = chinhGiua(thap.map { sangKhuMoi ? toi : $0.i } ?? min(toi, 99))
            #if DEBUG
            let hi = cuonV.contentSize.height - H, ud = UserDefaults.standard, n = ud.integer(forKey: "homeLevel")
            cuonV.contentOffset.y = ud.object(forKey: "homeCuon") != nil ? hi * CGFloat(ud.double(forKey: "homeCuon")) : chinhGiua(n > 0 ? min(99, n - 1) : thap.map { sangKhuMoi ? toi : $0.i } ?? min(toi, 99), ud.object(forKey: "homeCao") != nil ? CGFloat(ud.double(forKey: "homeCao")) : 0.52)
            if ud.integer(forKey: "homeTrang") == 1 { DispatchQueue.main.async { self.batTrang(true) } }
            #endif
        }
        xem()
    }
    /// Chỉ giữ tranh của khu gần màn hình (mỗi tranh khoảng 19 MB sau khi giải nén); thanh khu sáng theo khu đang xem.
    private func xem() {
        let y = cuonV.contentOffset.y, H = bounds.height
        for k in ks.indices {
            let v = ks[k].nen, gan = v.frame.maxY > y - H * 0.8 && v.frame.minY < y + H * 1.8, xa = v.frame.maxY < y - H * 1.6 || v.frame.minY > y + H * 2.6
            if xa { v.image = nil } else if gan, v.image == nil, !dangNap.contains(k) {
                if !daHien { v.image = Res.image("vuon/home\(k + 1).jpg"); continue }   // lần đầu nạp ngay để không thấy nền trống
                dangNap.insert(k)
                DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                    let im = Res.image("vuon/home\(k + 1).jpg")?.preparingForDisplay()
                    DispatchQueue.main.async { guard let s = self else { return }; s.dangNap.remove(k); s.ks[k].nen.image = im; s.xem() }
                }
            }
        }
        for n in nuts { let xa = n.center.y < y - H * 0.4 || n.center.y > y + H * 1.4; if n.isHidden != xa { n.isHidden = xa } }   // nút ngoài màn hình không vẽ
        daHien = true
        let g = ks.indices.first { ks[$0].y <= y + (H - caoKhay) * 0.5 } ?? 0
        if g != khuXem { khuXem = g; for (p, b) in khu.enumerated() { b.dat(mo: true, chon: p == g); if p > toi / 20 { b.themKhoa() } }
            if trangTri { choChon = nil; monChon = nil; napKhay(giuCho: false) }; veCho() }
    }
    private var daHien = false
}
extension HomeMoi: UIScrollViewDelegate { func scrollViewDidScroll(_ s: UIScrollView) { if daHien { xem(); datTay() } } }

/** Nút level: đĩa tròn dẹt có bề dày; đã qua = tím + 3 sao, đang tới = vàng có quầng, chưa mở = xanh đêm + ổ khoá. */
final class NutLevel: UIControl {
    enum Kieu { case qua, toi, khoa }
    let kieu: Kieu, so: Int, sao: Int
    private let kit: Kit, vong = CAShapeLayer(), quang = CALayer(), loeL = [CALayer(), CALayer()], loeAnh: CGImage
    init(so: Int, sao: Int, kieu: Kieu, kit: Kit, loe: CGImage, quang q: CGImage) {
        self.so = so; self.sao = sao; self.kieu = kieu; self.kit = kit; loeAnh = loe
        super.init(frame: .zero)
        isOpaque = false; backgroundColor = .clear; contentMode = .redraw; clipsToBounds = false
        isAccessibilityElement = true; accessibilityTraits = .button; accessibilityLabel = Chu.T("man", ["n": so])
        veV.nut = self; veV.isOpaque = false; veV.backgroundColor = .clear; veV.isUserInteractionEnabled = false; veV.contentMode = .redraw
        if kieu == .toi {
            quang.contents = q; layer.addSublayer(quang); vong.fillColor = UIColor.clear.cgColor; vong.strokeColor = UIColor(hex: "#fff3a8").cgColor; vong.shadowColor = UIColor(hex: "#ffcf45").cgColor; vong.shadowOpacity = 1; vong.shadowRadius = 5; vong.shadowOffset = .zero; layer.addSublayer(vong)
        }
        addSubview(veV)
        if kieu == .toi { nhapNhay() }
        if kieu == .toi { for (i, l) in loeL.enumerated() {
            l.contents = loe; layer.addSublayer(l)
            let a = CAKeyframeAnimation(keyPath: "opacity"); a.values = [0, 1, 0, 0]; a.keyTimes = [0, 0.25, 0.5, 1]; a.duration = 1.8; a.beginTime = CACurrentMediaTime() + Double(i) * 0.9; a.repeatCount = .infinity
            a.isRemovedOnCompletion = false; l.opacity = 0; l.add(a, forKey: "loe")
        } }
    }
    required init?(coder: NSCoder) { fatalError() }
    /** Level kế tiếp chơi được thì nhấp nháy: mặt nút sáng lên, quầng bừng theo, nút nhún nhẹ và một vòng sáng toả ra. Máy bật Giảm chuyển động: chỉ sáng lên rồi dịu xuống. */
    private func nhapNhay() {
        let calm = UIAccessibility.isReduceMotionEnabled, T = NutLevel.NHIP
        chopL.fillColor = UIColor(hex: "#fffbe0").cgColor; chopL.opacity = 0; layer.addSublayer(chopL)
        soV.nut = self; soV.chiSo = true; soV.isOpaque = false; soV.backgroundColor = .clear; soV.isUserInteractionEnabled = false; soV.contentMode = .redraw; addSubview(soV)
        func lap(_ l: CALayer, _ k: String, _ v: [CGFloat], _ moc: [NSNumber] = [0, 0.32, 0.75, 1]) {
            let a = CAKeyframeAnimation(keyPath: k); a.values = v; a.keyTimes = moc; a.duration = T; a.repeatCount = .infinity; a.isRemovedOnCompletion = false
            a.timingFunctions = Array(repeating: CAMediaTimingFunction(name: .easeInEaseOut), count: v.count - 1); l.add(a, forKey: "nhay." + k)
        }
        lap(chopL, "opacity", [0, 0.5, 0, 0]); lap(quang, "opacity", [0.45, 1, 0.45, 0.45])
        if calm { return }
        lap(quang, "transform.scale", [0.92, 1.22, 0.92, 0.92])
        for l in [veV.layer, soV.layer, chopL, vong] { lap(l, "transform.scale", [1, 1.08, 1, 1]) }
        toaL.fillColor = UIColor.clear.cgColor; toaL.strokeColor = UIColor(hex: "#ffe58a").cgColor; toaL.opacity = 0; layer.insertSublayer(toaL, below: veV.layer)
        lap(toaL, "opacity", [0, 0.95, 0, 0], [0, 0.18, 0.85, 1]); lap(toaL, "transform.scale", [1, 1, 1.55, 1.55], [0, 0.18, 0.85, 1])
    }
    private static let NHIP = 1.3
    private let chopL = CAShapeLayer(), toaL = CAShapeLayer()
    final class Ve: UIView { weak var nut: NutLevel?; var chiSo = false; override func draw(_ r: CGRect) { if let c = UIGraphicsGetCurrentContext() { chiSo ? nut?.veSo(c) : nut?.ve(c) } } }
    /** soV: chữ số vẽ lại phía trên lớp sáng để lúc nhấp nháy vẫn đọc rõ (chỉ nút level kế tiếp). */
    private let veV = Ve(), soV = Ve()
    /** Vùng vẽ rộng hơn nút (sao phía trên, bóng phía dưới). */
    private var le: UIEdgeInsets { UIEdgeInsets(top: bounds.width * 0.5, left: bounds.width * 0.2, bottom: bounds.width * 0.3, right: bounds.width * 0.2) }
    override func layoutSubviews() {
        super.layoutSubviews()
        let l = le; veV.frame = CGRect(x: -l.left, y: -l.top, width: bounds.width + l.left + l.right, height: bounds.height + l.top + l.bottom); soV.frame = veV.frame
        CATransaction.begin(); CATransaction.setDisableActions(true)
        let R = bounds.width * 1.15; quang.bounds = CGRect(x: 0, y: 0, width: 2 * R, height: 2 * R * 0.86); quang.position = CGPoint(x: bounds.midX, y: bounds.midY)
        let vr = CGRect(x: -bounds.width * 0.155, y: -bounds.width * 0.18, width: bounds.width * 1.31, height: bounds.width * 1.2)
        // tâm phồng của các lớp sáng trùng tâm mặt nút, không phải tâm khung
        for l in [chopL, toaL] { l.bounds = bounds; l.anchorPoint = CGPoint(x: 0.5, y: bounds.height > 0 ? bounds.width * 0.42 / bounds.height : 0.5); l.position = CGPoint(x: bounds.midX, y: bounds.width * 0.42) }
        chopL.path = CGPath(ellipseIn: CGRect(x: bounds.width * 0.03, y: bounds.width * 0.018, width: bounds.width * 0.94, height: bounds.width * 0.675), transform: nil)
        toaL.path = CGPath(ellipseIn: vr, transform: nil); toaL.lineWidth = bounds.width * 0.05
        vong.frame = bounds; vong.lineWidth = bounds.width * 0.03; vong.path = CGPath(ellipseIn: vr, transform: nil)
        let s = bounds.width * 0.42
        loeL[0].frame = CGRect(x: -bounds.width * 0.03 - s / 2, y: bounds.width * 0.1 - s / 2, width: s, height: s); loeL[1].frame = CGRect(x: bounds.width * 1.07 - s / 2, y: bounds.width * 0.68 - s / 2, width: s, height: s)
        CATransaction.commit()
    }
    override var isHighlighted: Bool { didSet { UIView.animate(withDuration: 0.12) { self.transform = self.isHighlighted ? CGAffineTransform(scaleX: 0.93, y: 0.93) : .identity } } }

    /// Vừa thắng: nút phồng nhẹ và loé sáng, ba ngôi sao loé lần lượt.
    func nay(_ tre: Double, sao coSao: Bool) {
        let t0 = CACurrentMediaTime() + tre
        let a = CAKeyframeAnimation(keyPath: "transform.scale"); a.values = [1, 1.16, 1]; a.duration = 0.62; a.beginTime = t0; a.timingFunctions = [CAMediaTimingFunction(name: .easeOut), CAMediaTimingFunction(name: .easeInEaseOut)]
        veV.layer.add(a, forKey: "nay")
        func loeO(_ x: CGFloat, _ y: CGFloat, _ s: CGFloat, _ tre: Double) {
            let l = CALayer(); l.contents = loeAnh; l.opacity = 0; l.frame = CGRect(x: x - s / 2, y: y - s / 2, width: s, height: s); layer.addSublayer(l)
            let o = CAKeyframeAnimation(keyPath: "opacity"); o.values = [0, 1, 0]
            let k = CAKeyframeAnimation(keyPath: "transform.scale"); k.values = [0.2, 1.15, 0.4]
            let g = CAAnimationGroup(); g.animations = [o, k]; g.duration = 0.5; g.beginTime = t0 + tre; l.add(g, forKey: "loe")
            after(tre + 1.4) { [weak l] in l?.removeFromSuperlayer() }
        }
        let w = bounds.width
        if coSao { for (j, v) in [(0.14, -0.05), (0.5, -0.17), (0.86, -0.05)].enumerated() where j < sao { loeO(w * v.0, w * v.1, w * 0.75, 0.18 + Double(j) * 0.095) } }
        else { loeO(w * 0.5, w * 0.3, w * 1.3, 0.05) }
    }

    /// Số đo lấy từ Home 6 (bề ngang nút = w): mặt bầu dục cao .72w, bề dày .19w, viền ngoài đậm, vành sáng quanh mặt, sao xếp vòng cung phía trên.
    fileprivate func ve(_ c: CGContext) {
        c.translateBy(x: le.left, y: le.top)
        let w = bounds.width, day = w * 0.17, mat = CGRect(x: 0, y: 0, width: w, height: w * 0.73), o = w * 0.03
        // viền ngoài, cạnh trên, cạnh dưới, mặt trên, mặt dưới, vành, chữ, bóng chữ
        let m: [String] = kieu == .qua ? ["#211a47", "#57419a", "#33245f", "#7d62b8", "#59418f", "#c9b6f2", "#fff6e2", "#2c1f57"]
            : kieu == .toi ? ["#6b3209", "#d9851f", "#a8560f", "#ffd670", "#f3a02c", "#fff0b5", "#53240a", "#ffdf8c"]
            : ["#15203f", "#48618f", "#2b3f69", "#58709c", "#374e7c", "#b4c9ec", "#f4f8ff", "#1a2747"]
        func cg(_ s: String) -> CGColor { UIColor(hex: s).cgColor }
        func doc(_ a: String, _ b: String, _ r: CGRect) {
            let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [cg(a), cg(b)] as CFArray, locations: [0, 1])!
            c.drawLinearGradient(g, start: CGPoint(x: 0, y: r.minY), end: CGPoint(x: 0, y: r.maxY), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        }
        /// Thân trụ: mặt trên + mặt dưới + phần nối.
        func tru(_ d: CGFloat) -> CGPath {
            let r = mat.insetBy(dx: -d, dy: -d), q = CGMutablePath()
            q.addEllipse(in: r); q.addEllipse(in: r.offsetBy(dx: 0, dy: day)); q.addRect(CGRect(x: r.minX, y: r.midY, width: r.width, height: day)); return q
        }
        c.saveGState(); c.setShadow(offset: CGSize(width: 0, height: w * 0.05), blur: w * 0.1, color: UIColor(white: 0, alpha: 0.45).cgColor)
        c.beginTransparencyLayer(auxiliaryInfo: nil); c.setFillColor(cg(m[0])); c.addPath(tru(o)); c.fillPath(using: .winding); c.endTransparencyLayer(); c.restoreGState()
        c.saveGState(); c.addPath(tru(0)); c.clip(using: .winding); doc(m[1], m[2], CGRect(x: 0, y: mat.midY, width: w, height: mat.height / 2 + day)); c.restoreGState()
        c.setFillColor(cg(m[0])); c.fillEllipse(in: mat)
        c.setFillColor(cg(m[5])); c.fillEllipse(in: mat.insetBy(dx: w * 0.012, dy: w * 0.012))
        let tr = CGRect(x: w * 0.03, y: w * 0.018, width: w * 0.94, height: mat.height - w * 0.055)
        c.saveGState(); c.addEllipse(in: tr); c.clip(); doc(m[3], m[4], tr); c.restoreGState()
        // đốm bóng ở góc trên trái
        c.saveGState(); c.translateBy(x: w * 0.2, y: w * 0.2); c.rotate(by: -0.6); c.setFillColor(UIColor(white: 1, alpha: kieu == .toi ? 0.6 : 0.3).cgColor)
        c.fillEllipse(in: CGRect(x: -w * 0.075, y: -w * 0.045, width: w * 0.15, height: w * 0.09)); c.restoreGState()
        chuSo(c, m[6], m[7])
        if kieu == .khoa, let k = kit.img("ikhoa") { let q = w * 0.31; k.draw(in: CGRect(x: w * 0.64, y: w * 0.56, width: q, height: q * k.size.height / k.size.width)) }
        if kieu == .qua { for (j, v) in [(0, (0.14, -0.05, 0.31, -0.2)), (2, (0.86, -0.05, 0.31, 0.2)), (1, (0.5, -0.17, 0.37, 0.0))] { sao5(c, CGPoint(x: w * v.0, y: w * v.1), w * v.2 / 2, v.3, j < sao) } }
    }
    private func chuSo(_ c: CGContext, _ mau: String, _ bong: String) {
        let w = bounds.width, f = HomeMoi.chu(w * (so > 99 ? 0.32 : 0.4)), s = "\(so)" as NSString
        let co = s.size(withAttributes: [.font: f]), q = CGPoint(x: (w - co.width) / 2, y: w * 0.018 + (w * 0.73 - w * 0.055) / 2 - co.height / 2)
        if kieu != .toi { s.draw(at: CGPoint(x: q.x, y: q.y + w * 0.03), withAttributes: [.font: f, .foregroundColor: UIColor(hex: bong)]) }
        s.draw(at: q, withAttributes: [.font: f, .foregroundColor: UIColor(hex: mau)])
    }
    fileprivate func veSo(_ c: CGContext) { c.translateBy(x: le.left, y: le.top); chuSo(c, "#53240a", "#ffdf8c") }
    /// Sao năm cánh bầu, viền nâu.
    private func sao5(_ c: CGContext, _ t: CGPoint, _ r: CGFloat, _ goc: CGFloat, _ sang: Bool) {
        let q = CGMutablePath()
        for i in 0..<10 { let a = goc - .pi / 2 + CGFloat(i) * .pi / 5, k = i % 2 == 0 ? r : r * 0.53, z = CGPoint(x: t.x + cos(a) * k, y: t.y + sin(a) * k); i == 0 ? q.move(to: z) : q.addLine(to: z) }
        q.closeSubpath()
        c.saveGState(); c.setLineJoin(.round)
        c.addPath(q); c.setLineWidth(r * 0.42); c.setStrokeColor(UIColor(hex: sang ? "#8f4d12" : "#2a2350").cgColor); c.strokePath()
        c.addPath(q); c.setLineWidth(r * 0.12); c.setStrokeColor(UIColor(hex: sang ? "#ffc83a" : "#66598f").cgColor); c.strokePath()
        c.addPath(q); c.clip()
        let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: (sang ? ["#fff08a", "#ffb01f"] : ["#75689e", "#574a80"]).map { UIColor(hex: $0).cgColor } as CFArray, locations: [0, 1])!
        c.drawLinearGradient(g, start: CGPoint(x: 0, y: t.y - r), end: CGPoint(x: 0, y: t.y + r), options: []); c.restoreGState()
    }
}

/** Dải mây ngăn hai khu: hai lớp mây tròn màu lục lam, vài sao nhỏ. */
final class DaiMay: UIView {
    private let mau: [String]
    /// mau: lớp sau (trên, dưới), lớp trước (trên, dưới).
    init(_ m: [String]) { mau = m; super.init(frame: .zero); isOpaque = false; backgroundColor = .clear; contentMode = .redraw; isUserInteractionEnabled = false }
    required init?(coder: NSCoder) { fatalError() }
    override func draw(_ rect: CGRect) {
        guard let c = UIGraphicsGetCurrentContext() else { return }
        let w = bounds.width, h = bounds.height
        func lop(_ y: CGFloat, _ mau: [String], _ x: [(CGFloat, CGFloat)]) {
            c.saveGState(); let q = CGMutablePath(); q.addRect(CGRect(x: 0, y: y * h, width: w, height: h))
            for (a, r) in x { q.addEllipse(in: CGRect(x: (a - r) * w, y: y * h - r * w * 0.55, width: 2 * r * w, height: 1.5 * r * w)) }
            c.addPath(q); c.clip(using: .winding)
            let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: mau.map { DuongTG.hx($0) } as CFArray, locations: [0, 0.45, 1])!
            c.drawLinearGradient(g, start: CGPoint(x: 0, y: y * h - 0.09 * w), end: CGPoint(x: 0, y: h), options: []); c.restoreGState()
        }
        lop(0.34, [mau[0], mau[1], mau[3] + "00"], [(0.03, 0.13), (0.22, 0.1), (0.4, 0.12), (0.6, 0.1), (0.78, 0.12), (0.98, 0.14)])
        lop(0.5, [mau[2], mau[3], mau[3] + "00"], [(0.1, 0.12), (0.3, 0.13), (0.52, 0.11), (0.7, 0.13), (0.9, 0.12)])
        for (x, y, r) in [(0.14, 0.52, 0.012), (0.09, 0.62, 0.004), (0.18, 0.68, 0.003), (0.86, 0.56, 0.012), (0.91, 0.48, 0.004), (0.93, 0.68, 0.003)] as [(CGFloat, CGFloat, CGFloat)] {
            let t = CGPoint(x: x * w, y: y * h), R = r * w; c.setFillColor(UIColor(hex: "#ffe9a8").cgColor)
            if r < 0.01 { c.fillEllipse(in: CGRect(x: t.x - R, y: t.y - R, width: 2 * R, height: 2 * R)); continue }
            let q = CGMutablePath(); for i in 0..<8 { let a = CGFloat(i) * .pi / 4, k = i % 2 == 0 ? R : R * 0.28, z = CGPoint(x: t.x + cos(a) * k, y: t.y + sin(a) * k); i == 0 ? q.move(to: z) : q.addLine(to: z) }
            q.closeSubpath(); c.addPath(q); c.fillPath()
        }
    }
}

/** Biển khu một dòng: hình khu · tên khu · số level đã qua. */
final class BienKhu: UIView {
    private let nen = UIImageView(), anh = UIImageView(), ten = UILabel(), dem = UILabel()
    init(_ art: GardenArt, anh a: UIImage?, ten t: String, dem d: String) {
        super.init(frame: .zero)
        nen.image = art.cat9("nvien", 64, 22); anh.image = a; anh.contentMode = .scaleAspectFit
        ten.text = t; ten.font = HomeMoi.chu(dp(14.5)); ten.textColor = UIColor(hex: "#e4f1ff"); dem.text = d; dem.font = HomeMoi.chu(dp(12)); dem.textColor = UIColor(hex: "#c4d6f5")
        for v in [nen, anh, ten, dem] as [UIView] { addSubview(v) }
    }
    required init?(coder: NSCoder) { fatalError() }
    func dat(_ x: CGFloat, _ y: CGFloat) {
        ten.sizeToFit(); dem.sizeToFit(); let w = dp(46) + ten.bounds.width + dp(7) + dem.bounds.width + dp(16), h = dp(34)
        bounds = CGRect(x: 0, y: 0, width: w, height: h); center = CGPoint(x: x, y: y); nen.frame = bounds
        anh.frame = CGRect(x: dp(14), y: dp(4), width: dp(27), height: dp(26)); ten.center = CGPoint(x: dp(46) + ten.bounds.width / 2, y: h / 2); dem.center = CGPoint(x: ten.frame.maxX + dp(7) + dem.bounds.width / 2, y: h / 2)
    }
}

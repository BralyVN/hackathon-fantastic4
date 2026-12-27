// Bộ điều khiển chính (MainActivity của bản Android): màn chơi, thanh trên / dưới, lớp phủ (khu vườn), bảng giữa màn hình,
// cài đặt âm thanh / rung / thông báo, vào màn, thắng, hết đốm sáng, đổi gợi ý.
import UIKit
import UserNotifications

final class GameController: UIViewController, AppHost, GameHost {
    let kit: Kit
    let sfx = Sfx()
    let levels: [LevelData]
    let progress: Progress
    var current: Int { game?.li ?? 0 }

    private var game: GameView!
    private var hudV: Hud!
    private let overlay = UIView()
    private let cardHost = UIView()
    private var thangThe = false
    /** Có quyền gửi thông báo (đọc lại mỗi lần app ra trước). */
    private var tbQuyen = false
    private var batDau = false
    /** Cỡ cửa sổ lúc mở app (SceneDelegate đặt trước khi dựng giao diện). */
    static var cuaSo: CGSize?

    init() {
        Chu.initOnce()
        // chưa chọn ngôn ngữ: theo ngôn ngữ của máy nếu game có, không thì tiếng Anh
        if !Chu.daChon, let m = Locale.preferredLanguages.first.map({ String($0.prefix(2)) }), Chu.ngus.contains(where: { $0.0 == m }) { Chu.chon(m) }
        kit = Kit(); Ui.kit = kit
        levels = loadLevels()
        progress = Progress(levels)
        super.init(nibName: nil, bundle: nil)
        sfx.on = Prefs.bool("snd", true); sfx.nhacOn = Prefs.bool("nhac", true); Rung.on = Prefs.bool("rung", true)
        #if DEBUG && targetEnvironment(simulator)
        // chỉ trên máy ảo: mỗi lần mở app đều tắt nhạc nền và tiếng hiệu ứng (nút loa vẫn bật lại được). Máy thật luôn có tiếng.
        sfx.on = false; sfx.nhacOn = false
        #endif
    }
    required init?(coder: NSCoder) { fatalError() }

    override var prefersStatusBarHidden: Bool { true }
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { .bottom }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = Ui.NIGHT
        let co = GameController.cuaSo ?? UIScreen.main.bounds.size
        Dp.update(CGSize(width: min(co.width, co.height), height: max(co.width, co.height)))   // app luôn đứng dọc, kể cả lúc mở trên iPad đang nằm ngang
        moApp()

        game = GameView(kit: kit, sfx: sfx)
        game.levels = levels; game.progress = progress; game.host = self
        view.addSubview(game)

        hudV = Hud()
        hudV.onBack = { [weak self] in self?.veLui() }
        hudV.onSound = { [weak self] in self?.doiAm() }
        hudV.onUndo = { [weak self] in self?.game.lui() }
        hudV.onReset = { [weak self] in self?.hoiLai(true) { self?.game.nguon = "restart"; self?.game.restart() } }
        hudV.onHint = { [weak self] in self?.game.bamGoiY() }
        hudV.onHelp = { [weak self] in self?.moLuat() }
        hudV.setSound(sfx.amBat)
        view.addSubview(hudV.top); view.addSubview(hudV.bottom); view.addSubview(hudV.baoV); view.addSubview(hudV.khenV)

        overlay.isHidden = true; overlay.backgroundColor = Ui.NIGHT
        view.addSubview(overlay)
        cardHost.isHidden = true
        #if DEBUG
        if !QuayLuat.bat, UserDefaults.standard.integer(forKey: "anNut") == 0 {   // -anNut 1: giấu nút chọn level khi chụp ảnh
            nutChon.addAction(UIAction { [weak self] _ in self?.moChonLevel() }, for: .touchUpInside); view.insertSubview(nutChon, belowSubview: overlay)
        }
        #endif
        view.addSubview(cardHost)

        #if DEBUG
        // bản thử: -thuVang 1 → 3 giây sau tự làm văng app, để xem Crashlytics có ghi lại không (báo cáo gửi đi ở lần mở sau)
        if UserDefaults.standard.bool(forKey: "thuAm") { after(5) { [weak self] in self?.sfx.thuAm() } }
        if UserDefaults.standard.bool(forKey: "thuVang") { after(3) { fatalError("thử Crashlytics") } }
        // bản thử: xcrun simctl launch <máy> com.braly.glowparade -thuThang 5 → coi như đã thắng 5 màn đầu (3 sao) để vào thẳng khu vườn
        let tt = UserDefaults.standard.integer(forKey: "thuThang")
        if tt > 0 {
            var them = 0
            for i in 0..<min(tt, levels.count) where progress.stars(i) == 0 { progress.setStars(i, 3); them += Progress.THUONG[3] }
            // hạt sương như vừa thắng lần đầu các màn đó (để thử đoạn lần đầu ra vườn: giọt bay về bộ đếm lớn)
            if them > 0 { progress.vi.put("s", progress.suong + them); progress.save() }
        }
        #endif
        var thapThu: WinInfo? = nil
        #if DEBUG
        // bản thử: -thuVuon 9 → coi như vừa thắng Màn 9 lần đầu với 3 sao (các màn trước cũng thắng, đã qua phần giới thiệu vườn),
        // mở vườn diễn cảnh lên đèn: đàn bay từ cửa nhà tới đèn, đèn sáng, 4 bông hoa nở
        let tv = min(UserDefaults.standard.integer(forKey: "thuVuon"), levels.count)
        if tv > 0 {
            for i in 0..<tv where progress.stars(i) == 0 { progress.setStars(i, 3) }
            if progress.vi.optInt("vv") < 2 { progress.vi.put("vv", 2); progress.save() }
            HomeMoi.moTrang = UserDefaults.standard.integer(forKey: "thuMoTrang") == 1   // như bấm "Ra vườn trang trí" ở thẻ thắng
            thapThu = WinInfo(i: tv - 1, stars: 3, moi: true, hoa: true, reward: Reward(n: min(progress.suong, UserDefaults.standard.integer(forKey: "thuThuong")), vung: 0, lai: false), old: 0)
        }
        #endif
        // bản thử: -man 25 → mở thẳng Màn 25, bỏ qua khu vườn (như ?man= của bản web), không đổi tiến độ đã lưu
        var man = 0
        #if DEBUG
        man = min(max(UserDefaults.standard.integer(forKey: "man"), 0), levels.count)
        if QuayLuat.bat {
            man = QuayLuat.man
            for v in [hudV.top, hudV.baoV, hudV.khenV] as [UIView] { v.alpha = 0 }
            hudV.bottom.alpha = QuayLuat.khoa == "3" ? 1 : 0   // bài Lùi lại cần thấy phím
            QuayLuat.che.frame = view.bounds; QuayLuat.che.autoresizingMask = [.flexibleWidth, .flexibleHeight]; view.addSubview(QuayLuat.che)
        }
        #endif
        // vào màn đang dở (hoặc màn mới nhất đã mở); đã biết khu vườn thì mở vườn trước
        // chưa có khu vườn thì vào thẳng level chưa thắng đầu tiên (tắt app ở thẻ thắng không bị quay về level vừa thắng)
        let li = man > 0 ? man - 1 : progress.chuaVuon ? progress.unlocked() : min(Prefs.int("li", 0), progress.unlocked())
        let moVuon = man == 0 && (!progress.chuaVuon || progress.xongDau)
        game.boQuaLuot = moVuon
        game.load(li)
        #if DEBUG
        if DoDai.bat { DoDai.shared.man = { [weak self] in self?.game.li ?? 0 }; DoDai.shared.batDau(); canhDai() }
        #endif
        // màn tải khi mở app; bản thử mở thẳng một màn (-man, -thuLop, -xemThang, -chup, -thuThang) thì bỏ qua như ?man= của web
        var coTai = true
        #if DEBUG
        let dd = UserDefaults.standard
        if man > 0 || ["thuLop", "xemThang", "chup", "thuThang", "thuVuon", "homeMoi"].contains(where: { dd.object(forKey: $0) != nil }) { coTai = false }
        if dd.bool(forKey: "lapTai") || dd.double(forKey: "dungTai") > 0 { coTai = true }
        #endif
        #if DEBUG
        // bản thử: -homeMoi 1 → mở thẳng màn Home dù chưa thắng đủ 10 màn (HomeMoi.swift)
        if dd.object(forKey: "homeMoi") != nil { showOverlay(HomeMoi(app: self)); return }
        #endif
        // có màn tải: khu vườn (lần dựng đầu ~0,47 s trên iPhone XS) mở sau khung đầu của màn tải, ở dưới nó
        if coTai { moManTai(sau: moVuon ? { [weak self] in self?.openGarden(thap: nil) } : nil) }
        else if moVuon { openGarden(thap: thapThu) }
        // vào thẳng một màn có luật mới (bản thử -man) thì báo luật như web
        if !moVuon && !coTai { after(0.3) { [weak self] in self?.luatMoi(li) } }
        #if DEBUG
        // bản thử: -man 25 -xemThang 3 → mở Màn 25 rồi hiện ngay thẻ thắng 3 sao kèm cảnh rạng đông, không ghi tiến độ, không cộng hạt sương
        let xt = UserDefaults.standard.integer(forKey: "xemThang")
        if xt > 0 {
            after(1.2) { [weak self] in
                guard let self = self else { return }
                let i = self.game.li
                self.showCard(Cards.thang(app: self, li: i, stars: min(3, xt), reward: Reward(n: Progress.THUONG[min(3, xt)], vung: 0, lai: false),
                                          choiLai: { [weak self] in self?.playLevel(i) }, veNha: { [weak self] in self?.openGarden(thap: nil) }))
                self.datCanhThang(min(3, xt))
            }
        }
        // bản thử: -moGT 1 → 1 giây sau mở thẳng trang 1 của phần giới thiệu (-moGT 0: trang chọn ngôn ngữ); thêm -gtThap 1 thì trang 2 tự chạm hai đèn
        if UserDefaults.standard.object(forKey: "moGT") != nil {
            let n = UserDefaults.standard.integer(forKey: "moGT")
            after(1.0) { [weak self] in self?.moGioiThieu(n <= 0 ? -1 : min(4, n)) }
        }
        // bản thử: -moCD 1 → 1,2 giây sau mở bảng Cài đặt (thử hàng Ngôn ngữ, Xem lại phần giới thiệu)
        if UserDefaults.standard.object(forKey: "moLuat") != nil { after(1.2) { [weak self] in self?.showCard(nil); self?.moLuat() } }   // mở bảng Luật chơi
        if UserDefaults.standard.bool(forKey: "moSap") { after(1.2) { [weak self] in if let s = self { s.showCard(Cards.sapRaMat(app: s, n: s.levels.count, coQuyen: false) {}) } } }
        if UserDefaults.standard.bool(forKey: "moCD") { after(1.2) { [weak self] in if let s = self { CaiDat.mo(s) } } }
        // bản thử so màu: -chup 5 → sau 5 giây app tự chụp đúng điểm ảnh nó vẽ (sRGB 8 bit) vào Documents/chup.png,
        // để so máy thật với máy ảo cùng cỡ màn hình mà không qua màn hình (True Tone, Night Shift, độ sáng)
        let ch = UserDefaults.standard.double(forKey: "chup")
        if ch > 0 {
            after(ch) { [weak self] in
                guard let w = self?.view.window else { return }
                let f = UIGraphicsImageRendererFormat(); f.scale = w.screen.scale; f.preferredRange = .standard
                let img = UIGraphicsImageRenderer(bounds: w.bounds, format: f).image { _ in _ = w.drawHierarchy(in: w.bounds, afterScreenUpdates: false) }
                if let d = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first { try? img.pngData()?.write(to: d.appendingPathComponent("chup.png")) }
            }
        }
        #endif
        if sfx.nhacOn { sfx.startMusic() }
        docQuyen()
        batDau = true
    }

    /** iPad (iPadOS 26 trở lên) chạy app trong cửa sổ có ba chấm điều khiển ở góc trên trái, đè lên nút lùi / Bỏ qua / số giọt sương.
        Nới vùng an toàn phía trên để mọi màn nằm dưới ba chấm. iPhone không đổi. */
    private func neBaCham() {
        guard #available(iOS 26.0, *), UIDevice.current.model.hasPrefix("iPad"), let w = view.window else { return }
        let them = max(0, w.edgeInsets(for: .safeArea(cornerAdaptation: .vertical)).top - w.safeAreaInsets.top)
        if abs(additionalSafeAreaInsets.top - them) > 0.5 { additionalSafeAreaInsets.top = them }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        neBaCham()
        let b = view.bounds, s = view.safeAreaInsets
        game.frame = b
        let tc = TopBar.cao, bc = BottomBar.cao
        // iPhone Duo gập: lỗ camera ở góc trên phải. Hai thanh vẫn rộng cả màn để thẳng hàng với bàn chơi, chỉ các phím hàng trên né lỗ
        hudV.top.frame = CGRect(x: 0, y: s.top, width: b.width, height: tc); hudV.top.le = (s.left, s.right)
        let dayY = b.height - max(s.bottom, dp(8)) - bc
        hudV.bottom.frame = CGRect(x: 0, y: dayY - nangD, width: b.width, height: bc)
        // bản 21/12: màn dạy cũng có thanh sao (3 sao + đốm theo kịch bản) nên thanh trên giữ nguyên chiều cao
        let pt = s.top + tc, pb = b.height - dayY
        if game.padTop != pt || game.padBottom != pb { game.padTop = pt; game.padBottom = pb; game.layoutBoard() }
        let bw = b.width - dp(40)
        let bs = hudV.baoV.sizeThatFits(CGSize(width: bw, height: 400))
        let w = min(bs.width, bw)
        // §2.6: thông báo bám ngay dưới thanh sao
        hudV.baoV.frame = CGRect(x: (b.width - w) / 2, y: s.top + tc + hudV.top.gian, width: w, height: bs.height)
        overlay.frame = b
        cardHost.frame = b
        #if DEBUG
        nutChon.frame = CGRect(x: b.width - s.right - dp(76), y: hudV.top.frame.maxY - dp(40), width: dp(64), height: dp(34))
        #endif
    }
    #if DEBUG
    /** Chỉ có ở bản thử (DEBUG), bản gửi lên chợ không có: nút chọn level ở góc phải, mở bảng 1–100 để nhảy thẳng tới level cần thử. */
    private let nutChon: UIButton = {
        let n = UIButton(type: .system); n.setTitle("1–100", for: .normal); n.titleLabel?.font = .boldSystemFont(ofSize: dp(14)); n.setTitleColor(.white, for: .normal)
        n.backgroundColor = UIColor(red: 0.75, green: 0.15, blue: 0.3, alpha: 0.85); n.layer.cornerRadius = dp(10); n.accessibilityLabel = "Chọn level (bản thử)"; return n
    }()
    private func moChonLevel() {
        let c = UIViewController(), cuon = UIScrollView(), cot = UIStackView(); c.view.backgroundColor = UIColor(hex: "#1c2350")
        let chu = UILabel(); chu.text = "Chọn level để thử\nCác level trước tính là đã thắng 3 sao"; chu.numberOfLines = 0; chu.textAlignment = .center; chu.textColor = .white; chu.font = .boldSystemFont(ofSize: 16)
        cot.axis = .vertical; cot.spacing = 8; cot.addArrangedSubview(chu); cot.setCustomSpacing(16, after: chu)
        for h in stride(from: 0, to: levels.count, by: 5) {
            let hang = UIStackView(); hang.axis = .horizontal; hang.spacing = 8; hang.distribution = .fillEqually
            for i in h..<h + 5 {
                guard i < levels.count else { hang.addArrangedSubview(UIView()); continue }
                let n = UIButton(type: .system, primaryAction: UIAction(title: String(i + 1)) { [weak self, weak c] _ in c?.dismiss(animated: true) { self?.nhayToi(i) } })
                n.titleLabel?.font = .boldSystemFont(ofSize: 19); n.setTitleColor(.white, for: .normal); n.layer.cornerRadius = 10; n.accessibilityLabel = "Level \(i + 1)"
                n.backgroundColor = UIColor(hex: i == game.li ? "#d9902a" : "#46509a"); n.heightAnchor.constraint(equalToConstant: 48).isActive = true; hang.addArrangedSubview(n)
            }
            cot.addArrangedSubview(hang)
        }
        cuon.addSubview(cot); c.view.addSubview(cuon)
        for v in [cuon, cot] as [UIView] { v.translatesAutoresizingMaskIntoConstraints = false }
        NSLayoutConstraint.activate([cuon.topAnchor.constraint(equalTo: c.view.topAnchor), cuon.bottomAnchor.constraint(equalTo: c.view.bottomAnchor), cuon.leadingAnchor.constraint(equalTo: c.view.leadingAnchor), cuon.trailingAnchor.constraint(equalTo: c.view.trailingAnchor),
            cot.topAnchor.constraint(equalTo: cuon.contentLayoutGuide.topAnchor, constant: 24), cot.bottomAnchor.constraint(equalTo: cuon.contentLayoutGuide.bottomAnchor, constant: -40),
            cot.leadingAnchor.constraint(equalTo: cuon.frameLayoutGuide.leadingAnchor, constant: 16), cot.trailingAnchor.constraint(equalTo: cuon.frameLayoutGuide.trailingAnchor, constant: -16)])
        present(c, animated: true)
    }
    private func nhayToi(_ i: Int) { progress.thuTai(i); game.nguon = "garden"; playLevel(i); hud() }
    #endif

    // ---------- vòng đời ----------
    func vaoNen() {
        if overlay.isHidden && cardHost.isHidden { game?.doNen() }
        game?.pause(); sfx.pauseMusic()
        datNhac(ghi: false)
    }
    /** App đã xuống nền hẳn. */
    func xuongNen() { datNhac(ghi: true) }
    private func datNhac(ghi: Bool) {
        guard batDau, progress.vi.optInt("tb") == 1, tbQuyen, !chuaVuon() else { return }
        Nhac.lenLich(progress, ghi: ghi)
    }
    func raNen() {
        guard batDau else { return }
        if choiDuoc { game.resume() }
        if sfx.nhacOn { sfx.startMusic() }
        Nhac.huy()
        docQuyen()
    }
    override func viewDidAppear(_ animated: Bool) {
        // app_ready: lần đầu màn hình chạm được sau khi mở app
        if !daSan { daSan = true; DispatchQueue.main.async { Do.su("app_ready", ["load_ms": GameController.msTuLucMo(), "is_first_open": self.moLanDau]) } }
        // bàn chơi đứng yên dưới màn tải, chạy khi màn tải xong
        super.viewDidAppear(animated); if choiDuoc { game.resume() } }

    // ---------- đo (Do.swift) ----------
    private var moLanDau = false, daSan = false
    /** App được mở từ trạng thái tắt hẳn bằng cách chạm lời nhắc (SceneDelegate đặt). */
    static var moTuTb = false
    /** garden_open.source: app_open, win_card, first_time, lose_card, back_button. */
    var vuonNguon = "app_open"
    /** game_open + thuộc tính người chơi lúc mở app (moApp của bản Android). */
    private func moApp() {
        Do.initDo()
        moLanDau = Do.lanDau("first_open")
        if moLanDau { Do.nguoi("ram_class", Do.ramClass()) }
        Do.nguoi("app_language", Chu.ngu); Do.nguoi("max_level", String(maxLevel()))
        Do.nguoi("tutorial_done", (0..<5).allSatisfy { progress.stars($0) > 0 } ? "1" : "0")
        let cai = (try? FileManager.default.attributesOfItem(atPath: FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].path)[.creationDate] as? Date) ?? Date()
        Do.su("game_open", ["language": Chu.ngu, "is_first_open": moLanDau, "max_level": maxLevel(), "dew_balance": progress.suong,
            "source": GameController.moTuTb ? "notification" : "launcher", "days_since_install": Int(Date().timeIntervalSince(cai) / 86400)])
    }
    /** Màn cao nhất đã thắng (1–100). */
    private func maxLevel() -> Int { (0..<levels.count).last { progress.stars($0) > 0 }.map { $0 + 1 } ?? 0 }
    /** Mili giây từ lúc tiến trình bắt đầu. */
    static func msTuLucMo() -> Int {
        var kp = kinfo_proc(); var sz = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        guard sysctl(&mib, 4, &kp, &sz, nil, 0) == 0 else { return 0 }
        let t = kp.kp_proc.p_un.__p_starttime
        let bd = Double(t.tv_sec) + Double(t.tv_usec) / 1e6
        return max(0, Int((Date().timeIntervalSince1970 - bd) * 1000))
    }

    private func docQuyen() {
        UNUserNotificationCenter.current().getNotificationSettings { s in
            let ok = s.authorizationStatus == .authorized || s.authorizationStatus == .provisional
            DispatchQueue.main.async {
                self.tbQuyen = ok
                Do.nguoi("notif_on", ok && self.progress.vi.optInt("tb") == 1 ? "1" : "0")
            }
        }
    }

    /** Chưa ra khu vườn lần nào (chưa thắng đủ 10 level đầu). */
    private func chuaVuon() -> Bool { progress.chuaVuon }

    // ---------- AppHost ----------
    func haptic(_ style: String) { Rung.buzz(style) }

    func playLevel(_ i: Int) {
        if !overlay.isHidden && game.nguon == "app_open" { game.nguon = "garden" }
        // vào từ khu vườn: giữ khu vườn trên màn hình tới khi nền của màn đã vẽ xong rồi mới đóng, khỏi lộ sân trống
        let tuVuon = !overlay.isHidden
        if !tuVuon { showOverlay(nil) }
        showCard(nil)
        let n = i.clamped(0, levels.count - 1)
        Prefs.set("li", n)
        game.load(n)
        let vao: () -> Void = { [weak self] in
            guard let s = self else { return }
            if tuVuon { s.showOverlay(nil) }
            after(0.05) { [weak self] in self?.luatMoi(n) }
            s.tenCanh(n)
        }
        if !tuVuon { vao(); return }
        overlay.isUserInteractionEnabled = false
        let id = game.loadId
        var da = false
        let mot: () -> Void = { [weak self] in
            if da { return }
            da = true
            self?.overlay.isUserInteractionEnabled = true
            if self?.game.loadId == id { vao() }
        }
        game.khiNenXong(mot)
        after(1.5, mot)   // dự phòng: nền lâu quá thì vẫn vào
    }

    func nauTruoc(_ i: Int) {
        after(1) { [weak self] in
            guard let s = self, s.manTai == nil else { after(2.5) { [weak self] in self?.game.nauTruoc(i) }; return }
            s.game.nauTruoc(i)
        }
    }

    /** §2.6: tên khu dưới thanh sao khi vào màn, 1,9 s; màn mốc thêm " · Màn khó" trên nền cam (tenCanh của web). 5 level đầu hiện tên phòng 1,5 s. */
    private func tenCanh(_ li: Int) {
        if game.isTutorial { hudV.bao(Chu.at("mt_ten", li), 1.5); return }
        let kho = levels[li].dinh
        hudV.bao(Chu.at("tg", Theme.so(li)) + (kho ? " · " + Chu.T("kho") : ""), 1.9, kho: kho)
    }

    /** Thẻ luật mới khi vào màn có luật đó (TheLuat, mỗi luật một lần). */
    private func luatMoi(_ li: Int) {
        guard overlay.isHidden, cardHost.isHidden, game.li == li, let k = TheLuat.can(li) else { return }
        #if DEBUG
        if QuayLuat.bat { return }
        #endif
        showCard(TheLuat.the(k) { [weak self] in self?.showCard(nil) })
        #if DEBUG
        if DoDai.bat { after(3) { [weak self] in if self?.game.li == li { self?.showCard(nil) } } }
        #endif
    }
    #if DEBUG
    /** -choiDai: thắng thì 7 s sau sang màn kế (hết màn quay về Màn 6); hết đốm thì chơi lại; kẹt quá 150 s ở một màn thì bỏ qua. */
    private var daiLi = -1, daiLuc = Date()
    private func canhDai() {
        after(5) { [weak self] in
            guard let s = self else { return }
            if s.game.li != s.daiLi { s.daiLi = s.game.li; s.daiLuc = Date() }
            else if Date().timeIntervalSince(s.daiLuc) > 150 { s.daiSang(s.game.li) }
            s.canhDai()
        }
    }
    private func daiSang(_ i: Int) { playLevel(i + 1 >= levels.count ? 5 : i + 1) }
    #endif

    func openGarden(thap: WinInfo?) {
        Do.su("garden_open", ["garden": progress.unlocked() / 20 + 1, "source": vuonNguon, "lamps_lit": progress.soThang()])
        Do.man("garden"); vuonNguon = "back_button"
        showCard(nil)
        let lanDau = progress.vi.optInt("vv") < 2   // lần đầu ra bản đồ: để người chơi thấy món quà, chưa xin quyền thông báo
        var v: UIView? = nil
        #if DEBUG
        // bản thử: -vuonCu 1 → xem khu vườn cũ
        if UserDefaults.standard.integer(forKey: "vuonCu") == 1 { v = GardenScreen(app: self, thap: thap, moCaiDat: { [weak self] in if let s = self { CaiDat.mo(s) } }) }
        #endif
        showOverlay(v ?? HomeMoi(app: self, thap: thap))
        // đã qua phần giới thiệu vườn: mời bật lời nhắc (chỉ một lần)
        // bản 21/12 (§4.3): chỉ mời khi người chơi vẫn ở khu vườn của đúng lần vào này (phien === lanVaoVuon), tránh hiện muộn sau khi đã rời vườn
        lanVaoVuon += 1; let phien = lanVaoVuon
        if !lanDau { after(thap != nil ? 5 : 1.5) { [weak self] in self?.moiNhac(0, phien: phien) } }
    }
    /** Đếm số lần mở khu vườn (lanVaoVuon của web). */
    private var lanVaoVuon = 0

    func showOverlay(_ v: UIView?) {
        overlay.subviews.forEach { $0.removeFromSuperview() }
        guard let v = v else { overlay.isHidden = true; game.resume(); hud(); if cardHost.isHidden { Do.man("level") }; return }
        v.frame = overlay.bounds; v.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        overlay.addSubview(v); overlay.isHidden = false
        view.bringSubviewToFront(overlay); view.bringSubviewToFront(cardHost)
        game.pause()
    }

    func showCard(_ v: UIView?) {
        cardHost.subviews.forEach { $0.removeFromSuperview() }
        guard let v = v else { cardHost.isHidden = true; thangThe = false; return }
        let W = view.bounds.width
        thangThe = v.accessibilityIdentifier == "thang"
        // mọi bảng nằm giữa, rộng tối đa 346, nền tối đều; thẻ thắng nằm dưới, rộng tối đa 400, nền mờ hơn để thấy cảnh đàn bay
        cardHost.backgroundColor = thangThe ? UIColor(8, 12, 30, 150) : UIColor(hex: "#B8060922")
        v.translatesAutoresizingMaskIntoConstraints = false
        cardHost.addSubview(v)
        let s = view.safeAreaInsets
        if thangThe {
            NSLayoutConstraint.activate([v.widthAnchor.constraint(equalToConstant: min(dp(420), W) - dp(20)), v.centerXAnchor.constraint(equalTo: cardHost.centerXAnchor),
                                         v.bottomAnchor.constraint(equalTo: cardHost.bottomAnchor, constant: -max(s.bottom, dp(12)) - dp(4))])
        } else {
            NSLayoutConstraint.activate([v.widthAnchor.constraint(equalToConstant: min(dp(346), W - dp(28))), v.centerXAnchor.constraint(equalTo: cardHost.centerXAnchor),
                                         v.centerYAnchor.constraint(equalTo: cardHost.centerYAnchor),
                                         v.topAnchor.constraint(greaterThanOrEqualTo: cardHost.topAnchor, constant: s.top + dp(8))])
        }
        cardHost.isHidden = false
        view.bringSubviewToFront(cardHost); view.bringSubviewToFront(hudV.baoV)
        v.alpha = 0; v.transform = CGAffineTransform(translationX: 0, y: dp(thangThe ? 40 : 16))
        UIView.animate(withDuration: 0.3) { v.alpha = 1; v.transform = .identity }
    }

    func refreshTexts() {
        hudV.refreshTexts(); hudV.setSound(sfx.amBat); hud()
        // bảng Cài đặt đang mở thì đọc lại công tắc (vd: iOS vừa trả lời xin quyền thông báo)
        func tim(_ v: UIView) -> BangCaiDat? { if let b = v as? BangCaiDat { return b }; for s in v.subviews { if let b = tim(s) { return b } }; return nil }
        tim(cardHost)?.docLai()
    }

    func caiDat(_ k: String) -> Bool {
        switch k {
        case "nhac": return sfx.nhacOn
        case "hieu": return sfx.on
        case "rung": return Rung.on
        case "tb": return progress.vi.optInt("tb") == 1 && tbQuyen
        case "sl": return Do.choGui
        default: return false
        }
    }

    func doiCaiDat(_ k: String, _ bat: Bool) {
        switch k {
        case "nhac": sfx.nhacOn = bat; Prefs.set("nhac", bat); if bat { sfx.startMusic() } else { sfx.pauseMusic() }
        case "hieu": sfx.on = bat; Prefs.set("snd", bat)
        case "rung": Rung.on = bat; Prefs.set("rung", bat)
        case "tb": if bat { batNhac(tuCaiDat: true) } else { progress.vi.put("tb", 0); progress.save(); Nhac.huy(); Do.nguoi("notif_on", "0") }
        case "sl": Do.datChoGui(bat)
        default: break
        }
        hudV.setSound(sfx.amBat)
    }

    func dangOVuon() -> Bool { !overlay.isHidden && (overlay.subviews.first is HomeMoi || overlay.subviews.first is GardenScreen) }

    /** Cảnh chọn ngôn ngữ / giới thiệu (openLights của web): đóng bảng đang mở, dừng bàn chơi; xong thì đổi chữ nếu đã đổi ngôn ngữ và về đúng chỗ cũ. */
    func moGioiThieu(_ trang: Int) {
        showCard(nil)
        let ngu0 = Chu.ngu
        let v = GioiThieu(kit: kit, sfx: sfx, trang: trang)
        v.coAm = { [weak self] in self?.sfx.amBat ?? true }
        v.doiAm = { [weak self] in guard let s = self else { return true }; s.doiAm(); return s.sfx.amBat }
        v.frame = view.bounds; v.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        v.layer.zPosition = 900
        game.pause()
        // khu vườn nằm dưới thì ẩn đi cho đỡ tốn khung hình
        let vuon = overlay.subviews.first
        vuon?.isHidden = true
        v.xong = { [weak self] in
            guard let self = self else { return }
            vuon?.isHidden = false
            if Chu.ngu != ngu0 { self.refreshTexts(); if self.dangOVuon() { self.openGarden(thap: nil) } }
            if self.overlay.isHidden && self.cardHost.isHidden { self.game.resume() }
        }
        view.addSubview(v)
    }

    /** Nút loa: đang có tiếng (nhạc hoặc hiệu ứng) thì tắt cả hai, đang im thì bật cả hai. */
    private func doiAm() {
        let bat = !sfx.amBat
        sfx.on = bat; sfx.nhacOn = bat
        Prefs.set("snd", bat); Prefs.set("nhac", bat)
        hudV.setSound(bat)
        if bat { sfx.startMusic() } else { sfx.pauseMusic() }
    }

    // ---------- thông báo nhắc chơi ----------
    /** Bật lời nhắc: xin quyền của iOS; đã từ chối hẳn (hệ thống không hỏi nữa) thì mở trang Cài đặt của app. */
    private func batNhac(tuCaiDat: Bool) {
        progress.vi.put("tb", 1); progress.save()
        let c = UNUserNotificationCenter.current()
        c.getNotificationSettings { s in
            DispatchQueue.main.async {
                switch s.authorizationStatus {
                case .authorized, .provisional, .ephemeral: self.tbQuyen = true; Do.nguoi("notif_on", "1"); self.refreshTexts()
                case .denied:
                    self.tbQuyen = false
                    if tuCaiDat, let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) }
                default:
                    c.requestAuthorization(options: [.alert, .sound, .badge]) { ok, _ in
                        DispatchQueue.main.async {
                            Do.su("notif_optin", ["step": ok ? "os_granted" : "os_denied", "ask_count": self.progress.vi.optInt("tbh"), "max_level": self.maxLevel()])
                            Do.nguoi("notif_on", ok ? "1" : "0")
                            self.tbQuyen = ok
                            if !ok { self.progress.vi.put("tb", 0); self.progress.vi.put("tbh", 2); self.progress.save() }
                            self.refreshTexts()
                        }
                    }
                }
            }
        }
    }

    /** Thẻ mời bật lời nhắc: chỉ một lần, lúc mới ra vườn; bấm "Để sau" thì không mời lại (user chốt 27/12/2026), muốn bật thì vào Cài đặt. Đang có thẻ khác thì đợi. */
    func moiNhac() { moiNhac(0, phien: lanVaoVuon) }
    private func moiNhac(_ lan: Int, phien: Int) {
        let v = progress.vi, hoi = v.optInt("tbh")
        if v.optInt("tb") == 1 || hoi >= 1 { return }
        guard phien == lanVaoVuon, dangOVuon() else { return }
        if !cardHost.isHidden || hoiSl != nil || (overlay.subviews.first as? HomeMoi)?.dangBan == true { if lan < 15 { after(2) { [weak self] in self?.moiNhac(lan + 1, phien: phien) } }; return }
        v.put("tbh", hoi + 1); progress.save()
        let dm = { [weak self] (b: String) in Do.su("notif_optin", ["step": b, "ask_count": hoi + 1, "max_level": self?.maxLevel() ?? 0]) }
        showCard(Cards.moiNhac(app: self, bat: { [weak self] in dm("card_yes"); self?.showCard(nil); self?.batNhac(tuCaiDat: false) }, sau: { [weak self] in dm("card_no"); self?.showCard(nil) }))
        dm("card_shown")
    }

    // ---------- màn tải ----------
    private var manTai: ManTai?
    /** Màn tải 2,48 s; 0,28 s trước khi hết thì lớp phủ ấm (ToaNang) loang từ cửa nhà trong cảnh, che kín rồi mở ra trên màn chơi. */
    private func moManTai(sau: (() -> Void)?) {
        let v = ManTai(kit: Ui.kit)
        v.daHien = sau
        v.frame = view.bounds; v.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        v.layer.zPosition = 999
        v.tieng = { [weak self] k, r, g in self?.sfx.play(k, rate: r, vol: 0.9 * g) }
        v.phuAm = { [weak self, weak v] c in
            guard let self = self else { return }
            let o = ToaNang(frame: self.view.bounds, cua: c, gioi: Theme.so(self.game.li))
            o.layer.zPosition = 1000
            self.view.addSubview(o); o.chay(kin: { [weak v] in v?.het() })
        }
        v.xong = { [weak self, weak v] in
            v?.removeFromSuperview()
            guard let self = self else { return }
            self.manTai = nil
            self.hoiSoLieu { [weak self] in if let s = self, s.choiDuoc { s.game.resume(); s.luatMoi(s.game.li) } }
        }
        view.addSubview(v); manTai = v
    }

    // ---------- xin đồng ý gửi số liệu ----------
    private var hoiSl: UIView?
    /** Bàn chơi đang ở trên cùng: không có khu vườn, màn tải hay bảng xin đồng ý che. */
    private var choiDuoc: Bool { overlay.isHidden && !game.isHidden && manTai == nil && hoiSl == nil }
    /** Lần mở đầu tiên, ngay sau màn tải: hỏi có cho gửi số liệu chơi không. Bàn chơi đứng yên tới khi trả lời; đã trả lời rồi thì đi tiếp luôn. */
    private func hoiSoLieu(_ xong: @escaping () -> Void) {
        var hoi = !Do.daHoi
        #if DEBUG
        if DoDai.bat || QuayLuat.bat { hoi = false }   // máy tự chơi thì không có ai trả lời
        #endif
        guard hoi else { xong(); return }
        let nen = UIView(frame: view.bounds)
        nen.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        nen.backgroundColor = UIColor(hex: "#B8060922"); nen.layer.zPosition = 950; nen.accessibilityViewIsModal = true
        let the = Cards.xinSoLieu { [weak self] b in
            guard let self = self, let v = self.hoiSl else { return }
            self.hoiSl = nil
            Do.datChoGui(b)
            v.isUserInteractionEnabled = false
            UIView.animate(withDuration: 0.25, animations: { v.alpha = 0 }, completion: { _ in v.removeFromSuperview() })
            xong()
        }
        the.translatesAutoresizingMaskIntoConstraints = false
        nen.addSubview(the)
        NSLayoutConstraint.activate([the.widthAnchor.constraint(equalToConstant: min(dp(346), view.bounds.width - dp(28))),
                                     the.centerXAnchor.constraint(equalTo: nen.centerXAnchor), the.centerYAnchor.constraint(equalTo: nen.centerYAnchor)])
        view.addSubview(nen); hoiSl = nen
        // lớp phủ ấm của màn tải còn đang mở ra: chờ nó tan rồi bảng mới hiện
        nen.alpha = 0; the.transform = CGAffineTransform(translationX: 0, y: dp(16))
        UIView.animate(withDuration: 0.3, delay: 0.45, options: [.curveEaseOut]) { nen.alpha = 1; the.transform = .identity }
    }

    // ---------- GameHost ----------
    private var dayCu = false
    func hud() {
        hudV?.update(game, chuaVuon: chuaVuon(), progress: progress); hudV?.top.chamDo(BangLuat.coMoi(self))
        if let g = game, g.isTutorial != dayCu { dayCu = g.isTutorial; view.setNeedsLayout() }
    }
    /** Nút "?" (F20, Intro.helpCard(tuMan = true) của bản Android): bảng Luật chơi chỉ có thẻ vuốt và nút Xong. */
    func moLuat() {
        Do.su("rules_open", ["source": "in_level", "level": game.li + 1, "has_new": BangLuat.coMoi(self)])
        Do.man("rules")
        sfx.play("go", vol: 0.6)
        showCard(BangLuat.bang(self, co: game.coTrongMan(), bai: game.li == 0 ? 0 : nil, daXem: { [weak self] in self?.hud() }) { [weak self] in self?.showCard(nil) })
    }
    /** Nút "?" ở khu vườn (22/12): cùng bảng Luật chơi, không đánh dấu luật nào của màn đang chơi. */
    func moLuatVuon(_ dong: @escaping () -> Void) {
        Do.su("rules_open", ["source": "garden", "level": game.li + 1, "has_new": BangLuat.coMoi(self)])
        Do.man("rules")
        showCard(BangLuat.bang(self, co: [], daXem: dong) { [weak self] in self?.showCard(nil) })
    }
    func say(_ text: String?, warn: Bool) {
        #if DEBUG
        if QuayLuat.bat { return }
        #endif
        hudV?.say(text, warn: warn)
    }
    func bao(_ text: String) { bao(text, 2.6) }
    func bao(_ text: String, _ giay: Double) {
        #if DEBUG
        if QuayLuat.bat { return }
        #endif
        hudV.bao(text, giay)
    }
    func tatBao() { hudV.tatBaoNgay() }
    func coThe() -> Bool { !cardHost.isHidden || !overlay.isHidden }
    /** Chữ khen nằm dưới thanh lượt, cách một khoảng 23–36 điểm (3,2% chiều cao sân) như positionPraise8 của web. */
    func khen(_ text: String, theo: Bool) {
        guard !text.isEmpty else { return }
        #if DEBUG
        if QuayLuat.bat { return }
        #endif
        let top = hudV.top, sanCao = hudV.bottom.frame.minY - top.frame.maxY
        let y = top.frame.minY + top.luot.frame.maxY + max(23, min(36, sanCao * 0.032))
        // bản 21/12 (§6.1): chữ khen của đàn cuối (thắng màn) chỉ 1020 ms thay vì 1120 ms
        let thang = game.winning || game.conLai().isEmpty
        hudV.khen(text, theo: theo, giua: view.bounds.midX, y: y, rong: view.bounds.width, dai: thang ? 1.02 : 1.12)
    }
    /** Chấm lượt 15 điểm rời ô vừa dùng trên thanh lượt, vòng ra một bên rồi lao vào đèn vừa chạm trong 0,34 s, nhỏ và mờ dần (domBay của web). */
    /** Màn dạy: chạm dồn khi chưa tới lượt chạm thì đồng hồ cát hiện giữa màn, lật qua lật lại rồi mờ đi trong 1,3 s (#dongho của web). */
    private var nangD: CGFloat = 0
    func khe(nang: CGFloat, gian: CGFloat, dem: CGFloat) {
        if hudV.baoV.pad.top != dem { hudV.baoV.pad.top = dem; hudV.baoV.pad.bottom = dem; view.setNeedsLayout() }
        if nangD != nang || hudV.top.gian != gian { nangD = nang; hudV.top.gian = gian; view.setNeedsLayout() }
    }
    func nutLui() -> CGPoint? { dinhNut(hudV?.bottom.undo) }
    func nutGoiY() -> CGPoint? { dinhNut(hudV?.bottom.hint) }
    private func dinhNut(_ n: Phim?) -> CGPoint? {
        guard let u = n, !u.isHidden, let g = game else { return nil }
        return u.convert(CGPoint(x: u.bounds.midX, y: 0), to: g)
    }
    func dongHo() {
        guard let img = Ui.kit.img("dongho") else { return }
        let h: CGFloat = 112, w = h * img.size.width / max(1, img.size.height)
        let v = CALayer(); v.contents = img.cgImage; v.contentsGravity = .resizeAspect
        v.bounds = CGRect(x: 0, y: 0, width: w, height: h); v.position = CGPoint(x: view.bounds.midX, y: view.bounds.height * 0.46); v.zPosition = 900
        v.shadowColor = UIColor.black.cgColor; v.shadowOpacity = 0.7; v.shadowRadius = 9; v.shadowOffset = CGSize(width: 0, height: 6)
        v.opacity = 0
        view.layer.addSublayer(v)
        let e = CAMediaTimingFunction(name: .default)   // ease của CSS
        let r = CAKeyframeAnimation(keyPath: "transform.rotation.z")
        r.values = [0, 0, CGFloat.pi, CGFloat.pi, 0, CGFloat.pi]; r.keyTimes = [0, 0.18, 0.45, 0.6, 0.75, 1]
        let k = CAKeyframeAnimation(keyPath: "transform.scale")
        k.values = [0.5, 1, 1, 1, 1, 1]; k.keyTimes = r.keyTimes
        let o = CAKeyframeAnimation(keyPath: "opacity")
        o.values = [0, 1, 1, 0]; o.keyTimes = [0, 0.18, 0.75, 1]
        for a in [r, k] { a.timingFunctions = Array(repeating: e, count: 5) }
        o.timingFunctions = Array(repeating: e, count: 3)
        let g = CAAnimationGroup(); g.animations = [r, k, o]; g.duration = UIAccessibility.isReduceMotionEnabled ? 0.9 : 1.3
        if UIAccessibility.isReduceMotionEnabled { g.animations = [o] }
        v.add(g, forKey: "dongho")
        DispatchQueue.main.asyncAfter(deadline: .now() + g.duration + 0.05) { v.removeFromSuperlayer() }
    }

    func domBay(_ toi: CGPoint) {
        guard let hudV = hudV else { return }
        let luot = hudV.top.luot, i = game.oVuaDung
        guard !luot.isHidden, i >= 0, i < luot.tamO.count else { return }
        let a = luot.convert(luot.tamO[i], to: view), b = game.convert(toi, to: view)
        let dx = b.x - a.x, dy = b.y - a.y, r = dp(7.5)
        let v = CALayer(); v.bounds = CGRect(x: 0, y: 0, width: 2 * r, height: 2 * r); v.position = a; v.zPosition = 900
        v.shadowColor = UIColor(255, 196, 84).cgColor; v.shadowOpacity = 0.55; v.shadowRadius = dp(6); v.shadowOffset = .zero
        v.shadowPath = UIBezierPath(ovalIn: v.bounds.insetBy(dx: -dp(3), dy: -dp(3))).cgPath
        let q = CAGradientLayer(); q.type = .radial; q.frame = v.bounds; q.cornerRadius = r; q.masksToBounds = true
        q.colors = ["#FFFBE6", "#FFFBE6", "#FFD766", "#F4A93A"].map { UIColor(hex: $0).cgColor }; q.locations = [0, 0.26, 0.52, 1]
        q.startPoint = CGPoint(x: 0.5, y: 0.5); q.endPoint = CGPoint(x: 1, y: 1)
        v.addSublayer(q)
        view.layer.addSublayer(v)
        let p = CAKeyframeAnimation(keyPath: "position")
        p.values = [a, CGPoint(x: a.x + dx * 0.35 + (dx > 0 ? -dp(26) : dp(26)), y: a.y + dy * 0.55), b].map { NSValue(cgPoint: $0) }
        let k = CAKeyframeAnimation(keyPath: "transform.scale"); k.values = [1.25, 1.1, 0.5]
        let o = CAKeyframeAnimation(keyPath: "opacity"); o.values = [1, 1, 0.5]
        for x in [p, k, o] { x.keyTimes = [0, 0.5, 1] }
        let gr = CAAnimationGroup(); gr.animations = [p, k, o]; gr.duration = 0.34
        gr.timingFunction = CAMediaTimingFunction(controlPoints: 0.4, 0, 0.7, 1)
        gr.fillMode = .forwards; gr.isRemovedOnCompletion = false
        v.position = b; v.opacity = 0.5
        v.add(gr, forKey: "bay")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.34) { v.removeFromSuperlayer() }
    }
    /** Lớp sáng ấm từ cửa nhà phủ kín màn hình ngay trước thẻ thắng, rồi mở ra trên thẻ (cua: theo toạ độ bàn chơi). */
    func nangVao(_ cua: CGPoint, kin: @escaping () -> Void) {
        let v = ToaNang(frame: view.bounds, cua: game.convert(cua, to: view), gioi: Theme.so(game.li))
        v.layer.zPosition = 1000
        v.choCanh = { [weak self] in self?.canhThang?.sanSang ?? true }
        view.addSubview(v); v.chay(kin: kin)
    }

    func won(_ stars: Int) {
        hudV.tatBaoNgay()
        let i = game.li
        let cu = progress.stars(i)
        let r = progress.thuongMan(i, stars)
        progress.xoaPhu(i)
        let thap = WinInfo(i: i, stars: stars, moi: cu == 0, hoa: stars >= 3 && cu < 3, reward: r, old: cu)
        if r.n > 0 { Do.su("earn_virtual_currency", ["virtual_currency_name": "dew", "value": r.n, "source": cu == 0 ? "level_win" : "stars_upgrade", "level": i + 1, "balance_after": progress.suong - r.vung]) }
        if r.vung > 0 { Do.su("earn_virtual_currency", ["virtual_currency_name": "dew", "value": r.vung, "source": "zone_bonus", "level": i + 1, "balance_after": progress.suong]) }
        if i == 4 && cu == 0 && Do.lanDau("tutorial_complete") { Do.su("tutorial_complete", ["duration_sec": Int(Date().timeIntervalSince1970 - Do.tMo())]); Do.nguoi("tutorial_done", "1") }
        Do.nguoi("max_level", String(maxLevel()))
        hud()
        // thắng màn cuối: thẻ "Sắp ra mắt" thay cho thẻ thắng
        if i >= levels.count - 1 {
            #if DEBUG
            if DoDai.bat { after(7 / Double(SoatLoi.tocDo)) { [weak self] in self?.daiSang(i) } }
            #endif
            showCard(Cards.sapRaMat(app: self, n: levels.count, coQuyen: tbQuyen, veVuon: { [weak self] in Do.su("coming_soon_action", ["action": "garden"]); self?.vuonNguon = "win_card"; self?.openGarden(thap: thap) }))
            Do.man("coming_soon"); Do.su("coming_soon_shown", ["level": levels.count, "notif_on": tbQuyen])
            sfx.play("chuong")
            return
        }
        let cv = chuaVuon()
        // xong Level 10 lần đầu thì nút chính đưa ra khu vườn
        let bam: (String) -> Void = { a in Do.su("win_card_action", ["level": i + 1, "action": a, "stars": stars]) }
        let tiep: () -> Void = i == Progress.N_VUON - 1 && cv && progress.xongDau ? { [weak self] in bam("garden"); self?.vuonNguon = "first_time"; self?.openGarden(thap: thap) }
                                            : { [weak self] in bam("next_level"); self?.game.nguon = "next_button"; self?.playLevel(i + 1) }
        showCard(Cards.thang(app: self, li: i, stars: stars, reward: r,
                             choiLai: { [weak self] in bam("replay"); self?.game.nguon = "win_replay"; self?.playLevel(i) },
                             veNha: { [weak self] in bam("garden"); self?.vuonNguon = "win_card"; self?.openGarden(thap: thap) },
                             tiep: tiep, moi: thap.moi))
        view.layoutIfNeeded()   // biết ngay chiều cao thẻ để cảnh bắt đầu vẽ nền ở luồng phụ
        Do.man("win_card")
        datCanhThang(stars)
        nauTruoc(i + 1)
        #if DEBUG
        if DoDai.bat { after(7 / Double(SoatLoi.tocDo)) { [weak self] in if self?.game.li == i { self?.daiSang(i) } } }
        #endif
    }

    /** Cảnh rạng đông của bản web phía sau thẻ thắng: trời theo thế giới, quạt tia, đàn đom đóm bay vòng quanh nhà. */
    private weak var canhThang: CanhThang?
    private func datCanhThang(_ stars: Int) {
        guard thangThe, let the = cardHost.subviews.first(where: { $0.accessibilityIdentifier == "thang" }) else { return }
        let mau = game.S.s.filter { $0.st != St.MERGED && $0.st != St.UNBORN }.map { $0.q }
        let c = CanhThang(kit: kit, li: game.li, flies: mau, stars: stars, the: the)
        canhThang = c
        c.frame = cardHost.bounds; c.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        cardHost.insertSubview(c, at: 0)
        cardHost.backgroundColor = .clear
        // cảnh che kín màn hình: tạm ẩn bàn chơi và hai thanh để máy không vẽ lại chúng mỗi khung hình
        let an = [game as UIView, hudV.top, hudV.bottom].filter { !$0.isHidden }
        an.forEach { $0.isHidden = true }
        game.pause()
        c.khiGo = { [weak self] in
            an.forEach { $0.isHidden = false }
            if let s = self, s.overlay.isHidden { s.game.resume() }
        }
        // đang có lớp sáng che kín thì cảnh hiện đủ ngay ở dưới nó; không có (bản thử -xemThang) thì mờ dần ra
        if view.subviews.contains(where: { $0 is ToaNang }) { return }
        c.alpha = 0
        UIView.animate(withDuration: 0.25) { c.alpha = 1 }
    }

    #if DEBUG
    private var thuThuaN = 0
    #endif
    func outOfTaps(_ mau: [Int], _ thieu: Int, _ tang: Bool, _ tangDom: Bool) {
        let i = game.li
        // thẻ tự trừ hạt sương, trả gợi ý và đóng thẻ; ở đây chỉ vào lại màn
        let gan = thieu > 0
        showCard(Cards.hetDom(app: self, mau: mau, thieu: thieu, tang: tang, tangDom: tangDom,
            choiLai: { [weak self] in
                guard let s = self else { return }
                Do.su("lose_card_action", ["level": i + 1, "action": "retry", "dew_balance": s.progress.suong, "near_miss": gan])
                s.game.nguon = "lose_retry"; s.playLevel(i) },
            muaDom: { [weak self] in
                guard let s = self else { return }
                Do.su("lose_card_action", ["level": i + 1, "action": "buy_retry", "dew_balance": s.progress.suong + Progress.GIA_DOM, "near_miss": gan])
                Do.su("spend_virtual_currency", ["virtual_currency_name": "dew", "value": Progress.GIA_DOM, "item_name": "sparks_3", "level": i + 1, "balance_after": s.progress.suong])
                s.game.nguon = "buy_retry"; s.game.choiLaiThem(Progress.THEM); s.hud() }))
        Do.man("lose_card")
        #if DEBUG
        // bản thử: -thuLop 12 -thuThua LMLL → thua lần n thì tự bấm theo chữ thứ n (L: Chơi lại, M: mua thêm đốm), ghi số sao, đốm, gợi ý ra log
        if let ds = UserDefaults.standard.string(forKey: "thuThua").map(Array.init) {
            let n = thuThuaN; thuThuaN += 1
            NSLog("thuThua: thua lần %d · được cộng gợi ý: %@ · được tặng đốm: %@ · gợi ý còn %d", n + 1, tang ? "có" : "không", tangDom ? "có" : "không", game.goiCon)
            if n < ds.count {
                after(1.6) { [weak self] in
                    guard let s = self, s.game.li == i else { return }
                    s.progress.traGoi(i); s.showCard(nil)
                    if ds[n] == "M" { _ = s.progress.tru(Progress.GIA_DOM); s.game.choiLaiThem(Progress.THEM); s.hud() } else { s.playLevel(i) }
                    let ghi = { (luc: String) in NSLog("thuThua:   vào lại (%@) %@: sao %d · đốm hiện %d/%d · gợi ý %d", String(ds[n]), luc, s.game.saoHien(), s.game.domHien - s.game.domAn, s.game.domTong, s.game.goiCon) }
                    ghi("ngay"); after(2.3) { ghi("sau 2,3 s") }
                }
            }
        }
        if DoDai.bat { after(3) { [weak self] in if self?.game.li == i { self?.playLevel(i) } } }
        #endif
    }

    /** Hết gợi ý mà còn đường và đủ hạt sương: mời đổi 30 hạt lấy 1 gợi ý (thẻ tự trừ sương và cộng gợi ý). */
    func doiGoiY() {
        showCard(Cards.doiGoiY(app: self, doi: { [weak self] in
            guard let s = self else { return }
            Do.su("hint_trade", ["level": s.game.li + 1, "choice": "trade"])
            Do.su("spend_virtual_currency", ["virtual_currency_name": "dew", "value": Progress.GIA_GY, "item_name": "hint", "level": s.game.li + 1, "balance_after": s.progress.suong])
            s.hud(); s.game.hint() }))
    }

    // ---------- nút ← và hỏi lại ----------
    /** Nút ←: đã biết khu vườn thì về vườn, chưa thì về màn trước. */
    private func veLui() {
        if !chuaVuon() { hoiLai(false) { [weak self] in self?.openGarden(thap: nil) } }
        else if game.li > 0 { let i = game.li; hoiLai(false, nut: Chu.T("a_mantruoc")) { [weak self] in self?.game.nguon = "prev_level"; self?.playLevel(i - 1) } }
    }

    /** Đang chơi dở (đã chạm) thì hỏi lại trước khi bỏ ván. */
    private func hoiLai(_ choiLai: Bool, nut: String? = nil, _ lam: @escaping () -> Void) {
        if game.taps < 1 || game.over || game.isTutorial || coThe() { lam(); return }
        showCard(Cards.hoiLai(app: self, choiLai: choiLai, nut: nut, co: lam))
    }
}

/**
 Lời nhắc chơi (notify/Nhac.kt của bản Android): rời app thì đặt tối đa 5 thông báo trong 7 ngày, mỗi ngày tối đa 1; mở lại app thì huỷ hết.
 1 đủ sương trang trí (2 giờ sau, mỗi món báo một lần) · 2, 3 nhắc 19:30 tối ngày 1 và ngày 2 · 4, 5 vắng 3 ngày và 7 ngày.
 Chưa có: báo bản cập nhật mới (notify/CapNhat.kt) vì iOS không chạy app lúc vừa cập nhật.
 */
enum Nhac {
    struct Tb { let loai: Int; var t: Date; let tieuDe: String; let noiDung: String }

    private static let GIO = 19, PHUT = 30                           // giờ nhắc buổi tối
    private static let YEN_TU = 21 * 60 + 30, YEN_DEN = 8 * 60 + 30  // giờ yên tĩnh 21:30–08:30

    /** ghi = true khi app đã xuống nền hẳn: ghi nhớ món đã báo và câu nhắc vừa dùng.
        Lúc app mới tạm dừng (kéo Trung tâm điều khiển, hộp thoại hệ thống) thì chỉ đặt lịch, không ghi, để không mất lượt báo món đó. */
    static func lenLich(_ p: Progress, ghi: Bool) {
        let c = UNUserNotificationCenter.current()
        c.removeAllPendingNotificationRequests()
        for (i, tb) in dungChuoi(p, Date(), ghi: ghi).enumerated() {
            let n = UNMutableNotificationContent()
            n.title = tb.tieuDe; n.body = tb.noiDung; n.sound = .default
            n.userInfo = ["tb": tb.loai]
            var d = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: tb.t)
            #if DEBUG
            // bản thử: -thuTb 1 → các thông báo bắn cách nhau 8 giây sau khi rời app, để xem chữ và thử chạm
            if UserDefaults.standard.bool(forKey: "thuTb") { d = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: Date().addingTimeInterval(Double(i + 1) * 8)) }
            #endif
            c.add(UNNotificationRequest(identifier: "gp.nhac\(tb.loai)", content: n, trigger: UNCalendarNotificationTrigger(dateMatching: d, repeats: false)))
        }
        if ghi { p.save() }
    }
    static func huy() { UNUserNotificationCenter.current().removeAllPendingNotificationRequests(); UNUserNotificationCenter.current().removeAllDeliveredNotifications() }

    static func dungChuoi(_ p: Progress, _ now: Date, ghi: Bool) -> [Tb] {
        var ds = [Tb]()
        let tong = p.levels.count, daHet = p.soThang() >= tong
        // số màn để nhắc: màn đang chơi dở; đã thắng hết thì màn đầu tiên chưa đủ 3 sao; đủ sao hết thì nil, chỉ dùng câu không có số màn
        let man: Int? = daHet ? (0..<tong).first { p.stars($0) < 3 }.map { $0 + 1 } : p.unlocked() + 1
        if let mon = Progress.DO.first(where: { !p.coMon(0, $0.k) }), p.suong >= mon.gia, !p.vi.j("tbm").has(mon.k) {
            ds.append(Tb(loai: 1, t: now.addingTimeInterval(2 * 3600), tieuDe: Chu.T("tb_vuon_t"), noiDung: Chu.T("tb_vuon_b", ["s": p.suong, "mon": mon.ten])))
            if ghi { p.vi.j("tbm").put(mon.k, 1) }
        }
        var cu = p.vi.optInt("tbc", -1)
        for d in 1...2 {
            let c = man == nil ? 1 : (0...2).filter { $0 != cu }.randomElement()!
            cu = c
            ds.append(Tb(loai: 1 + d, t: luc(now, d), tieuDe: Chu.T("tb_ngay\(c + 1)_t"), noiDung: Chu.T("tb_ngay\(c + 1)_b", ["n": man ?? tong])))
        }
        if ghi { p.vi.put("tbc", cu) }
        ds.append(Tb(loai: 4, t: now.addingTimeInterval(3 * 86400), tieuDe: Chu.T("tb_lai3_t"), noiDung: Chu.T("tb_lai3_b", ["n": man ?? tong])))
        ds.append(Tb(loai: 5, t: now.addingTimeInterval(7 * 86400), tieuDe: Chu.T("tb_lai7_t"), noiDung: man.map { Chu.T("tb_lai7_b", ["n": $0]) } ?? Chu.T("tb_ngay2_b")))
        for i in ds.indices { ds[i].t = yen(ds[i].t) }
        // mỗi ngày tối đa một: ưu tiên Khu vườn, sau đó thông báo có số lớn hơn
        return Dictionary(grouping: ds) { Calendar.current.startOfDay(for: $0.t) }.values
            .compactMap { cung in cung.first { $0.loai == 1 } ?? cung.max { $0.loai < $1.loai } }.sorted { $0.t < $1.t }
    }

    /** d ngày sau, lúc 19:30. */
    private static func luc(_ t: Date, _ d: Int) -> Date {
        let c = Calendar.current
        return c.date(bySettingHour: GIO, minute: PHUT, second: 0, of: c.date(byAdding: .day, value: d, to: t)!)!
    }
    /** Giờ yên tĩnh: sáng sớm dời sang 19:30 cùng ngày, đêm muộn dời sang 19:30 hôm sau. */
    private static func yen(_ t: Date) -> Date {
        let c = Calendar.current.dateComponents([.hour, .minute], from: t), p = c.hour! * 60 + c.minute!
        return p < YEN_DEN ? luc(t, 0) : p > YEN_TU ? luc(t, 1) : t
    }

    /** Loại thông báo và ngày trong chuỗi, cho notification_open (loaiTb, ngayTb của Do.kt). */
    static func loai(_ id: Int) -> String { id == 1 ? "garden" : id <= 3 ? "evening" : "comeback" }
    static func ngay(_ id: Int) -> Int { [1: 0, 2: 1, 3: 2, 4: 3][id] ?? 7 }
}

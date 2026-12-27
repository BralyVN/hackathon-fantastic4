// Các thẻ hiện lúc chơi (chuyển từ MainActivity.kt, ui/The614.kt, ui/SapRaMat.kt, ui/TheRoi.kt của app Android, viết lại bằng UIKit):
//   thang     thẻ thắng theo chủ đề màn (F33): tiêu đề có huy hiệu, 3 sao nảy, viên hạt sương, nút chính vàng, nút phụ theo chủ đề.
//   hetDom    thẻ "Hết đốm sáng" (F9, F10): đàn còn lại, "Chỉ còn thiếu…", mua +3 đốm sáng bằng hạt sương, chơi lại, quà gợi ý (F7).
//   hoiLai    hỏi lại trước khi chơi lại / rời màn đang chơi dở (F25).
//   doiGoiY   đổi hạt sương lấy 1 gợi ý (F4).
//   moiNhac   mời bật lời nhắc (thông báo).
//   sapRaMat  thẻ Coming Soon sau khi thắng màn cuối.
// Thẻ trả về một UIView; bộ điều khiển đặt bằng app.showCard(v). Thẻ thắng có accessibilityIdentifier "thang" để đặt ở đáy màn hình.
import UIKit
import UserNotifications

enum Cards {

    // MARK: - Thẻ thắng

    /**
     Thẻ thắng (won của MainActivity + The614): tiêu đề "Về nhà rồi!" (hoặc "Cả vườn đã sáng đèn!"), hàng 3 sao, viên hạt sương
     (+ viên "sáng trọn vùng") hoặc dòng kỷ lục, dòng xong bài hướng dẫn (màn dạy), lời mời ra vườn trang trí (khi vừa sáng trọn góc vườn),
     nút chính vàng "Chơi màn n+1" / "Tiếp", hàng nút phụ: Home (về vườn) + "Chơi lại".
     - Gọi sau `progress.thuongMan(li, stars)` (reward là kết quả của nó). Màn cuối (li == levels.count - 1) thì dùng `sapRaMat` thay cho thẻ này như bản Android.
     - tiep: nút "Chơi màn n+1"; nil thì gọi app.playLevel(li + 1). moi: lần đầu thắng màn này (WinInfo.moi), để chọn tiêu đề "thanghet".
     - Thẻ tự diễn cảnh hiện (trồi lên, sao nảy, nút hiện dần) khi được gắn vào cửa sổ.
     */
    static func thang(app: AppHost, li: Int, stars: Int, reward: Reward, choiLai: @escaping () -> Void, veNha: @escaping () -> Void,
                      tiep: (() -> Void)? = nil, moi: Bool = false) -> UIView {
        let p = app.progress, lv = app.levels
        let i = li.clamped(0, max(0, lv.count - 1))
        let r = reward
        let cv = chuaVuon(app)
        let tay = lv.indices.contains(i) && lv[i].tay
        let last = p.soThang() == lv.count && moi
        // bản web: cuoi = đang ở màn cuối → bỏ nút "Chơi màn n+1"
        let cuoi = i >= lv.count - 1
        // xong Level 10 lần đầu thì nút chính đưa ra khu vườn
        let vung = r.vung > 0 && !(tay && cv)
        let dau10 = i == Progress.N_VUON - 1 && cv && p.xongDau
        let realm = 2 * ((i / 20) % 5)   // F33: thẻ nhuộm theo chủ đề màn (Theme.so)
        let man = CaiDat.manHinh(app)
        let rongThe = min(dp(420), man.width) - dp(20)
        let tiepF: () -> Void = { app.showCard(nil); if let t = tiep { t() } else { app.playLevel(i + 1) } }

        let the = TheThang(realm: realm)
        let tieuDe = tieuDe614(Chu.T(last ? "thanghet" : "thang"), realm: realm, rongThe: rongThe)
        let sao = SaoHang(n: stars, rongThe: rongThe, cao: man.height)

        // viên hạt sương được thưởng, hoặc dòng kỷ lục khi chơi lại không vượt kỷ lục
        let thuong: UIView
        if r.n > 0 || vung {
            var ps = [Ui.vien62(r.n)]
            if vung { ps.append(Ui.vien62(r.vung, phu: Chu.T("sangvung"))) }
            thuong = hangGiua(ps, gap: 8)
        } else {
            let cu = p.stars(i)
            thuong = Ui.text(14, bold: true, color: UIColor(hex: "#BACCF0"), center: true, cu >= 3 ? Chu.T("dat3") : Chu.T("kyluc", ["n": cu]))
        }

        // 5 level đầu: điều vừa học, rồi tên level kế; Level 5 nhắc lại cả năm điều đã biết
        var xd: UIView? = nil
        if tay && i < Hud.SO_DAY {
            let s = UIStackView(); s.axis = .vertical; s.spacing = dp(4)
            let a = Ui.text(15, bold: true, color: UIColor(hex: "#F6E7C4"), center: true, Chu.at("mt_giai", i))
            Ui.shadow(a, UIColor(hex: "#7A071027"), dy: dp(1), r: dp(2))
            s.addArrangedSubview(a)
            s.addArrangedSubview(Ui.text(13, bold: true, color: UIColor(hex: "#D9F6E7C4"), center: true,
                                         i < Hud.SO_DAY - 1 ? Chu.T("mt_tiep", ["t": Chu.at("mt_ten", i + 1)]) : Chu.T("mt_hoc")))
            xd = s
        }

        // F54: thắp trọn một góc lần đầu, góc còn ô đất trống đã mở và có món đặt được ngay thì mời ra vườn trang trí (mỗi góc một lần)
        let gocK = i / 5, khuK = gocK / 4
        let keo = r.vung > 0 && !last && i != lv.count - 1 && !cv && !p.daKeo(gocK) && p.datDuocHome(khuK)
        var keoL: UILabel? = nil
        if keo {
            p.keo(gocK)
            let l = Ui.text(14.5, bold: true, color: UIColor(hex: "#FFE2A0"), center: true, Chu.T("keo_l", ["n": p.choTrong(khuK)]))
            keoL = l
        }

        // các nút
        let nut = UIStackView(); nut.axis = .vertical; nut.spacing = dp(9); nut.alignment = .fill
        var phu: UIView? = nil
        if keo {
            nut.addArrangedSubview(Nut(Chu.T("keo_b"), kieu: .mat, icon: nil) { app.showCard(nil); HomeMoi.moTrang = true; veNha() })
            phu = NutPhu(realm: realm, Chu.T("vaoman", ["n": i + 2]), icon: nil, on: tiepF)
        } else if !cuoi {
            if dau10 { nut.addArrangedSubview(Ui.nut62(Chu.T("tiep"), chinh: true) { app.showCard(nil); veNha() }) }
            else { nut.addArrangedSubview(Ui.nut62(Chu.T("vaoman", ["n": i + 2]), chinh: true, on: tiepF)) }
        }
        // anh Khải 19/12: nút phụ "Về vườn" thành "Chơi lại"; về vườn bằng nút Home (bản Android đặt ở góc trái trên màn hình)
        // bản 21/12 (§1.3): màn dạy không có nút "Chơi lại" ((finale || led()) && !preview); nút chữ không còn biểu tượng
        if !keo && !tay { phu = NutPhu(realm: realm, Chu.T("choilai"), icon: nil) { app.showCard(nil); choiLai() } }
        if let f = phu { nut.addArrangedSubview(f) }
        // bản 22/12 (§2.9): nút Home ở góc trái trên màn hình, đúng chỗ và đúng kiểu phím ← lúc chơi; có cả lần đầu xong Level 10
        if !cv || dau10 {
            let h = Phim("xnha", desc: Chu.T("vevuon")) { app.showCard(nil); veNha() }
            if let a = UIImage(named: "hud_pearl_home") { h.ico.image = a; h.tiLe = 0.43 }   // ảnh này không có lề như ảnh của kit
            the.nha = h
        }

        the.stack.addArrangedSubview(tieuDe)
        the.stack.setCustomSpacing(dp(8), after: tieuDe)
        the.stack.addArrangedSubview(sao)
        the.stack.setCustomSpacing(dp(10), after: sao)
        the.stack.addArrangedSubview(thuong)
        var truoc: UIView = thuong
        if let x = xd { the.stack.setCustomSpacing(dp(8), after: truoc); the.stack.addArrangedSubview(x); truoc = x }
        if let k = keoL {
            the.stack.setCustomSpacing(dp(10), after: truoc)
            let w = UIView(); w.addSubview(k); CaiDat.ghim(k, w, dp(6), 0, dp(6), 0)
            the.stack.addArrangedSubview(w); truoc = w
        }
        the.stack.setCustomSpacing(dp(keoL != nil ? 8 : 14), after: truoc)
        if !nut.arrangedSubviews.isEmpty { the.stack.addArrangedSubview(nut) }

        // nhịp hiện của bản web: khung trồi lên, sao 1-2-3 nảy (trong SaoThe), viên thưởng, rồi các nút
        // bản 21/12 (§6.1): giấy trồi lên 0,35 s (12 điểm, cubic-bezier(.2,.7,.28,1)); nút 0,35 s từ 0,25 s; quà 0,35 s từ 0,23 s;
        // dòng tiến độ 0,34 s từ 0,15 s. Nút (cả nút Home) chỉ bấm được sau 600 ms (WIN_BUTTONS_MS).
        the.vao = { [weak the, weak thuong, weak xd, weak nut, weak keoL] in
            guard let the = the else { return }
            let calm = UIAccessibility.isReduceMotionEnabled
            if calm { return }   // Giảm chuyển động (§8 gói 22/12): thẻ hiện ngay, không mờ dần, không trồi
            the.alpha = 0; the.transform = CGAffineTransform(translationX: 0, y: 12)
            let rise = UICubicTimingParameters(controlPoint1: CGPoint(x: 0.2, y: 0.7), controlPoint2: CGPoint(x: 0.28, y: 1))
            let a = UIViewPropertyAnimator(duration: 0.35, timingParameters: rise)
            a.addAnimations { the.alpha = 1; the.transform = .identity }; a.startAnimation()
            if let n = nut {
                func khoa(_ v: UIView, _ mo: Bool) {
                    if let st = v as? UIStackView { st.arrangedSubviews.forEach { khoa($0, mo) } } else { v.isUserInteractionEnabled = mo }
                }
                n.arrangedSubviews.forEach { khoa($0, false) }
                after(0.6) { [weak n] in n?.arrangedSubviews.forEach { khoa($0, true) } }
            }
            func hien(_ v: UIView?, _ delay: Double, _ dur: Double, _ t: CGAffineTransform) {
                guard let v = v else { return }
                v.alpha = 0; v.transform = t
                UIView.animate(withDuration: dur, delay: delay, options: [.curveEaseOut, .allowUserInteraction]) { v.alpha = 1; v.transform = .identity }
            }
            hien(thuong, 0.23, 0.35, CGAffineTransform(scaleX: 0.6, y: 0.6))
            hien(xd, 0.15, 0.34, CGAffineTransform(translationX: 0, y: dp(10)))
            hien(nut, 0.25, 0.35, CGAffineTransform(translationX: 0, y: dp(10)))
            hien(keoL, 0.15, 0.34, .identity)
        }
        return the
    }

    // MARK: - Thẻ "Hết đốm sáng"

    /**
     Thẻ thua "Hết đốm sáng" của base 6.1 (outOfTaps): nút nhà ở góc trái (đã biết khu vườn), số hạt sương ở góc phải,
     hình các đàn còn lại, "Còn n đom đóm chưa về nhà", dòng quà gợi ý (tang), "Chỉ còn thiếu…" khi thieu > 0,
     nút "Chơi lại +3 đốm sáng" (giá Progress.GIA_DOM hạt sương, thiếu hạt thì mờ) và nút "Chơi lại".
     - mau: màu các đàn chưa về nhà (game.conLai()). Màn là app.current.
     - Thẻ tự trừ hạt sương + traGoi rồi đóng thẻ, phát tiếng, rung; muaDom() chỉ cần nạp lại màn với Progress.THEM đốm thêm và cập nhật HUD.
     - choiLai: thẻ đã traGoi và đóng thẻ; bộ điều khiển chơi lại màn (playLevel(current)).
     - Nút nhà góc trái: đóng thẻ rồi app.openGarden(thap: nil).
     */
    static func hetDom(app: AppHost, mau: [Int], thieu: Int, tang: Bool, tangDom: Bool = false, choiLai: @escaping () -> Void, muaDom: @escaping () -> Void) -> UIView {
        let p = app.progress, i = app.current
        let du = p.suong >= Progress.GIA_DOM
        var parts = [UIView]()
        parts.append(danHinh(app, mau))
        let con = Ui.text(14, color: Ui.CARD_SOFT, center: true, Chu.T("conve", ["n": mau.count])); con.font = CaiDat.dam(14, .bold)
        parts.append(con)
        if tang {
            // F7: thua lần 2, 4, 6… thì tặng 1 gợi ý
            let iv = UIImageView(image: CaiDat.anhSat(app.kit, "xhint_t")); iv.contentMode = .scaleAspectFit; CaiDat.co(iv, dp(22), dp(22))
            let l = Ui.text(15, bold: true, color: Ui.CARD_GOLD, center: true, Chu.T("tangy"))
            let h = UIStackView(arrangedSubviews: [iv, l]); h.axis = .horizontal; h.alignment = .center; h.spacing = dp(6)
            parts.append(Ui.center(h))
        }
        if tangDom {
            // thua màn này nhiều lần: các lượt chơi sau có thêm 2 đốm (tangD của web), kèm hai chấm đốm sáng
            let cham = (0..<TrinhDo.TANG).map { _ -> UIView in
                let v = UIView(); v.backgroundColor = UIColor(hex: "#FFE89A"); v.layer.cornerRadius = dp(5)
                v.layer.shadowColor = UIColor(hex: "#FFAA28").cgColor; v.layer.shadowOpacity = 0.9; v.layer.shadowRadius = dp(4); v.layer.shadowOffset = .zero
                CaiDat.co(v, dp(10), dp(10)); return v
            }
            let l = Ui.text(15, bold: true, color: Ui.CARD_GOLD, center: true, Chu.T("tangdom", ["n": TrinhDo.TANG]))
            let h = UIStackView(arrangedSubviews: cham + [l]); h.axis = .horizontal; h.alignment = .center; h.spacing = dp(6)
            parts.append(Ui.center(h))
        }
        if thieu > 0 {
            let l = UILabel(); l.numberOfLines = 0
            l.attributedText = html(Chu.T("thieu", ["n": thieu]), size: 15.5, color: Ui.CARD_TEXT)
            parts.append(l)
        }
        // nút mua: chơi lại màn từ đầu với đốm gốc + 3; thiếu hạt thì mờ, giá đỏ
        // §3.3: giá bằng chữ "(n hạt sương)" thay cho ô giọt + số
        let mua = nut(app, Chu.T("laithem", ["n": Progress.THEM]) + " (" + Ui.giaChu(Progress.GIA_DOM) + ")", chinh: true, icon: nil) {
            guard p.tru(Progress.GIA_DOM) else { return }
            p.traGoi(i)
            app.showCard(nil); app.sfx.play("suong"); app.haptic("medium")
            muaDom()
        }
        mua.isEnabled = du
        mua.accessibilityLabel = Chu.T("laithem", ["n": Progress.THEM]) + ": " + Chu.T("giamua", ["g": Progress.GIA_DOM])
        parts.append(mua)
        parts.append(nut(app, Chu.T("lai"), chinh: false, icon: nil) { p.traGoi(i); app.showCard(nil); choiLai() })
        let the = Ui.card(Chu.T("hetdom"), parts)

        // hai biểu tượng góc trên của thẻ
        let khung = KhungVao()
        khung.addSubview(the); CaiDat.ghim(the, khung)
        let m = dp(12)
        var trai: UIView? = nil
        if !chuaVuon(app) {
            let nha = NutGoc(icon: CaiDat.anhSat(app.kit, "xnha_t")) { app.showCard(nil); app.openGarden(thap: nil) }
            nha.accessibilityLabel = Chu.T("vevuon")
            khung.addSubview(nha); CaiDat.co(nha, dp(40), dp(43))
            NSLayoutConstraint.activate([nha.leadingAnchor.constraint(equalTo: khung.leadingAnchor, constant: m), nha.topAnchor.constraint(equalTo: khung.topAnchor, constant: m)])
            trai = nha
        }
        let tui = TuiSuong(giot: app.kit.img("giot"), n: p.suong, mau: du ? UIColor(207, 235, 255) : UIColor(255, 0x8A, 0x7A))
        tui.accessibilityLabel = Chu.T("comua", ["a": p.suong])
        khung.addSubview(tui); tui.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([tui.trailingAnchor.constraint(equalTo: khung.trailingAnchor, constant: -m), tui.topAnchor.constraint(equalTo: khung.topAnchor, constant: m),
                                     tui.heightAnchor.constraint(equalToConstant: dp(43))])
        // nút nhà / ô hạt sương ở hai góc không được đè lên tiêu đề (màn hẹp, số hạt dài): thu nhỏ chữ tiêu đề cho vừa khoảng giữa
        if let w = the.stack.arrangedSubviews.first, let h = w.subviews.first {
            if let l = nhan(h) {
                l.numberOfLines = 1; l.adjustsFontSizeToFitWidth = true; l.minimumScaleFactor = 15 / 22; l.lineBreakMode = .byTruncatingTail
                l.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            }
            h.trailingAnchor.constraint(lessThanOrEqualTo: tui.leadingAnchor, constant: -dp(10)).isActive = true
            if let t = trai { h.leadingAnchor.constraint(greaterThanOrEqualTo: t.trailingAnchor, constant: dp(10)).isActive = true }
            // khoảng giữa không đủ cho cả chữ lẫn hai vạch sáng thì bỏ vạch, để chữ không bị cắt thành "Out of sp…"
            if let hang = h as? UIStackView, let l = nhan(h) {
                let chu = l.intrinsicContentSize.width, vach = hang.arrangedSubviews.filter { $0 is Vach }
                let canVach = chu + CGFloat(vach.count) * (dp(26) + hang.spacing)
                khung.khiDat = { rong in
                    let giua = rong - 2 * (m + tui.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize).width + dp(10)), an = canVach > giua
                    for v in vach where v.isHidden != an { v.isHidden = an }
                }
            }
        }
        return khung
    }

    // MARK: - Hỏi lại

    /**
     Hỏi lại trước khi bỏ ván đang chơi dở (hoiLaiThe của MainActivity). Mặc định: "Chơi lại màn n?", "Các bước vừa đi sẽ bị xóa.",
     nút vàng "Chơi lại từ đầu" và nút tím "Tiếp tục chơi". Màn là app.current.
     - choiLai = false: hỏi trước khi rời màn (tiêu đề "Màn n", nút "Về vườn" có hình nhà).
     - nut / tieu: chữ nút và tiêu đề khác (vd. "Về màn trước", "Chơi màn n" từ bảng chọn màn).
     - khoi: khối trạng thái ván thay cho dòng nhắc (xem `khoiRoi`).
     - co(): chạy sau khi thẻ đã đóng.
     */
    static func hoiLai(app: AppHost, choiLai: Bool = true, nut: String? = nil, tieu: String? = nil, khoi: UIView? = nil, co: @escaping () -> Void) -> UIView {
        let n = app.current + 1
        let title = tieu ?? (choiLai ? Chu.T("hoilai", ["n": n]) : Chu.T("man", ["n": n]))
        var parts = [UIView]()
        if let k = khoi { parts.append(k) }
        else if choiLai || tieu != nil { parts.append(Ui.text(15, color: Ui.CARD_SOFT, center: true, Chu.T("hoilai2"))) }
        // anh Khải 19/12: icon trên nút trong thẻ lúc chơi cùng kiểu phím dưới (xreset_t, xnha_t, xchoi_t)
        let icon = choiLai ? "xreset_t" : (nut != nil ? "xchoi_t" : "xnha_t")
        // anh Thiện 27/12: rời màn (về vườn, màn trước) thì "Chơi tiếp" là nút chính vàng ở trên, nút rời đi là nút phụ tím
        let lam = Cards.nut(app, nut ?? Chu.T(choiLai ? "lai0" : "vevuon"), chinh: choiLai, icon: icon) { app.showCard(nil); co() }
        let tiep = Ui.nut(Chu.T("tiepchoi8"), chinh: !choiLai) { app.showCard(nil) }
        parts += choiLai ? [lam, tiep] : [tiep, lam]
        return Ui.card(title, parts)
    }

    /**
     Khối trạng thái ván cho thẻ hỏi lại (TheRoi.khoi): ảnh chụp bàn chơi trong khung vàng (nếu có), hàng đom đóm
     (về nhà thì có màu, chưa về thì nhạt), "Đã về nhà: a/b đàn" và dòng nhắc các bước vừa đi sẽ bị xoá.
     - dan: từng đàn đang có trên bàn (bỏ đàn đã nhập / chưa sinh): màu và đã về nhà chưa.
     */
    static func khoiRoi(app: AppHost, anh: UIImage?, dan: [(mau: Int, ve: Bool)]) -> UIView {
        let s = UIStackView(); s.axis = .vertical; s.alignment = .fill; s.spacing = dp(2)
        let man = CaiDat.manHinh(app)
        if let bm = anh, bm.size.width > 0, bm.size.height > 0 {
            // ảnh cao tối đa 190dp (màn thấp thì 24% chiều cao), rộng tối đa 280dp, giữ tỉ lệ
            let cao = min(dp(190), man.height * 0.24)
            let k = min(cao / bm.size.height, dp(280) / bm.size.width)
            let khung = KhungAnh()
            let iv = UIImageView(image: bm); iv.contentMode = .scaleToFill; iv.clipsToBounds = true; iv.layer.cornerRadius = dp(14)
            khung.addSubview(iv); CaiDat.ghim(iv, khung, dp(4), dp(4), dp(4), dp(4))
            CaiDat.co(iv, (bm.size.width * k).rounded(), (bm.size.height * k).rounded())
            s.addArrangedSubview(Ui.center(khung))
            s.setCustomSpacing(dp(10), after: s.arrangedSubviews.last!)
        }
        let sz = dp(dan.count >= 5 ? 28 : 34)
        let hang = UIStackView(); hang.axis = .horizontal; hang.alignment = .center; hang.spacing = dp(4)
        for d in dan {
            let c = COL[safe: d.mau].map { String($0) } ?? "y"
            let iv = UIImageView(image: app.kit.img(d.ve ? "ff\(c)" : "ff\(c)m")); iv.contentMode = .scaleAspectFit
            CaiDat.co(iv, sz, sz); hang.addArrangedSubview(iv)
        }
        if !dan.isEmpty { s.addArrangedSubview(Ui.center(hang)) }
        let ve = dan.filter { $0.ve }.count
        let a = Ui.text(15.5, bold: true, color: UIColor(hex: "#FFE3A0"), center: true, Chu.T("roi_ve", ["a": ve, "b": dan.count]))
        Ui.shadow(a, CaiDat.NAU_BONG, dy: dp(1.5))
        s.addArrangedSubview(a)
        s.setCustomSpacing(dp(4), after: a)
        s.addArrangedSubview(Ui.text(14.5, color: Ui.CARD_SOFT, center: true, Chu.T("hoilai2")))
        return s
    }

    // MARK: - Đổi gợi ý

    /**
     F4: hết gợi ý mà còn đường và đủ hạt sương: mời đổi Progress.GIA_GY hạt lấy 1 gợi ý (màn app.current).
     Thẻ tự trừ hạt sương, cộng 1 gợi ý (phu.x) của màn, đóng thẻ, phát tiếng, rung rồi gọi doi() để bộ điều khiển cập nhật HUD và hiện gợi ý.
     */
    static func doiGoiY(app: AppHost, doi: @escaping () -> Void) -> UIView {
        let p = app.progress
        let co = Ui.text(15, color: Ui.CARD_SOFT, center: true, Chu.T("co", ["a": p.suong]))
        let nut = Ui.nut(Chu.T("doi") + " " + Ui.giaChu(Progress.GIA_GY), chinh: true) {
            guard p.tru(Progress.GIA_GY) else { return }
            let ph = p.phuM(app.current); ph.put("x", ph.optInt("x") + 1); p.save()
            app.showCard(nil); app.sfx.play("suong"); app.haptic("medium")
            doi()
        }
        nut.accessibilityLabel = Chu.T("doi") + " " + Chu.T("giamua", ["g": Progress.GIA_GY])
        let khong = Ui.nut(Chu.T("tunghi"), chinh: false) { app.showCard(nil) }
        return Ui.card(Chu.T("doiy"), [co, nut, khong])
    }

    // MARK: - Mời bật lời nhắc

    /** Thẻ mời bật lời nhắc: "Cho phép thông báo?", nút vàng "Cho phép" (đóng thẻ rồi bat()) và nút tím "Để sau" (đóng thẻ rồi sau()). */
    static func moiNhac(app: AppHost, bat: @escaping () -> Void, sau: @escaping () -> Void) -> UIView {
        Ui.card(Chu.T("tb_hoi_t"), [
            Ui.text(16, bold: true, color: Ui.CARD_TEXT, center: true, Chu.T("tb_hoi_b")),
            nut(app, Chu.T("tb_bat"), chinh: true, icon: nil) { app.showCard(nil); bat() },
            Ui.nut(Chu.T("tb_sau"), chinh: false) { app.showCard(nil); sau() },
        ])
    }

    // MARK: - Xin đồng ý gửi số liệu

    /** Bảng hỏi lúc mở app lần đầu (App Review 5.1.1(ii), 5.1.2(i)): thu gì, để làm gì, gửi cho ai; hai nút to bằng nhau và đường tới trang chính sách. */
    static func xinSoLieu(_ traLoi: @escaping (Bool) -> Void) -> UIView {
        let link = UIButton(type: .system)
        link.setAttributedTitle(NSAttributedString(string: Chu.T("cd_bm"), attributes: [.font: CaiDat.dam(14.5, .semibold), .foregroundColor: CaiDat.VANG,
                                                                                       .underlineStyle: NSUnderlineStyle.single.rawValue]), for: .normal)
        link.addAction(UIAction { [weak link] _ in LienKet.mo(LienKet.BAO_MAT, tu: link?.window) }, for: .touchUpInside)
        link.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
        let the = Ui.card(Chu.T("sl_t"), [
            Ui.text(16, bold: true, color: Ui.CARD_TEXT, center: true, Chu.T("sl_b")),
            Ui.text(14.5, color: Ui.CARD_SOFT, center: true, Chu.T("sl_n")),
            Ui.nut(Chu.T("sl_co"), chinh: true) { traLoi(true) },
            Ui.nut(Chu.T("sl_khong"), chinh: false) { traLoi(false) },
            link,
        ])
        the.stack.setCustomSpacing(dp(2), after: the.stack.arrangedSubviews[the.stack.arrangedSubviews.count - 2])
        return the
    }

    // MARK: - Coming Soon

    /**
     Thẻ "Coming Soon" sau khi thắng màn cuối (n = số màn): tiêu đề chúc mừng, hình chuông đung đưa có hai chú đom đóm,
     "Đón chờ các màn tiếp theo…", nút "Bật thông báo" (để báo khi có bản cập nhật; máy đã cho phép thì ẩn) và nút tím "Về vườn".
     - Thẻ tự hỏi quyền thông báo của iOS (không bật lời nhắc chơi mỗi tối), ghi nhớ progress.vi "cn" / "cnN" như ghiNhoCN của bản Android.
     - coQuyen: biết sẵn máy đã cho phép thông báo chưa; nil thì thẻ tự hỏi UNUserNotificationCenter.
     - veVuon(): chạy sau khi thẻ đã đóng (bộ điều khiển mở khu vườn với WinInfo của lần thắng).
     - Thẻ tự trồi lên và rung chuông (tiếng "chuong") khi được gắn vào cửa sổ.
     */
    static func sapRaMat(app: AppHost, n: Int, coQuyen: Bool? = nil, veVuon: @escaping () -> Void) -> UIView {
        let p = app.progress
        let calm = UIAccessibility.isReduceMotionEnabled
        let chuong = ChuongView(kit: app.kit, calm: calm)
        let chuongW = Ui.center(chuong)
        let wk = chuong.widthAnchor.constraint(equalToConstant: dp(264)); wk.priority = .defaultHigh; wk.isActive = true
        chuong.heightAnchor.constraint(equalTo: chuong.widthAnchor, multiplier: 128.0 / 264.0).isActive = true
        chuong.isAccessibilityElement = false

        let loi = Ui.text(17, bold: true, color: UIColor(hex: "#FFE498"), center: true, Chu.T("cs_b"))
        let tt = Ui.text(14.5, color: Ui.CARD_SOFT, center: true, Chu.T("cs_tb"))
        let tr = TrangThaiSRM()
        tr.tt = tt; tr.chuong = chuong
        let ghiNho = { p.vi.put("cn", 1); p.vi.put("cnN", app.levels.count); p.save() }
        let nut = Ui.nut(Chu.T("cs_bat"), chinh: true) { [weak tr] in
            ghiNho()
            UNUserNotificationCenter.current().getNotificationSettings { s in
                DispatchQueue.main.async {
                    switch s.authorizationStatus {
                    case .authorized, .provisional, .ephemeral:
                        app.sfx.play("chuong"); tr?.daCo(true)
                    case .notDetermined:
                        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { ok, _ in
                            DispatchQueue.main.async {
                                if ok { app.sfx.play("chuong"); tr?.daCo(true) } else { tr?.biChan() }
                            }
                        }
                    default:
                        // đã từ chối hẳn: hệ thống không hỏi nữa, mở trang cài đặt của app để người chơi tự bật
                        tr?.biChan()
                        if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) }
                    }
                }
            }
        }
        tr.nut = nut
        let ve = Ui.nut(Chu.T("vevuon"), chinh: false) { app.showCard(nil); veVuon() }
        let the = Ui.card(Chu.T("cs_t", ["n": n]), [chuongW, loi, tt, nut, ve])
        the.stack.setCustomSpacing(dp(4), after: the.stack.arrangedSubviews[0])

        func kiemTra(_ vuaBat: Bool) {
            UNUserNotificationCenter.current().getNotificationSettings { s in
                let co = [.authorized, .provisional, .ephemeral].contains(s.authorizationStatus)
                DispatchQueue.main.async {
                    guard co, tr.nut?.isHidden == false else { return }
                    ghiNho(); tr.daCo(vuaBat)
                    if vuaBat { app.sfx.play("chuong") }
                }
            }
        }
        if let c = coQuyen { if c { ghiNho(); tr.daCo(false) } } else { kiemTra(false) }

        let khung = KhungVao()
        khung.addSubview(the); CaiDat.ghim(the, khung)
        khung.giu = tr
        khung.vao = { [weak khung] in
            guard let k = khung else { return }
            k.alpha = 0; if !calm { k.transform = CGAffineTransform(translationX: 0, y: dp(40)) }
            UIView.animate(withDuration: 0.32, delay: 0, options: [.curveEaseOut, .allowUserInteraction]) { k.alpha = 1; k.transform = .identity }
            app.sfx.play("chuong")
        }
        // quay lại từ Cài đặt của máy: đã cho phép thông báo thì bỏ nút
        khung.veApp = { kiemTra(true) }
        return khung
    }

    // MARK: - Phần dùng chung của các thẻ

    /** Chưa ra khu vườn lần nào. */
    /** Bảng nhỏ khi chạm bộ đếm: kiếm và tiêu hạt sương thế nào. */
    static func hatSuong(_ app: AppHost) -> UIView {
        let g = { (n: Int) in "💧\(n)" }
        func dong(_ s: String) -> UILabel { Ui.text(14, color: Ui.TEXT, s) }
        let cot = UIStackView(); cot.axis = .vertical; cot.spacing = dp(4); cot.alignment = .fill
        for v in [Ui.text(15, bold: true, color: Ui.GOLD, Chu.T("cachco")), dong(Chu.T("h1", ["a": g(Progress.THUONG[1]), "b": g(Progress.THUONG[3])])), dong(Chu.T("h2")),
                  dong(Chu.T("h3", ["a": g(Progress.THUONG_VUNG)])), dong(Chu.T("h4"))] { cot.addArrangedSubview(v) }
        cot.setCustomSpacing(dp(10), after: cot.arrangedSubviews.last!)
        cot.addArrangedSubview(Ui.text(15, bold: true, color: Ui.GOLD, Chu.T("dungde")))
        cot.addArrangedSubview(dong(Chu.T("h5", ["a": g(Progress.DO[0].gia)])))
        if !Progress.GY_VOHAN { cot.addArrangedSubview(dong(Chu.T("h6", ["a": g(Progress.GIA_GY)]))) }
        cot.addArrangedSubview(dong(Chu.T("h7", ["n": Progress.THEM, "a": g(Progress.GIA_DOM)])))
        let card = Ui.card(Chu.T("hat"), [cot, Ui.nut(Chu.T("xong"), chinh: true) { app.showCard(nil) }])
        card.onBack = { app.showCard(nil) }
        return card
    }
    static func chuaVuon(_ app: AppHost) -> Bool {
        app.progress.chuaVuon
    }

    /** Hình các đàn đom đóm (ảnh dd<màu>0, cao 74 như domMat của bản web), tự thu nhỏ khi nhiều đàn không đủ chỗ. */
    private static func danHinh(_ app: AppHost, _ mau: [Int]) -> UIView {
        let rong = min(dp(346), CaiDat.manHinh(app).width - dp(28)) - dp(46)
        let n = CGFloat(max(1, mau.count))
        let w = min(dp(76), (rong - (n - 1) * dp(4)) / n), h = w * 74 / 76
        let s = UIStackView(); s.axis = .horizontal; s.alignment = .center; s.spacing = dp(4)
        for c in mau {
            let k = COL[safe: c].map { String($0) } ?? "y"
            let iv = UIImageView(image: app.kit.img("dd\(k)0")); iv.contentMode = .scaleAspectFit
            CaiDat.co(iv, w, h); s.addArrangedSubview(iv)
        }
        s.isAccessibilityElement = false
        return Ui.center(s)
    }

    /** Hàng ngang căn giữa các viên (Ui.vien62 trả về khung rộng hết chiều ngang: bó lại theo viên bên trong). */
    private static func hangGiua(_ vs: [UIView], gap: CGFloat) -> UIView {
        for v in vs { if let b = v.subviews.first { v.widthAnchor.constraint(equalTo: b.widthAnchor).isActive = true } }
        let h = UIStackView(arrangedSubviews: vs); h.axis = .horizontal; h.alignment = .center; h.spacing = dp(gap)
        // kéo hàng về bề ngang nhỏ nhất (các viên giữ đúng cỡ chữ của mình, không bị giãn)
        let gon = h.widthAnchor.constraint(equalToConstant: 0); gon.priority = .fittingSizeLevel; gon.isActive = true
        return Ui.center(h)
    }

    /** Nút bảng chung. Bản 21/12 (§3.2) bỏ biểu tượng trước chữ: chỉ còn chữ (tham số icon giữ cho chỗ gọi cũ). */
    private static func nut(_ app: AppHost, _ label: String, chinh: Bool, icon: String? = nil, on: @escaping () -> Void) -> Nut {
        Ui.nut(label, chinh: chinh, on: on)
    }

    /** Chữ có đoạn <b>…</b> (chuỗi "thieu" của chu.json): phần trong thẻ b in đậm. */
    private static func html(_ s: String, size: CGFloat, color: UIColor) -> NSAttributedString {
        let ps = NSMutableParagraphStyle(); ps.alignment = .center
        let out = NSMutableAttributedString()
        func them(_ t: Substring, _ dam: Bool) {
            out.append(NSAttributedString(string: String(t), attributes: [.font: Ui.font(size, bold: dam), .foregroundColor: color, .paragraphStyle: ps]))
        }
        var i = s.startIndex, dam = false
        while i < s.endIndex {
            if let r = s.range(of: dam ? "</b>" : "<b>", range: i..<s.endIndex) { them(s[i..<r.lowerBound], dam); i = r.upperBound; dam.toggle() }
            else { them(s[i...], dam); break }
        }
        return out
    }

    /** Tìm nhãn chữ đầu tiên trong cây view. */
    private static func nhan(_ v: UIView) -> UILabel? {
        if let l = v as? UILabel { return l }
        for s in v.subviews { if let l = nhan(s) { return l } }
        return nil
    }

    // MARK: - Thẻ thắng theo chủ đề (The614)

    /** --high, --deep, --floor, --rim, --light, --ink, --accentTop, --accentMid, --accentBase theo chủ đề 0, 2, 4, 6, 8. */
    fileprivate static let MAU: [Int: [String]] = [
        0: ["#294b5b", "#162947", "#111833", "#86dfb5", "#b1f0cc", "#0a1a32", "#67a792", "#33796f", "#22525f"],
        2: ["#1b6580", "#103955", "#0b1936", "#63e5ee", "#abf5f5", "#071e36", "#429ec0", "#246996", "#1a4074"],
        4: ["#794674", "#462450", "#211436", "#ff9dbd", "#ffd0dc", "#321334", "#cd72a3", "#9f467e", "#732e66"],
        6: ["#524583", "#292650", "#111732", "#baabff", "#dbccff", "#1c1239", "#9c84d4", "#6b54a8", "#483572"],
        8: ["#854852", "#52273f", "#251630", "#ffc06e", "#ffdaaa", "#2e1127", "#419c9e", "#236978", "#1c495f"],
    ]
    fileprivate static func mau(_ realm: Int, _ i: Int) -> UIColor { UIColor(hex: (MAU[realm] ?? MAU[0]!)[i]) }
    fileprivate static func pha(_ a: UIColor, _ b: UIColor, _ t: CGFloat) -> UIColor {
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0, r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        a.getRed(&r1, green: &g1, blue: &b1, alpha: &a1); b.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        return UIColor(red: r1 + (r2 - r1) * t, green: g1 + (g2 - g1) * t, blue: b1 + (b2 - b1) * t, alpha: 1)
    }
    fileprivate static func gradient(_ c: [UIColor], _ loc: [CGFloat]? = nil) -> CGGradient {
        let l = loc ?? c.indices.map { CGFloat($0) / CGFloat(max(1, c.count - 1)) }
        return CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: c.map { $0.cgColor } as CFArray, locations: l)!
    }

    /** Tiêu đề thẻ thắng: huy hiệu · chữ · huy hiệu (lật). Rộng huy hiệu clamp(31, 11% thẻ, 57); chữ dài thì tự thu nhỏ (tối thiểu 18). */
    private static func tieuDe614(_ t: String, realm: Int, rongThe: CGFloat) -> UIView {
        let w = (rongThe * 0.11).clamped(dp(31), dp(57)), h = w * 34 / 56
        let gap = (rongThe * 0.02).clamped(dp(5), dp(11))
        let a = HuyHieu(realm: realm, lat: false), b = HuyHieu(realm: realm, lat: true)
        CaiDat.co(a, w, h); CaiDat.co(b, w, h)
        let l = Ui.text(28.4, bold: true, color: UIColor(hex: "#FFF1C6"), center: true, t)
        l.numberOfLines = 1; l.adjustsFontSizeToFitWidth = true; l.minimumScaleFactor = 18 / 28.4; l.lineBreakMode = .byTruncatingTail
        l.accessibilityTraits = .header
        Ui.shadow(l, CaiDat.NAU_BONG, dy: dp(2))
        let cho = rongThe - dp(44) - 2 * w - 2 * gap
        if cho > 0 { l.widthAnchor.constraint(lessThanOrEqualToConstant: cho).isActive = true }
        l.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let row = UIStackView(arrangedSubviews: [a, l, b]); row.axis = .horizontal; row.alignment = .center; row.spacing = gap
        return Ui.center(row)
    }
}

// MARK: - View riêng của các thẻ

/** Khung thẻ thắng paper62[data-realm]: viền vàng–rim–nâu, nền --deep → --floor, quầng --high trên cùng, viền trong --ink + rim 55%. */
private final class TheThang: UIView {
    let realm: Int
    let stack = UIStackView()
    var vao: (() -> Void)?
    /** Nút Home ở góc trái trên màn hình, đặt vào khung chứa thẻ khi thẻ hiện (khung dọn thì nút đi theo). */
    var nha: Phim?
    private var daVao = false
    init(realm: Int) {
        self.realm = realm
        super.init(frame: .zero)
        isOpaque = false; backgroundColor = .clear; contentMode = .redraw; clipsToBounds = false
        layer.shadowColor = UIColor(hex: "#03051b").cgColor; layer.shadowOpacity = 0.5; layer.shadowRadius = 14; layer.shadowOffset = CGSize(width: 0, height: 10)
        accessibilityIdentifier = "thang"
        stack.axis = .vertical; stack.alignment = .fill
        addSubview(stack); CaiDat.ghim(stack, self, dp(22), dp(18), dp(22), dp(20))
    }
    required init?(coder: NSCoder) { fatalError() }
    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil && !daVao { daVao = true; vao?(); datNha() }
    }
    private func datNha() {
        guard let h = nha, let k = superview else { return }
        k.addSubview(h); h.translatesAutoresizingMaskIntoConstraints = false
        let a = k.safeAreaLayoutGuide, le: CGFloat = k.bounds.width <= 350 ? 10 : px(16)
        NSLayoutConstraint.activate([h.leadingAnchor.constraint(equalTo: a.leadingAnchor, constant: le), h.topAnchor.constraint(equalTo: a.topAnchor, constant: Dp.man.height <= 740 ? 6 : px(9)),
                                     h.widthAnchor.constraint(equalToConstant: px(48)), h.heightAnchor.constraint(equalToConstant: px(48))])
        if UIAccessibility.isReduceMotionEnabled { return }
        h.alpha = 0; h.isUserInteractionEnabled = false
        UIView.animate(withDuration: 0.18, delay: 0.42, options: []) { h.alpha = 1 }
        after(0.6) { [weak h] in h?.isUserInteractionEnabled = true }
    }
    override func layoutSubviews() { super.layoutSubviews(); layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: dp(28)).cgPath }
    /** Bản 21/12: bỏ viền vàng chuyển màu và hai vòng trong; chỉ còn viền 1 #ffda8bb8 và bóng 0 10 28 #03051b80 (đặt ở init). */
    override func draw(_ rect: CGRect) {
        guard let c = UIGraphicsGetCurrentContext() else { return }
        let R = dp(28)
        let r = bounds
        let vien = UIBezierPath(roundedRect: r.insetBy(dx: 0.5, dy: 0.5), cornerRadius: R)
        c.saveGState(); vien.addClip()
        c.drawLinearGradient(Cards.gradient([Cards.mau(realm, 1), Cards.mau(realm, 2)]), start: CGPoint(x: 0, y: r.minY), end: CGPoint(x: 0, y: r.minY + r.height / 0.9),
                             options: [.drawsAfterEndLocation])
        // radial-gradient(ellipse 63% 47% at 50% 8%, --high, transparent 98%)
        c.saveGState()
        c.translateBy(x: r.midX, y: r.minY + r.height * 0.08); c.scaleBy(x: max(1, r.width * 0.63), y: max(1, r.height * 0.47))
        c.drawRadialGradient(Cards.gradient([Cards.mau(realm, 0), Cards.mau(realm, 0).withAlphaComponent(0)], [0, 0.98]),
                             startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 1, options: [])
        c.restoreGState()
        Card.anhTrong(c, r)
        c.restoreGState()
        vien.lineWidth = 1; UIColor(hex: "#B8FFDA8B").setStroke(); vien.stroke()
    }
}

/** Nút phụ (.go.alt) theo chủ đề: accentTop → accentMid → accentBase, viền --light, gờ đáy --ink, bo 18, cao 52. Chữ nil: nút chỉ có hình. */
private final class NutPhu: UIControl {
    private let realm: Int
    private let on: () -> Void
    init(realm: Int, _ t: String?, icon: UIImage?, on: @escaping () -> Void) {
        self.realm = realm; self.on = on
        super.init(frame: .zero)
        isOpaque = false; backgroundColor = .clear; contentMode = .redraw
        layer.shadowColor = UIColor(hex: "#05081c").cgColor; layer.shadowOpacity = 0.33; layer.shadowRadius = 4; layer.shadowOffset = CGSize(width: 0, height: 5)
        let h = UIStackView(); h.axis = .horizontal; h.alignment = .center; h.spacing = dp(6); h.isUserInteractionEnabled = false
        if let im = icon {
            let iv = UIImageView(image: im); iv.contentMode = .scaleAspectFit
            CaiDat.co(iv, dp(t == nil ? 30 : 22), dp(t == nil ? 30 : 22)); h.addArrangedSubview(iv)
        }
        if let t = t {
            let l = Ui.text(17.1, bold: true, color: UIColor(hex: "#FFF8DF"), center: true, t)
            l.numberOfLines = 1; l.adjustsFontSizeToFitWidth = true; l.minimumScaleFactor = 0.6
            Ui.shadow(l, UIColor(hex: "#372457"), dy: dp(1))
            h.addArrangedSubview(l)
            accessibilityLabel = t
        }
        addSubview(h); h.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([h.centerXAnchor.constraint(equalTo: centerXAnchor), h.centerYAnchor.constraint(equalTo: centerYAnchor, constant: -dp(2)),
                                     h.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: dp(10)),
                                     h.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -dp(10)),
                                     heightAnchor.constraint(equalToConstant: dp(52))])
        addTarget(self, action: #selector(bam), for: .touchUpInside)
        isAccessibilityElement = true; accessibilityTraits = .button
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func bam() { on() }
    override var isHighlighted: Bool {
        didSet {
            if isHighlighted == oldValue { return }
            transform = isHighlighted ? CGAffineTransform(translationX: 0, y: 2).scaledBy(x: 0.99, y: 0.99) : .identity
            layer.shadowOpacity = isHighlighted ? 0 : 0.33; setNeedsDisplay()
        }
    }
    override func layoutSubviews() { super.layoutSubviews(); layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: dp(15)).cgPath }
    /** Nút phụ mọi hộp thoại đều tím (theo Home 6 của anh Thiện), không còn đổi theo màu khu. */
    override func draw(_ rect: CGRect) {
        guard let c = UIGraphicsGetCurrentContext() else { return }
        Nut.ve(c, bounds, .tim, nhan: isHighlighted)
    }
}

/** Huy hiệu hai bên tiêu đề thẻ thắng (realmTitle62, viewBox 56×34): lá (vườn), vỏ sò (biển), kẹo, nấm, đá quý (ốc đảo). */
private final class HuyHieu: UIView {
    private struct Net { let d: String; let fill: String?; var stroke: String? = "#ffe6a6"; var sw: CGFloat = 1.7; var m: CGAffineTransform? = nil }
    private static let SPARK = "M48 10Q49 16 55 17Q49 18 48 24Q47 18 41 17Q47 16 48 10"
    private static let ART: [Int: [Net]] = {
        let r4 = CGAffineTransform(translationX: 21, y: 17).rotated(by: -25 * .pi / 180).translatedBy(x: -21, y: -17)
        let t = CaiDat.tron
        return [
            0: [Net(d: "M19 20Q15 9 4 12Q6 22 19 20M25 21Q15 19 14 28Q24 30 25 21", fill: "#4db187"), Net(d: "M19 21Q21 4 36 5Q37 20 19 21", fill: "#89d579"),
                Net(d: "M8 15Q17 23 29 21M18 21L31 10", fill: nil, stroke: "#e5fcaa")],
            2: [Net(d: "M17 27L5 15Q3 10 10 10Q11 4 17 6Q21 1 25 6Q31 4 32 10Q39 10 37 15L25 27Z", fill: "#ffbb8d"),
                Net(d: "M10 11L19 24L17 7M32 11L23 24L25 7M21 7V22", fill: nil, stroke: "#fff3ca"),
                Net(d: t(21, 25, 4, nil), fill: "#c8ffff"), Net(d: t(20, 24, 1.5, nil), fill: "#ffffff", stroke: nil)],
            4: [Net(d: "M12 14L2 9L3 15L1 19L3 25L13 20M30 14L40 9L39 16L41 19L39 25L29 20", fill: "#7ce0ee", m: r4), Net(d: t(21, 17, 11, nil), fill: "#ff7699", m: r4),
                Net(d: "M11 18Q21 19 19 6M32 16Q20 15 23 28", fill: nil, stroke: "#ffefd5", sw: 4, m: r4)],
            6: [Net(d: "M15 27Q18 20 16 15H28Q25 20 29 27Q24 32 15 27", fill: "#eed1a6"),
                Net(d: "M6 18C5 13 14 3 21 3S37 14 36 18Q35 21 27 19Q21 17 14 19Q6 22 6 18Z", fill: "#c583ff"),
                Net(d: t(21, 8, 4, 2.8), fill: "#fff2da", stroke: nil), Net(d: t(13, 14, 2.4, nil), fill: "#fff2da", stroke: nil), Net(d: t(29, 14, 2.4, nil), fill: "#fff2da", stroke: nil)],
            8: [Net(d: "M21 1L26 9L35 17L26 25L21 32L16 25L7 17L16 9Z", fill: "#e99846"), Net(d: "M21 7L29 17L21 27L13 17Z", fill: "#22adab"),
                Net(d: "M21 8L21 17H14Z", fill: "#b6fff0", stroke: nil), Net(d: "M21 26V17H28Z", fill: "#14617c", stroke: nil)],
        ]
    }()
    private let realm: Int, lat: Bool
    init(realm: Int, lat: Bool) {
        self.realm = realm; self.lat = lat
        super.init(frame: .zero)
        isOpaque = false; backgroundColor = .clear; contentMode = .redraw; isUserInteractionEnabled = false
    }
    required init?(coder: NSCoder) { fatalError() }
    override func draw(_ rect: CGRect) {
        guard let c = UIGraphicsGetCurrentContext(), bounds.width > 0 else { return }
        let k = bounds.width / 56
        if lat { c.translateBy(x: bounds.width, y: 0); c.scaleBy(x: -1, y: 1) }
        c.translateBy(x: 0, y: (bounds.height - 34 * k) / 2); c.scaleBy(x: k, y: k)
        c.setLineJoin(.round); c.setLineCap(.round)
        // drop-shadow(0 2px 1px #08042278)
        c.saveGState(); c.translateBy(x: 0, y: 2 * dp(1) / k); ve(c, true); c.restoreGState()
        ve(c, false)
    }
    private func ve(_ c: CGContext, _ bong: Bool) {
        let mauBong = UIColor(hex: "#78080422").cgColor
        func net(_ s: String, _ fill: String?, _ stroke: String?, _ sw: CGFloat, _ m: CGAffineTransform?) {
            var path = CaiDat.duong(s)
            if var t = m, let q = path.copy(using: &t) { path = q }
            if let f = fill { c.addPath(path); c.setFillColor(bong ? mauBong : UIColor(hex: f).cgColor); c.fillPath() }
            if let st = stroke { c.addPath(path); c.setLineWidth(sw); c.setStrokeColor(bong ? mauBong : UIColor(hex: st).cgColor); c.strokePath() }
        }
        net(HuyHieu.SPARK, "#ffdb82", nil, 0, nil)
        for n in HuyHieu.ART[realm] ?? HuyHieu.ART[0]! { net(n.d, n.fill, n.stroke, n.sw, n.m) }
    }
}

/** Hàng 3 sao (stellar62): sao giữa to hơn, cao hơn; cỡ theo bề ngang thẻ và chiều cao màn hình. */
private final class SaoHang: UIView {
    init(n: Int, rongThe: CGFloat, cao H: CGFloat) {
        super.init(frame: .zero)
        clipsToBounds = false
        let nho = min(rongThe * 0.16, H * 0.083, dp(66)), to = min(rongThe * 0.19, H * 0.10, dp(80))
        let gap = (rongThe * 0.02).clamped(dp(5), dp(10))
        let nang = H * 0.011
        let hang = UIView(); hang.clipsToBounds = false
        let W = 2 * nho + to + 3 * gap, Hh = to + nang
        var x = gap / 2, sangThu = 0
        for i in 0..<3 {
            let s = i == 1 ? to : nho
            let on = i < n
            let v = SaoThe(sang: on, idx: on ? sangThu : 0); if on { sangThu += 1 }
            v.frame = CGRect(x: x, y: i == 1 ? Hh - nang - to : Hh - nho, width: s, height: s)
            hang.addSubview(v)
            x += s + gap
        }
        addSubview(hang); hang.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([hang.centerXAnchor.constraint(equalTo: centerXAnchor), hang.topAnchor.constraint(equalTo: topAnchor),
                                     hang.bottomAnchor.constraint(equalTo: bottomAnchor), hang.widthAnchor.constraint(equalToConstant: W),
                                     hang.heightAnchor.constraint(equalToConstant: Hh)])
        isAccessibilityElement = true; accessibilityLabel = "\(min(max(n, 0), 3))/3 ★"
    }
    required init?(coder: NSCoder) { fatalError() }
}

/**
 Một ngôi sao thưởng (litAward / emptyAward, viewBox -3 0 106 105): sáng thì nảy (awardPop8), toả sáng nhịp (awardGlow8)
 và 3 tia lấp lánh (starGlint8). Bỏ vệt sáng quét (sweep8) của bản Android.
 */
private final class SaoThe: UIView {
    private static let SAO = "M44 9 Q50 -2 56 9 L67 30 Q68 32 71 32 L92 35 Q104 37 95 46 L79 62 Q77 64 78 67 L81.5 88 Q83 99 73 94 L53 84 Q50 82.5 47 84 L27 94 Q17 99 18.5 88 L22 67 Q23 64 21 62 L5 46 Q-4 37 8 35 L29 32 Q32 32 33 30Z"
    /** Tia lấp lánh: x, y, cỡ (phần của khung sao), trễ, trễ thêm theo thứ tự sao. */
    private static let TIA: [[CGFloat]] = [[0.11, 0.27, 0.21, 0.32, 0.10], [0.76, 0.06, 0.15, 0.385, 0.115], [0.63, 0.73, 0.17, 0.58, 0.125]]
    private let sang: Bool, idx: Int
    private var daChay = false
    init(sang: Bool, idx: Int) {
        self.sang = sang; self.idx = idx
        super.init(frame: .zero)
        isOpaque = false; backgroundColor = .clear; contentMode = .redraw; isUserInteractionEnabled = false; clipsToBounds = false
    }
    required init?(coder: NSCoder) { fatalError() }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil, sang, !daChay else { return }
        daChay = true
        setNeedsDisplay()
        let calm = UIAccessibility.isReduceMotionEnabled
        // awardGlow8: quầng vàng nhịp 2,85 s
        layer.shadowColor = UIColor(255, 0xB0, 0x38).cgColor; layer.shadowOffset = .zero
        layer.shadowOpacity = 0.18; layer.shadowRadius = dp(3)
        if calm { return }
        let t0 = CACurrentMediaTime()
        let op = CAKeyframeAnimation(keyPath: "shadowOpacity"); op.values = [0.18, 0.66, 0.18]; op.keyTimes = [0, 0.43, 1]
        let rd = CAKeyframeAnimation(keyPath: "shadowRadius"); rd.values = [dp(3), dp(9), dp(3)]; rd.keyTimes = [0, 0.43, 1]
        let g = CAAnimationGroup(); g.animations = [op, rd]; g.duration = 2.85; g.repeatCount = .infinity
        g.beginTime = t0 + 0.55 + 0.135 * Double(idx); g.fillMode = .backwards
        layer.add(g, forKey: "glow")
        // awardPop8 .30s, trễ .15 + .1 × thứ tự
        transform = CGAffineTransform(scaleX: 0.94, y: 0.94)
        UIView.animateKeyframes(withDuration: 0.3, delay: 0.15 + 0.1 * Double(idx), options: [.allowUserInteraction]) {
            UIView.addKeyframe(withRelativeStartTime: 0, relativeDuration: 0.56) {
                self.transform = CGAffineTransform(translationX: 0, y: -dp(2)).scaledBy(x: 1.085, y: 1.085)
            }
            UIView.addKeyframe(withRelativeStartTime: 0.56, relativeDuration: 0.44) { self.transform = .identity }
        }
        tiaLapLanh(t0)
    }

    /** 3 tia lấp lánh (starGlint8, 2,85 s): bật lên, xoay, tắt trong 28% đầu mỗi nhịp. */
    private func tiaLapLanh(_ t0: CFTimeInterval) {
        let w = bounds.width, h = bounds.height
        guard w > 0, h > 0 else { return }
        let k = min(w / 106, h / 105), ox = (w - 106 * k) / 2, oy = (h - 105 * k) / 2
        let sao4 = UIBezierPath()
        let pts: [(CGFloat, CGFloat)] = [(0, -1), (0.26, -0.28), (1, 0), (0.26, 0.28), (0, 1), (-0.26, 0.28), (-1, 0), (-0.26, -0.28)]
        for (j, q) in pts.enumerated() { let pt = CGPoint(x: q.0, y: q.1); if j == 0 { sao4.move(to: pt) } else { sao4.addLine(to: pt) } }
        sao4.close()
        for b in SaoThe.TIA {
            let bw = b[2] * 106 * k
            let cx = ox + (b[0] + b[2] / 2) * 106 * k, cy = oy + (b[1] + b[2] / 2) * 105 * k
            let l = CAShapeLayer()
            let p = UIBezierPath(cgPath: sao4.cgPath); p.apply(CGAffineTransform(scaleX: bw / 2, y: bw / 2))
            l.path = p.cgPath; l.fillColor = UIColor(hex: "#FFFBD3").cgColor
            l.bounds = CGRect(x: -bw / 2, y: -bw / 2, width: bw, height: bw); l.position = CGPoint(x: cx, y: cy)
            l.opacity = 0
            layer.addSublayer(l)
            let kt: [NSNumber] = [0, 0.12, 0.28, 1]
            let op = CAKeyframeAnimation(keyPath: "opacity"); op.values = [0, 1, 0, 0]; op.keyTimes = kt
            let sc = CAKeyframeAnimation(keyPath: "transform.scale"); sc.values = [0.2, 1.18, 0.2, 0.2]; sc.keyTimes = kt
            let rt = CAKeyframeAnimation(keyPath: "transform.rotation.z"); rt.values = [-24, 12, -24, -24].map { $0 * Double.pi / 180 }; rt.keyTimes = kt
            let g = CAAnimationGroup(); g.animations = [op, sc, rt]; g.duration = 2.85; g.repeatCount = .infinity
            g.beginTime = t0 + Double(b[3] + b[4] * CGFloat(idx))
            l.add(g, forKey: "glint")
        }
    }

    override func draw(_ rect: CGRect) {
        guard let c = UIGraphicsGetCurrentContext() else { return }
        let k = min(bounds.width / 106, bounds.height / 105)
        guard k > 0 else { return }
        c.translateBy(x: (bounds.width - 106 * k) / 2, y: (bounds.height - 105 * k) / 2)
        c.scaleBy(x: k, y: k); c.translateBy(x: 3, y: 0)
        let d = dp(1) / k
        let sao = CaiDat.duong(SaoThe.SAO)
        c.setLineJoin(.round); c.setLineCap(.round)
        func lop(_ m: CGAffineTransform?, fill: UIColor?, grad: CGGradient?, stroke: UIColor?, sw: CGFloat) {
            var path = sao
            if var t = m, let q = sao.copy(using: &t) { path = q }
            if let f = fill { c.addPath(path); c.setFillColor(f.cgColor); c.fillPath() }
            if let g = grad {
                c.saveGState(); c.addPath(path); c.clip()
                c.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: 100), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
                c.restoreGState()
            }
            if let s = stroke { c.addPath(path); c.setLineWidth(sw); c.setStrokeColor(s.cgColor); c.strokePath() }
        }
        // drop-shadow(0 3px 1px)
        c.saveGState(); c.translateBy(x: 0, y: (sang ? 3 : 2) * d)
        lop(CGAffineTransform(translationX: 0, y: 4), fill: UIColor(hex: sang ? "#90030A26" : "#70080F28"), grad: nil, stroke: nil, sw: 0)
        c.restoreGState()
        let ngoai = UIColor(hex: sang ? "#773416" : "#101530")
        lop(CGAffineTransform(translationX: 0, y: 4), fill: UIColor(hex: sang ? "#d46a16" : "#192446"), grad: nil, stroke: ngoai, sw: 5)
        lop(nil, fill: UIColor(hex: sang ? "#ffdf70" : "#707daa"), grad: nil, stroke: ngoai, sw: 3.4)
        let am = Cards.gradient(sang ? [UIColor(hex: "#fff58b"), UIColor(hex: "#ffcf37"), UIColor(hex: "#ff9e17")]
                                     : [UIColor(hex: "#3c4a72"), UIColor(hex: "#354167"), UIColor(hex: "#2a3354")], [0, 0.56, 1])
        lop(CGAffineTransform(a: 0.92, b: 0, c: 0, d: 0.92, tx: 4, ty: 5), fill: nil, grad: am, stroke: UIColor(hex: sang ? "#d46a16" : "#192446"), sw: 1.6)
        c.addPath(CaiDat.duong("M12 42L30 39Q36 38 38 33L48 14")); c.setLineWidth(4)
        c.setStrokeColor(UIColor(hex: sang ? "#fffcd0" : "#8593b9").cgColor); c.strokePath()
        if sang {
            c.addPath(CaiDat.duong("M24 86L29 62L31 81L49 74L71 83L74 88L50 77Z")); c.setFillColor(UIColor(0xEF, 0x82, 0x14, 120).cgColor); c.fillPath()
            c.addPath(CaiDat.duong("M61 32Q62 42 71 43Q62 44 61 53Q59 44 51 43Q59 41 61 32")); c.setFillColor(UIColor(hex: "#fffbd1").cgColor); c.fillPath()
        }
    }
}

/** Khung gắn thẻ: chạy `vao` một lần khi lên cửa sổ, `veApp` mỗi khi app quay lại từ nền; giữ `giu` sống cùng thẻ. */
private final class KhungVao: UIView {
    var vao: (() -> Void)?
    var veApp: (() -> Void)? {
        didSet { if veApp != nil { NotificationCenter.default.addObserver(self, selector: #selector(active), name: UIApplication.didBecomeActiveNotification, object: nil) } }
    }
    var giu: AnyObject?
    /** Gọi khi bề rộng thẻ vừa định hoặc đổi. */
    var khiDat: ((CGFloat) -> Void)?
    private var rongCu: CGFloat = 0
    private var daVao = false
    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil && !daVao { daVao = true; vao?() }
    }
    override func layoutSubviews() {
        super.layoutSubviews()
        if bounds.width > 0 && bounds.width != rongCu { rongCu = bounds.width; khiDat?(rongCu) }
    }
    @objc private func active() { if window != nil { veApp?() } }
}

/** Trạng thái thẻ Coming Soon: dòng trạng thái, nút bật thông báo, hình chuông. */
private final class TrangThaiSRM {
    weak var tt: UILabel?
    weak var nut: UIView?
    weak var chuong: ChuongView?
    /** Máy đã cho phép thông báo: bỏ nút, đổi dòng trạng thái (vuaBat: vừa bật xong thì chuông rung). */
    func daCo(_ vuaBat: Bool) {
        nut?.isHidden = true
        if vuaBat { tt?.text = Chu.T("cs_da"); tt?.isHidden = false; chuong?.rung() } else { tt?.isHidden = true }
    }
    func biChan() { tt?.text = Chu.T("cs_chan"); tt?.isHidden = false }
}

/** Nền góc thẻ thua (.goc của bản web): xanh đêm chuyển #30416B → #1C294B, viền vàng #E9B864 1,5, bóng đáy 3 #0B1126, bo 20. */
private func veNenGoc(_ c: CGContext, _ b: CGRect) {
    let r = dp(20), go = dp(3)
    var q = b; q.origin.y += go; q.size.height -= go
    UIColor(hex: "#0B1126").setFill(); UIBezierPath(roundedRect: q, cornerRadius: r).fill()
    q = b; q.size.height -= go
    let p = UIBezierPath(roundedRect: q.insetBy(dx: dp(0.75), dy: dp(0.75)), cornerRadius: r)
    c.saveGState(); p.addClip()
    c.drawLinearGradient(Cards.gradient([UIColor(hex: "#30416B"), UIColor(hex: "#1C294B")]), start: CGPoint(x: 0, y: q.minY), end: CGPoint(x: 0, y: q.maxY), options: [])
    c.restoreGState()
    p.lineWidth = dp(1.5); UIColor(hex: "#E9B864").setStroke(); p.stroke()
}

/** Nút nhà ở góc trái trên của thẻ thua. */
private final class NutGoc: UIControl {
    private let on: () -> Void
    init(icon: UIImage?, on: @escaping () -> Void) {
        self.on = on
        super.init(frame: .zero)
        isOpaque = false; backgroundColor = .clear; contentMode = .redraw
        let iv = UIImageView(image: icon); iv.contentMode = .scaleAspectFit; iv.isUserInteractionEnabled = false
        addSubview(iv); iv.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([iv.centerXAnchor.constraint(equalTo: centerXAnchor), iv.centerYAnchor.constraint(equalTo: centerYAnchor, constant: -dp(1.5)),
                                     iv.widthAnchor.constraint(equalToConstant: dp(22)), iv.heightAnchor.constraint(equalToConstant: dp(22))])
        addTarget(self, action: #selector(bam), for: .touchUpInside)
        isAccessibilityElement = true; accessibilityTraits = .button
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func bam() { on() }
    override var isHighlighted: Bool { didSet { transform = isHighlighted ? CGAffineTransform(translationX: 0, y: dp(2)) : .identity } }
    override func draw(_ rect: CGRect) { if let c = UIGraphicsGetCurrentContext() { veNenGoc(c, bounds) } }
}

/** Ô số hạt sương ở góc phải trên của thẻ thua. */
private final class TuiSuong: UIView {
    init(giot: UIImage?, n: Int, mau: UIColor) {
        super.init(frame: .zero)
        isOpaque = false; backgroundColor = .clear; contentMode = .redraw
        let g = UIImageView(image: giot); g.contentMode = .scaleAspectFit; CaiDat.co(g, dp(20), dp(20))
        let l = Ui.text(16, bold: true, color: mau, "\(n)"); l.numberOfLines = 1
        l.setContentCompressionResistancePriority(.required, for: .horizontal)
        let h = UIStackView(arrangedSubviews: [g, l]); h.axis = .horizontal; h.alignment = .center; h.spacing = dp(4); h.isUserInteractionEnabled = false
        addSubview(h); h.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([h.leadingAnchor.constraint(equalTo: leadingAnchor, constant: dp(10)), h.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -dp(12)),
                                     h.centerYAnchor.constraint(equalTo: centerYAnchor, constant: -dp(1.5))])
        isAccessibilityElement = true
    }
    required init?(coder: NSCoder) { fatalError() }
    override func draw(_ rect: CGRect) { if let c = UIGraphicsGetCurrentContext() { veNenGoc(c, bounds) } }
}

/** Khung vàng chuyển màu (#F6D58A → #C98A3A, bo 18) quanh ảnh bàn chơi trong thẻ hỏi lại. */
private final class KhungAnh: UIView {
    override class var layerClass: AnyClass { CAGradientLayer.self }
    override init(frame: CGRect) {
        super.init(frame: frame)
        guard let g = layer as? CAGradientLayer else { return }
        g.colors = [UIColor(hex: "#F6D58A").cgColor, UIColor(hex: "#C98A3A").cgColor]
        g.startPoint = CGPoint(x: 0, y: 0); g.endPoint = CGPoint(x: 1, y: 1)
        g.cornerRadius = dp(18)
        g.shadowColor = UIColor.black.cgColor; g.shadowOpacity = 0.35; g.shadowRadius = dp(4); g.shadowOffset = CGSize(width: 0, height: dp(2))
    }
    required init?(coder: NSCoder) { fatalError() }
}

/** Gọi lại hiển thị cho CADisplayLink mà không giữ chặt view. */
private final class NhipVe: NSObject {
    weak var v: UIView?
    init(_ v: UIView) { self.v = v }
    @objc func tick() { v?.setNeedsDisplay() }
}

/**
 Hình chuông của thẻ Coming Soon (updateArt 264 × 128): chuông vàng đung đưa tắt dần mỗi 4,8 giây kèm hai gợn sóng,
 hai chú đom đóm (vàng bên trái, xanh dương bên phải, ảnh kit) bay nhấp nhô hai bên, 7 ánh sao lấp lánh. Máy giảm chuyển động thì đứng yên.
 */
private final class ChuongView: UIView {
    private let calm: Bool
    private let t0 = CACurrentMediaTime()
    private var rungTu = CACurrentMediaTime()
    private var link: CADisplayLink?
    private static let THAN = "M13 71 Q26 59 25 43 A25 25 0 0 1 75 43 Q74 59 87 71Z"
    private static let BONG = "M33 44Q34 30 47 26M17 70H72"
    private static let LOE = "M60 39L63 47L70 50L63 53L60 61L57 53L50 50L57 47Z"
    private static let SAO: [[CGFloat]] = [[17, 33, 4], [32, 101, 3], [76, 17, 3], [94, 95, 4], [169, 17, 4], [193, 95, 3], [247, 73, 4]]

    init(kit: Kit, calm: Bool) {
        self.calm = calm
        super.init(frame: .zero)
        isOpaque = false; backgroundColor = .clear; contentMode = .redraw; isUserInteractionEnabled = false
    }
    required init?(coder: NSCoder) { fatalError() }
    func rung() { rungTu = CACurrentMediaTime(); setNeedsDisplay() }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        link?.invalidate(); link = nil
        if window != nil && !calm {
            let l = CADisplayLink(target: NhipVe(self), selector: #selector(NhipVe.tick))
            l.add(to: .main, forMode: .common); link = l
        }
    }
    deinit { link?.invalidate() }

    override func draw(_ rect: CGRect) {
        guard let g = UIGraphicsGetCurrentContext(), bounds.width > 0 else { return }
        let now = CACurrentMediaTime(), t = CGFloat(now - t0)
        let turn = 2 * CGFloat.pi, phase = turn * t / 4.8
        let beat: CGFloat = calm ? 2 : CGFloat((now - rungTu).truncatingRemainder(dividingBy: 4.8))
        let swing = sin(beat * turn * 2.15) * exp(-2.75 * beat)
        let lift: CGFloat = calm ? 0 : 2 * sin(phase * 2)
        let k = min(bounds.width / 264, bounds.height / 128)
        g.translateBy(x: (bounds.width - 264 * k) / 2, y: (bounds.height - 128 * k) / 2); g.scaleBy(x: k, y: k)
        g.setLineCap(.round); g.setLineJoin(.round)
        // quầng cam nhạt sau chuông (radial-gradient ellipse closest-side)
        g.saveGState(); g.translateBy(x: 132, y: 64); g.scaleBy(x: 1, y: 64.0 / 132.0)
        g.drawRadialGradient(Cards.gradient([UIColor(hex: "#3DFDAF42"), UIColor(hex: "#00FDAF42")]), startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 132, options: [])
        g.restoreGState()
        // hai gợn sóng mỗi lần chuông rung
        for delay: CGFloat in [0, 0.32] {
            let f = (beat - delay) / 0.86
            if f <= 0 || f >= 1 { continue }
            let r = 32 + 20 * f, c = CGPoint(x: 132, y: 60 + lift)
            g.setStrokeColor(UIColor(hex: "#ffdf84").withAlphaComponent(0.84 * sin(.pi * f)).cgColor); g.setLineWidth(2.4 - 1.6 * f)
            for a: CGFloat in [0, 180] {
                let s = (a - 22.3) * .pi / 180
                g.addArc(center: c, radius: r, startAngle: s, endAngle: s + 44.7 * .pi / 180, clockwise: false); g.strokePath()
            }
        }
        // hai chú đom đóm hai bên
        for side: CGFloat in [-1, 1] {
            let flight = phase * 2 + side * 1.2
            let dx: CGFloat = calm ? 0 : 3 * sin(phase + side), dy: CGFloat = calm ? 0 : 4.5 * sin(flight)
            g.saveGState()
            g.translateBy(x: 132 + side * 80 + dx, y: (side < 0 ? 60 : 52) + dy)
            g.rotate(by: side * 0.24 + (calm ? 0 : 0.06 * cos(flight))); g.scaleBy(x: 0.68, y: 0.68)
            Dom61.veSan(g, side < 0 ? 3 : 2, phase, side, 4, calm ? 0.55 : 0.56 + 0.35 * sin(phase * 22 + side), net: 0.68 * bounds.width / 264 * Net.sc, calm: calm)
            g.restoreGState()
        }
        // 7 ánh sao
        for (i, s) in ChuongView.SAO.enumerated() {
            let pulse: CGFloat = calm ? 0.8 : 0.5 + 0.5 * sin(phase * CGFloat(3 + i % 2) + CGFloat(i) * 2.4)
            let a = 0.44 + 0.56 * pulse, r = s[2] * (0.55 + 0.65 * pulse)
            sang(g, s[0], s[1], r * 3.4, UIColor(hex: "#ffe492"), 0.45 * a)
            lanh(g, s[0], s[1], r, UIColor(hex: "#ffe492"), a)
        }
        // chuông (svg 100 × 100, rộng 35%, trái 32,5%, trên 11%, quay quanh 50% 15%)
        let bx: CGFloat = 264 * 0.325, by: CGFloat = 128 * 0.11, z: CGFloat = 264 * 0.35 / 100
        sang(g, bx + 50 * z, by + 50 * z + lift, 44, UIColor(hex: "#ffb235"), 0.5)
        g.saveGState()
        g.translateBy(x: bx, y: by + lift); g.scaleBy(x: z, y: z)
        g.translateBy(x: 50, y: 15); g.rotate(by: (5 + 24 * swing) * .pi / 180); g.translateBy(x: -50, y: -15)
        let than = CaiDat.duong(ChuongView.THAN)
        let vanh = CGPath(roundedRect: CGRect(x: 11, y: 66, width: 78, height: 12), cornerWidth: 6, cornerHeight: 6, transform: nil)
        // bóng đổ dưới chuông (drop-shadow 0 3px 2px #170f32)
        g.saveGState(); g.translateBy(x: 0, y: 3); g.setFillColor(UIColor(hex: "#99170F32").cgColor)
        g.addPath(than); g.fillPath(); g.addPath(vanh); g.fillPath(); g.restoreGState()
        let vang = [UIColor(hex: "#e77314"), UIColor(hex: "#ffed88"), UIColor(hex: "#ffbf2d"), UIColor(hex: "#ea6f14")]
        let vangPos: [CGFloat] = [0, 0.32, 0.65, 1]
        let vien = UIColor(hex: "#8b411a").cgColor
        func ve(_ path: CGPath, mau: UIColor?, grad: (CGPoint, CGPoint)?) {
            if let m = mau { g.addPath(path); g.setFillColor(m.cgColor); g.fillPath() }
            if let (a, b) = grad {
                g.saveGState(); g.addPath(path); g.clip()
                g.drawLinearGradient(Cards.gradient(vang, vangPos), start: a, end: b, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
                g.restoreGState()
            }
            g.addPath(path); g.setLineWidth(3); g.setStrokeColor(vien); g.strokePath()
        }
        ve(CGPath(ellipseIn: CGRect(x: 42, y: 7, width: 16, height: 16), transform: nil), mau: UIColor(hex: "#ffd461"), grad: nil)
        ve(CGPath(ellipseIn: CGRect(x: 50 - 11 * swing - 12, y: 65, width: 24, height: 24), transform: nil), mau: UIColor(hex: "#ffaf27"), grad: nil)
        ve(than, mau: nil, grad: (CGPoint(x: 13, y: 18), CGPoint(x: 87, y: 34)))
        ve(vanh, mau: nil, grad: (CGPoint(x: 11, y: 66), CGPoint(x: 89, y: 69.6)))
        g.addPath(CaiDat.duong(ChuongView.BONG)); g.setLineWidth(4); g.setStrokeColor(UIColor(hex: "#fff8bd").cgColor); g.strokePath()
        g.addPath(CaiDat.duong(ChuongView.LOE)); g.setFillColor(UIColor(hex: "#fff8b0").cgColor); g.fillPath()
        g.restoreGState()
    }

    /** Quầng sáng tròn mờ dần (Dom61.shine). */
    private func sang(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ c: UIColor, _ a: CGFloat) {
        let gr = Cards.gradient([c.withAlphaComponent(a), c.withAlphaComponent(0)])
        g.drawRadialGradient(gr, startCenter: CGPoint(x: x, y: y), startRadius: 0, endCenter: CGPoint(x: x, y: y), endRadius: r, options: [])
    }
    /** Ánh sao bốn cánh (Dom61.glint). */
    private func lanh(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ c: UIColor, _ a: CGFloat) {
        let pts: [(CGFloat, CGFloat)] = [(0, -1), (0.22, -0.22), (1, 0), (0.22, 0.22), (0, 1), (-0.22, 0.22), (-1, 0), (-0.22, -0.22)]
        g.beginPath()
        for (j, q) in pts.enumerated() {
            let pt = CGPoint(x: x + q.0 * r, y: y + q.1 * r)
            if j == 0 { g.move(to: pt) } else { g.addLine(to: pt) }
        }
        g.closePath(); g.setFillColor(c.withAlphaComponent(min(1, a)).cgColor); g.fillPath()
    }
}

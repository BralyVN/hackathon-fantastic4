// Khu vườn lớn (chuyển từ ui/GardenScreen.kt của bản Android). Đây là màn chọn màn và phần chơi phụ của game:
//   - Năm khu vườn, mỗi khu 20 màn là một trang riêng (bản 22/12); chọn khu trên thanh thì hai trang trượt ngang. Mỗi màn một đèn đứng trên huy hiệu tròn;
//     thắng thì đèn sáng, góc vườn quanh đó hiện ra như ban ngày; trọn 5 màn một góc thì cả góc sáng.
//   - Hạt sương: bộ đếm góc trên, giọt sương bay về khi vừa thắng; chạm bộ đếm xem cách kiếm và tiêu.
//   - Trang trí: chạm ô đất → chọn món → mua / đặt / chuyển / cất. Ô chưa mở báo cần thắng thêm bao nhiêu màn.
//   - Lần đầu ra vườn (sau màn 5): chúc mừng → năm đèn lần lượt sáng, hạt sương bay về bộ đếm → quà tặng → bàn tay chỉ cách đặt món.
// Phần vẽ nằm ở GardenView.swift, ảnh ở GardenArt.swift. Lớp hiệu ứng LOP của vườn (LopVuon.kt của bản Android) dùng lớp Metal
// của bàn chơi (Lop, phần extension cuối Lop.swift). Bản iOS chưa có phần đo (track/Do).
import UIKit

final class GardenScreen: UIView, UIScrollViewDelegate {
    /** Nguồn mở vườn lần tới (bộ điều khiển đặt trước khi mở). */
    static var nguon = "back_button"
    /** F54: thẻ thắng vừa mời ra vườn trang trí góc keo[0] của khu keo[1]. */
    static var keo: [Int]?

    // ---------- dữ liệu chung ----------
    let app: AppHost
    private let moCaiDat: () -> Void
    let art: GardenArt
    var pr: Progress { app.progress }
    let VM = 20
    let VSO: Int
    /** Năm màn dạy luật đầu tiên. */
    private let DAY = 5
    /** Món tặng lần đầu: rẻ nhất cửa hàng. */
    private let QUA: String = Progress.DO.min(by: { $0.gia < $1.gia })?.k ?? "chau"
    private var daDong = false
    private func hen(_ s: Double, _ f: @escaping () -> Void) { after(s) { [weak self] in if let self = self, !self.daDong { f() } } }

    // ---------- trạng thái (GardenKhu đọc để vẽ) ----------
    private(set) var vp = 0
    private(set) var time: CGFloat = 0
    private var dongHo: CGFloat = 0
    /** Đèn đang diễn cảnh sáng lên. t: đồng hồ, s: độ sáng, goc: vùng vừa sáng trọn, o: ô đất vừa mở, n: hạt sương mang theo. */
    final class DenAnim {
        let i: Int; var t: CGFloat; var s: CGFloat; let moi: Bool; let hoa: Bool; let goc: Int; let th: Reward?; let o: Int; let n: Int
        /** Số sao trước lần thắng này (sao mới nảy lần lượt từ đây). */
        var old: Int
        init(i: Int, t: CGFloat, s: CGFloat, moi: Bool, hoa: Bool, goc: Int = -1, th: Reward? = nil, o: Int = -1, n: Int = 0, old: Int = 0) {
            self.i = i; self.t = t; self.s = s; self.moi = moi; self.hoa = hoa; self.goc = goc; self.th = th; self.o = o; self.n = n; self.old = old
        }
    }
    /** Lúc đèn bật trong cảnh thắng (gardenIgnition của web 21/12). */
    static let MOI_LUA: CGFloat = 0.86
    /** Chơi lại một màn đã thắng (gardenReplay của web): chỉ diễn phần nhìn (loé, sao nảy, tia sao), không giữ điều khiển vườn; hết sau 2 giây. */
    private var vR: DenAnim?
    /** Hoạt cảnh lần đầu ra vườn. g: lúc cả góc vườn sáng (-1 là chưa), den: số hạt đã bay về, du: phần hạt bay về cùng lúc góc vườn sáng. */
    final class Gt { var t: CGFloat = 0; var g: CGFloat = -1; var den = 0; var du: Int; var buoc = 0; init(du: Int) { self.du = du } }
    private(set) var vA: DenAnim?
    private(set) var vD = [Int: DenAnim]()
    private(set) var vGT: Gt?
    private var vHD: String?
    private var oHD = -1
    private(set) var dangSua = false
    private(set) var oChon = -1
    private(set) var xemDo = ""
    /** Ô vừa mua món (món hiện sau khi giọt sương bay tới): giá trị < 0 là chưa hiện. */
    var vNo = [Int: CGFloat]()
    private var sHien = 0

    // ---------- bố cục trang ----------
    /** vu: điểm một ô vườn; vox, voy: gốc bản đồ trong trang; vH: chiều cao trang (từ mép trên màn hình tới dưới hàng nút). */
    private(set) var khungNen = GardenArt.Khung()
    var vu: CGFloat { max(1, khungNen.vu) }
    var vox: CGFloat { khungNen.vox }
    var voy: CGFloat { khungNen.voy }
    var vH: CGFloat { khungNen.vH }
    /** Phần thêm ở đáy để cuộn được lên trên bảng trang trí. */
    private var duoi: CGFloat = 0
    private var coCu = CGSize.zero
    /** Đã đặt vị trí cuộn ban đầu chưa / đang dựng lại dải: lúc đó cuộn không được đổi khu động. */
    private var xepXong = false
    private var dangXep = false
    private var choCuon: (() -> Void)?

    // ---------- tiện ích theo bản web ----------
    func manV(_ p: Int) -> [Int] { Array((p * VM)..<min(app.levels.count, p * VM + VM)) }
    func soXongV(_ p: Int) -> Int { manV(p).filter { pr.stars($0) > 0 }.count }
    func soXongV() -> Int { soXongV(vp) }
    private func soXong() -> Int { pr.soThang() }
    /** Màn đang tới lượt: màn đầu tiên chưa thắng, -1 nếu đã thắng hết. */
    func toi() -> Int { for i in app.levels.indices where pr.stars(i) <= 0 { return i }; return -1 }
    private func choi(_ i: Int) -> Bool { pr.stars(i) > 0 || i == toi() }
    private func moKhu(_ p: Int) -> Bool { let t = toi(); return p == 0 || soXongV(p) > 0 || t >= p * VM || t < 0 }
    /** Chân đèn của màn i: tâm huy hiệu ở trên điểm này nửa ô, ô số ở dưới. */
    func choDen(_ i: Int) -> CGPoint { let c = art.V.choJ(i % VM); return CGPoint(x: c.x, y: c.y - 0.67) }
    func denMo(_ i: Int) -> DenAnim? { if let a = vA, a.i == i { return a }; return vD[i] }
    func saoHien(_ i: Int) -> Int { (vD[i]?.t ?? 1) < 0.86 ? 0 : pr.stars(i) }
    /** Đèn màn i đang là màn tới lượt (vòng nhấp nháy). */
    func laToi(_ i: Int) -> Bool { i == toi() && denMo(i) == nil && vGT == nil }
    /** Ô số màn i tô vàng như nút Chơi. */
    func laSo(_ i: Int) -> Bool { i == toi() && vGT == nil }
    /** Góc (vùng) k sáng trọn chưa, 0..1; góc vừa xong thì sáng dần sau khi đèn cuối đã bật. */
    func trongGoc(_ k: Int) -> CGFloat {
        if let G = vGT, k == 0 { return G.g < 0 ? 0 : min(1, G.t - G.g) }
        for i in (k * 5)..<(k * 5 + 5) where i >= app.levels.count || pr.stars(i) <= 0 { return 0 }
        if let a = vA, a.i / 5 == k, a.moi { return ((a.t - 1.5) / 1).clamped(0, 1) }
        return 1
    }
    private func goc(_ k: Int) -> String { Chu.at("goc", k % 4) }
    private func oKhu() -> [Int] { Array((vp * 12)..<(vp * 12 + 12)) }
    private func U(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + CGFloat.random(in: 0...1) * (b - a) }
    private func sfx(_ k: String, x: CGFloat? = nil, r: Float = 1, g: Float = 1) {
        app.sfx.play(k, pan: x.map { Float(($0 / art.V.w * 2 - 1) * 0.7) } ?? 0, rate: r, vol: 0.9 * g)
    }

    // ---------- giao diện ----------
    private let cuonV = UIScrollView()
    /** Lớp hiệu ứng LOP chồng lên khu vườn đang mở (chào khu, góc sáng trọn, cả khu sáng trọn, hạt nền, quầng đèn đã sáng). */
    private let lopV = Lop()
    private let daiV = UIView()
    private(set) var khus = [GardenKhu]()
    private let giotL = CALayer()
    private let tayV = UIImageView()
    // hàng trên
    private let vtop = GardenXuyen()
    private let vsuong = UIControl()
    private let vsuongNen = UIImageView()
    private let vsGiot = UIImageView()
    private let vs = Ui.text(17, bold: true, color: UIColor(rgb: 0xFFF3D2))
    /** Nút "?" và Cài đặt cùng kiểu phím trong màn chơi. */
    private var vluat: Phim!
    private let vluatCham = UIView()
    private var vcaiDat: Phim!
    // bộ đếm sương lớn giữa màn lúc lần đầu ra vườn (#vgt của web)
    private let vgt = UIView()
    private let vgtGiot = UIImageView()
    private let vgtSo = UILabel()
    private let vgtChu = UILabel()
    private var calmG: Bool { UIAccessibility.isReduceMotionEnabled }
    // năm khu vườn
    private let vkhu = UIView()
    private let vkhuNen = CAGradientLayer()
    /** Lớp phủ sau hàng trên và thanh khu (22/12): xanh đêm mờ dần, không còn đường cắt ngang bản đồ. */
    private let vdau = UIView()
    private let vdauDoc = CAGradientLayer()
    private let vdauMat = CAGradientLayer()
    private var khuNut = [GardenKhuNut]()
    private var khuAnGT = false
    // câu báo ngắn
    private let vbao = UIView()
    private let vbaoChu = Ui.text(15, bold: true, color: UIColor(rgb: 0xFBEFD2), center: true)
    private var baoLan = 0
    // hàng dưới: Trang trí · Chơi
    private let vbot = GardenXuyen()
    private let vbotNen = CAGradientLayer()
    private let vtrangKhung = UIView()
    private var vtrang: GardenGoBtn!
    private let vtrangCham = UIView()
    private var vchoi: GardenGoBtn!
    private var vchoiI = 0
    // bảng trang trí
    private let vsua = UIView()
    private let vsuaNen = GardenBang()
    private let sten = Ui.text(18, bold: true, color: UIColor(rgb: 0xFFF2C9))
    private let sdem = Ui.text(13.5, bold: true, color: UIColor(rgb: 0xD4E5FF))
    private let sduong = UIView()
    private let ssGiot = UIImageView()
    private let ssuong = Ui.text(17, bold: true, color: UIColor(rgb: 0xFFF2D2))
    private let sxong = UIControl()
    private let sxongNen = NutNen(.tim)
    private let sxongChu = Ui.text(16, bold: true, color: UIColor(rgb: 0xFFF8DF), center: true)
    private let sdsCuon = GardenCuonNgang()
    private var sds = [GardenTheMon]()
    private var sdat: GardenGoBtn!

    init(app: AppHost, thap: WinInfo?, moCaiDat: @escaping () -> Void) {
        self.app = app
        self.moCaiDat = moCaiDat
        art = GardenArt.lay(app.kit, app.levels)
        VSO = max(1, (app.levels.count + 19) / 20)
        super.init(frame: .zero)
        backgroundColor = UIColor(11, 20, 32)
        accessibilityLabel = Chu.T("a_vuon")
        dungGiaoDien()
        ghiS(pr.suong)
        batDau(thap)
    }
    required init?(coder: NSCoder) { fatalError() }

    // ---------- dựng giao diện ----------
    private func dungGiaoDien() {
        cuonV.delegate = self
        cuonV.contentInsetAdjustmentBehavior = .never
        cuonV.showsVerticalScrollIndicator = false
        cuonV.showsHorizontalScrollIndicator = false
        cuonV.alwaysBounceVertical = true
        cuonV.decelerationRate = .normal
        cuonV.backgroundColor = .clear
        addSubview(cuonV)
        if let l = lopV { l.view.layer.zPosition = 1; addSubview(l.view) }
        cuonV.addSubview(daiV)
        daiV.isUserInteractionEnabled = false
        for p in 0..<VSO { let k = GardenKhu(self, p); khus.append(k); daiV.addSubview(k) }
        cuonV.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(chamVuon(_:))))

        // lớp phủ đầu trang: #09132b (.79) → #0d1933 (.66) → #0b1730 (.41) → trong, nửa dưới tan dần theo mặt nạ
        vdauDoc.colors = ["#09132bc9", "#0d1933a8", "#0b173069", "#0b173000"].map { DuongTG.hx($0) }; vdauDoc.locations = [0, 0.4, 0.66, 1]
        vdauMat.colors = [UIColor.black.cgColor, UIColor.black.cgColor, UIColor.clear.cgColor]; vdauMat.locations = [0, 0.5, 1]
        vdauDoc.mask = vdauMat
        vdau.layer.addSublayer(vdauDoc)
        vdau.isUserInteractionEnabled = false
        vdau.layer.zPosition = 1.5   // trên lớp LOP (1), dưới hàng trên và thanh khu (2)
        addSubview(vdau)

        // hàng trên: hạt sương bên trái, luật chơi và cài đặt bên phải
        vtop.isUserInteractionEnabled = true
        addSubview(vtop)
        vtop.layer.zPosition = 2
        vsuongNen.image = art.cat9("nvien", 64, 22)
        vsuong.addSubview(vsuongNen)
        vsGiot.image = art.giot; vsGiot.contentMode = .scaleAspectFit
        vsuong.addSubview(vsGiot); vsuong.addSubview(vs)
        // số hạt sương luôn một dòng (0..9999), khung bộ đếm co giãn theo chữ
        for l in [vs, ssuong] { l.numberOfLines = 1; l.lineBreakMode = .byClipping }
        for v in [vsuongNen, vsGiot, vs] as [UIView] { v.isUserInteractionEnabled = false }
        vsuong.isAccessibilityElement = true; vsuong.accessibilityTraits = .button
        vsuong.addTarget(self, action: #selector(bamSuong), for: .touchUpInside)
        vtop.addSubview(vsuong)
        vluat = Phim("xhelp", desc: Chu.T("a_luat")) { [weak self] in self?.bamLuat() }
        vcaiDat = Phim("xhelp", desc: Chu.T("a_cd")) { [weak self] in self?.bamCaiDat() }
        vcaiDat.ico.image = GardenBanhRang.anhPhim
        vluatCham.backgroundColor = UIColor(hex: "#FF5F6B"); vluatCham.layer.borderWidth = dp(2); vluatCham.layer.borderColor = UIColor(hex: "#1B2447").cgColor
        vluatCham.layer.cornerRadius = dp(6.5); vluatCham.isUserInteractionEnabled = false
        vluat.addSubview(vluatCham)
        vtop.addSubview(vluat); vtop.addSubview(vcaiDat)
        vgt.backgroundColor = UIColor(12, 18, 44, 230); vgt.layer.cornerRadius = dp(44); vgt.isUserInteractionEnabled = false; vgt.isHidden = true
        vgt.layer.zPosition = 13
        vgtGiot.image = art.giot; vgtGiot.contentMode = .scaleAspectFit
        vgtGiot.layer.shadowColor = UIColor(127, 208, 255).cgColor; vgtGiot.layer.shadowOpacity = 0.9; vgtGiot.layer.shadowRadius = dp(6); vgtGiot.layer.shadowOffset = .zero
        vgtGiot.layer.shouldRasterize = true; vgtGiot.layer.rasterizationScale = UIScreen.main.scale
        vgtSo.font = UIFont.monospacedDigitSystemFont(ofSize: dp(46), weight: .black); vgtSo.textColor = UIColor(rgb: 0xFFF3D2); vgtSo.text = "0"
        vgtChu.font = UIFont.systemFont(ofSize: dp(15), weight: .heavy); vgtChu.textColor = UIColor(rgb: 0xBFD9FF); vgtChu.text = Chu.T("hat")
        for v in [vgtGiot, vgtSo, vgtChu] as [UIView] { vgt.addSubview(v) }
        vgtNo(false)
        addSubview(vgt)

        // năm khu vườn: luôn hiện giữa, ngay dưới thanh trên
        // 21/12: thanh tách khỏi bản đồ: nền xanh đêm đổ dọc, viền 1 dp #d29a52, bóng 0 3 6
        vkhuNen.colors = ["#27375bfa", "#141f40fa", "#101632fa"].map { DuongTG.hx($0) }; vkhuNen.locations = [0, 0.58, 1]
        vkhu.layer.addSublayer(vkhuNen)
        vkhu.layer.borderWidth = dp(1); vkhu.layer.borderColor = UIColor(hex: "#d29a52").cgColor
        vkhu.layer.shadowColor = UIColor(hex: "#04091c").cgColor; vkhu.layer.shadowOpacity = 0.44; vkhu.layer.shadowRadius = dp(3); vkhu.layer.shadowOffset = CGSize(width: 0, height: dp(3))
        for p in 0..<VSO {
            let b = GardenKhuNut(anh: app.kit.img("tg\(p * 2 % 10)"), khoa: app.kit.img("ikhoa"))
            b.addTarget(self, action: #selector(bamKhu(_:)), for: .touchUpInside)
            b.tag = p; b.saoMo = art.loe("#fff2ad")
            vkhu.addSubview(b); khuNut.append(b)
        }
        addSubview(vkhu)
        vkhu.layer.zPosition = 2

        // câu báo ngắn
        vbao.backgroundColor = UIColor(14, 21, 48, 240)
        vbao.layer.cornerRadius = dp(18)
        vbao.alpha = 0; vbao.isUserInteractionEnabled = false; vbao.layer.zPosition = 2
        vbaoChu.numberOfLines = 0
        vbao.addSubview(vbaoChu)
        addSubview(vbao)

        // hàng dưới
        vbotNen.colors = [UIColor(8, 12, 30, 0).cgColor, UIColor(8, 12, 30, 200).cgColor, UIColor(8, 12, 30, 224).cgColor]
        vbot.layer.addSublayer(vbotNen)
        addSubview(vbot)
        vtrang = GardenGoBtn(art) { [weak self] in _ = self?.moTrang() }
        vtrang.kieu(1, nil)
        vtrang.chu.font = Ui.font(16)
        vtrangKhung.addSubview(vtrang)
        vtrangCham.backgroundColor = UIColor(rgb: 0xFF6253)
        vtrangCham.layer.borderWidth = dp(3); vtrangCham.layer.borderColor = UIColor(rgb: 0x0E1530).cgColor
        vtrangCham.layer.cornerRadius = dp(8); vtrangCham.isUserInteractionEnabled = false
        vtrangKhung.addSubview(vtrangCham)
        vbot.addSubview(vtrangKhung)
        vchoi = GardenGoBtn(art) { [weak self] in self?.bamChoi() }
        vbot.addSubview(vchoi)

        // bảng trang trí (xanh đêm viền vàng, sát đáy)
        vsua.addSubview(vsuaNen)
        vsua.isHidden = true
        sten.numberOfLines = 1; sten.adjustsFontSizeToFitWidth = true; sten.minimumScaleFactor = 0.7
        sdem.numberOfLines = 1
        vsua.addSubview(sten); vsua.addSubview(sdem)
        sduong.backgroundColor = UIColor(rgb: 0x0B1939); sduong.layer.cornerRadius = dp(16); sduong.layer.borderWidth = 1; sduong.layer.borderColor = UIColor(rgb: 0x64749D).cgColor
        ssGiot.image = art.giot; ssGiot.contentMode = .scaleAspectFit
        sduong.addSubview(ssGiot); sduong.addSubview(ssuong)
        vsua.addSubview(sduong)
        sxongChu.numberOfLines = 1; sxongChu.isUserInteractionEnabled = false
        sxong.addSubview(sxongNen); sxong.addSubview(sxongChu)
        sxong.addTarget(self, action: #selector(bamXong), for: .touchUpInside)
        vsua.addSubview(sxong)
        sdsCuon.showsHorizontalScrollIndicator = false; sdsCuon.showsVerticalScrollIndicator = false
        sdsCuon.alwaysBounceHorizontal = true; sdsCuon.clipsToBounds = true
        vsua.addSubview(sdsCuon)
        sdat = GardenGoBtn(art) { [weak self] in self?.bamDat() }
        vsua.addSubview(sdat)
        addSubview(vsua)

        // giọt sương bay và bàn tay chỉ nằm trên cùng
        layer.addSublayer(giotL)
        giotL.zPosition = 10
        tayV.image = app.kit.img("tay0"); tayV.isHidden = true; tayV.isUserInteractionEnabled = false
        tayV.layer.zPosition = 11
        addSubview(tayV)
        datChu()
    }

    /** Ghi lại mọi chữ cố định (gọi lại khi đổi ngôn ngữ). */
    private func datChu() {
        accessibilityLabel = Chu.T("a_vuon")
        vsuong.accessibilityLabel = Chu.T("hat")
        vcaiDat.accessibilityLabel = Chu.T("a_cd"); vluat.accessibilityLabel = Chu.T("a_luat")
        vtrang.chu.text = Chu.T("trangtri")
        vtrang.accessibilityLabel = vtrang.chu.text
    }

    // ---------- bố cục ----------
    /** Đặt cỡ và tâm (không đụng transform đang chạy hoạt cảnh). */
    private func dat(_ v: UIView, _ r: CGRect) { v.bounds = CGRect(origin: .zero, size: r.size); v.center = CGPoint(x: r.midX, y: r.midY) }

    override func layoutSubviews() {
        super.layoutSubviews()
        let W = bounds.width, H = bounds.height
        guard W > 10, H > 10 else { return }
        if bounds.size != coCu { coCu = bounds.size; ketTruot() }
        lopV?.view.frame = bounds
        let sa = safeAreaInsets
        CATransaction.begin(); CATransaction.setDisableActions(true)
        giotL.frame = bounds
        // hàng trên
        vtop.frame = CGRect(x: 0, y: 0, width: W, height: sa.top + dp(76))
        CATransaction.commit()
        let y0 = sa.top + dp(12)
        let vsw = ceil(vs.sizeThatFits(CGSize(width: CGFloat.greatestFiniteMagnitude, height: dp(44))).width)
        let sw = dp(15) + dp(22) + dp(6) + vsw + dp(15)
        vsuong.frame = CGRect(x: dp(16) + sa.left, y: y0, width: max(dp(70), sw), height: dp(44))
        vsuongNen.frame = vsuong.bounds
        dat(vsGiot, CGRect(x: dp(15), y: dp(10), width: dp(22), height: dp(24)))
        vs.frame = CGRect(x: dp(15 + 22 + 6), y: 0, width: vsw, height: dp(44))
        // phím 48 điểm như hàng trên của màn chơi: Cài đặt sát phải, "?" kế bên
        vcaiDat.frame = CGRect(x: W - sa.right - px(10) - px(48), y: y0 + dp(22) - px(24), width: px(48), height: px(48))
        vluat.frame = vcaiDat.frame.offsetBy(dx: -px(48), dy: 0)
        let mk = vluat.matKhung
        vluatCham.frame = CGRect(x: mk.maxX - dp(9), y: mk.minY - dp(4), width: dp(13), height: dp(13))
        // bộ đếm lớn: giọt 62, cách 14, số 46 (rộng ít nhất 1,4 chữ) trên dòng chữ nhỏ; đệm 12 · 30 · 12 · 22, giữa ngang, cách trên 15%
        do {
            let so = vgtSo.sizeThatFits(CGSize(width: 999, height: 999)), chu = vgtChu.sizeThatFits(CGSize(width: 999, height: 999))
            let cw = max(so.width, dp(46) * 0.84, chu.width), ch = so.height + dp(3) + chu.height
            let w = dp(22) + dp(62) + dp(14) + cw + dp(30), h = dp(24) + max(dp(62), ch)
            vgt.bounds = CGRect(x: 0, y: 0, width: w, height: h)
            vgt.center = CGPoint(x: W / 2, y: sa.top + bounds.height * 0.15 + h / 2)
            vgt.layer.shadowPath = UIBezierPath(roundedRect: vgt.bounds, cornerRadius: dp(44)).cgPath
            vgtGiot.frame = CGRect(x: dp(22), y: (h - dp(62)) / 2, width: dp(62), height: dp(62))
            let x = dp(22) + dp(62) + dp(14), y = (h - ch) / 2
            vgtSo.frame = CGRect(x: x, y: y, width: cw, height: so.height)
            vgtChu.frame = CGRect(x: x, y: y + so.height + dp(3), width: cw, height: chu.height)
        }
        // năm khu vườn
        // 21/12: rộng min(304, W - 16), nút clamp(44, 14,2% W, 48) dàn đều hai đầu, đệm 5 · 9 · 6, bo 40
        let nw = GardenScreen.coNut(W)
        let kw = max(min(dp(304), W - dp(16)), dp(18) + CGFloat(VSO) * nw + CGFloat(VSO - 1) * dp(4)), kh = dp(5) + nw + dp(6)
        vkhu.frame = CGRect(x: (W - kw) / 2, y: sa.top + dp(61), width: kw, height: kh)
        vkhu.layer.cornerRadius = min(dp(40), kh / 2)
        vkhu.layer.shadowPath = UIBezierPath(roundedRect: vkhu.bounds, cornerRadius: min(dp(40), kh / 2)).cgPath
        CATransaction.begin(); CATransaction.setDisableActions(true)
        vkhuNen.frame = vkhu.bounds; vkhuNen.cornerRadius = vkhu.layer.cornerRadius
        CATransaction.commit()
        let gap = VSO > 1 ? (kw - dp(18) - CGFloat(VSO) * nw) / CGFloat(VSO - 1) : 0
        for (p, b) in khuNut.enumerated() { dat(b, CGRect(x: dp(9) + CGFloat(p) * (nw + gap), y: dp(5), width: nw, height: nw)) }
        // lớp phủ đầu trang cao tới mapHead
        vdau.frame = CGRect(x: 0, y: 0, width: W, height: mapHead())
        CATransaction.begin(); CATransaction.setDisableActions(true)
        vdauDoc.frame = vdau.bounds; vdauMat.frame = vdau.bounds
        CATransaction.commit()
        // câu báo
        let bw = min(W - dp(28), dp(360))
        let ts = vbaoChu.sizeThatFits(CGSize(width: bw - dp(32), height: .greatestFiniteMagnitude))
        let bwh = CGSize(width: min(bw, ts.width + dp(32)), height: ts.height + dp(18))
        dat(vbao, CGRect(x: (W - bwh.width) / 2, y: vGT != nil && !vgt.isHidden ? vgt.center.y + vgt.bounds.height / 2 + dp(10) : vkhu.frame.maxY + dp(6), width: bwh.width, height: bwh.height))
        vbaoChu.frame = CGRect(x: dp(16), y: dp(9), width: bwh.width - dp(32), height: ts.height)
        // hàng dưới (22/12): hai nút cao 50 bo 15, rộng 1 : 1,35, cách 13, lề 16
        let bh = dp(34) + dp(50) + GardenScreen.leDuoi(sa.bottom)
        vbot.frame = CGRect(x: 0, y: H - bh, width: W, height: bh)
        CATransaction.begin(); CATransaction.setDisableActions(true); vbotNen.frame = vbot.bounds; CATransaction.commit()
        let rong = min(W - sa.left - sa.right - dp(32), dp(520)), x0 = (W - rong) / 2
        if !vtrangKhung.isHidden {
            let tw = (rong - dp(13)) / 2.35
            dat(vtrangKhung, CGRect(x: x0, y: dp(34), width: tw, height: dp(50)))
            vtrang.frame = vtrangKhung.bounds
            vtrangCham.frame = CGRect(x: tw - dp(11), y: -dp(5), width: dp(16), height: dp(16))
            dat(vchoi, CGRect(x: x0 + tw + dp(13), y: dp(34), width: rong - tw - dp(13), height: dp(50)))
        } else { dat(vchoi, CGRect(x: x0, y: dp(34), width: rong, height: dp(50))) }
        let k = GardenScreen.tinhKhung(bounds.size, sa, art.V)
        if k != khungNen { khungNen = k; xepVuon() }
        xepSua()
    }

    /** Cỡ nút khu trên thanh. */
    static func coNut(_ W: CGFloat) -> CGFloat { min(dp(48), max(dp(44), W * 0.142)) }
    /** Khoảng dưới hàng nút: 21, máy có vạch Home thì sát trên vạch. */
    static func leDuoi(_ sa: CGFloat) -> CGFloat { max(dp(21), sa + dp(6)) }
    /** Số đo trang vườn (vuLayout 22/12): thấy trọn nhiều hàng 5 đèn nhất có thể mà một ô không nhỏ hơn max(29, W / 12). */
    static func tinhKhung(_ co: CGSize, _ sa: UIEdgeInsets, _ V: GardenData) -> GardenArt.Khung {
        let W = co.width, H = co.height
        let voy = sa.top + dp(61) + dp(5) + coNut(W) + dp(6) + dp(8), foot = dp(50) + leDuoi(sa.bottom) + dp(10)
        let cho = H - voy - foot - dp(28), lon = max(W / 9.1, H / V.h), nho = max(dp(29), W / 12), day = V.choJ(0).y + 0.14
        var vu = lon
        for h in stride(from: 4, through: 1, by: -1) {
            let fit = cho / (day - (V.choJ(h * 5 - 1).y - 2.15))
            if fit >= nho || h == 1 { vu = min(lon, max(nho, fit)); break }
        }
        let vH = max(H, voy + day * vu + dp(28) + foot)
        return GardenArt.Khung(W: W, vu: vu, vox: (W - 10 * vu) / 2, voy: voy, vH: vH, foot: foot, sc: Net.sc)
    }

    /** Dựng lại trang vườn theo cỡ màn hình. */
    private func xepVuon() {
        ketTruot()
        cuonV.frame = bounds
        daiV.frame = CGRect(x: 0, y: 0, width: khungNen.W, height: vH)
        cuonV.contentSize = daiV.bounds.size
        dangXep = true
        for k in khus { k.boXep() }
        hienKhu()
        apGioiHan()
        if let c = choCuon { choCuon = nil; c() }
        dangXep = false
        xepXong = true
    }
    /** Chỉ hiện khu vp (dựng khi mở lần đầu ở cỡ màn này); nền khu kề dựng sẵn ở luồng phụ để lướt sang là có. */
    private func hienKhu(giu: Int? = nil) {
        guard khungNen.W > 0 else { return }
        khus[vp].xepNeuCan()
        khus[vp].cheDoSua(dangSua, animated: false)
        for k in khus {
            k.isHidden = k.p != vp && k.p != giu
            if k.isHidden { k.thaNen() }
        }
        let ke = [vp + 1, vp - 1].filter { $0 >= 0 && $0 < VSO }
        art.giuNen(Set(ke + [vp] + (giu.map { [$0] } ?? [])))
        for q in ke { art.nap(q, khungNen) { _, _ in } }
    }

    /** Bảng trang trí: xếp các phần theo trạng thái, trả về chiều cao. */
    @discardableResult
    private func xepSua() -> CGFloat {
        let W = bounds.width, H = bounds.height, sa = safeAreaInsets
        guard W > 10 else { return dp(90) }
        let pad = dp(20)
        var y = dp(16)
        // nút Xong / Quay lại
        let xw = ceil(sxongChu.sizeThatFits(CGSize(width: CGFloat.greatestFiniteMagnitude, height: dp(44))).width) + dp(28)
        sxong.frame = CGRect(x: W - pad - xw, y: y, width: xw, height: dp(46))
        sxongNen.frame = sxong.bounds
        sxongChu.frame = CGRect(x: dp(14), y: 0, width: xw - dp(28), height: dp(43))
        let ssw = ceil(ssuong.sizeThatFits(CGSize(width: CGFloat.greatestFiniteMagnitude, height: dp(40))).width)
        let dw = dp(8) + dp(22) + dp(4) + ssw + dp(12)
        let dx = (sxong.isHidden ? W - pad : sxong.frame.minX - dp(10)) - dw
        sduong.frame = CGRect(x: dx, y: y + dp(3), width: dw, height: dp(40))
        dat(ssGiot, CGRect(x: dp(8), y: dp(9), width: dp(22), height: dp(22)))
        ssuong.frame = CGRect(x: dp(34), y: 0, width: ssw, height: dp(40))
        let tw = max(dp(40), dx - dp(10) - pad)
        sten.frame = CGRect(x: pad, y: y + dp(1), width: tw, height: dp(24))
        sdem.frame = CGRect(x: pad, y: y + dp(25), width: tw, height: dp(18))
        y += dp(46)
        if !sdsCuon.isHidden {
            y += dp(12)
            sdsCuon.frame = CGRect(x: pad - dp(2), y: y, width: W - 2 * pad + dp(4), height: dp(150))
            var x = dp(2)
            for v in sds { v.frame = CGRect(x: x, y: dp(3), width: dp(104), height: dp(144)); x += dp(112) }
            sdsCuon.contentSize = CGSize(width: x, height: dp(150))
            y += dp(150)
        }
        if !sdat.isHidden {
            y += dp(10)
            sdat.frame = CGRect(x: pad, y: y, width: W - 2 * pad, height: dp(52))
            y += dp(52)
        }
        y += dp(14) + sa.bottom
        vsua.frame = CGRect(x: 0, y: H - y, width: W, height: y)
        vsuaNen.frame = CGRect(x: 0, y: 0, width: W, height: y)
        return y
    }

    // ---------- cuộn ----------
    private var cuon: CGFloat { cuonV.contentOffset.y }
    /** Giới hạn cuộn: trong trang của khu đang mở. */
    private func lo() -> CGFloat { 0 }
    private func hi() -> CGFloat { max(0, vH + duoi - bounds.height) }
    /** Đặt giới hạn cuộn bằng contentInset (âm thì thu hẹp vùng cuộn). */
    private func apGioiHan() {
        guard khungNen.W > 0 else { return }
        let a = lo(), b = hi()
        cuonV.contentInset = UIEdgeInsets(top: -a, left: 0, bottom: b + bounds.height - cuonV.contentSize.height, right: 0)
        let y = cuonV.contentOffset.y
        if y < a || y > b { cuonV.contentOffset = CGPoint(x: 0, y: y.clamped(a, b)) }
    }
    /** Toạ độ màn hình của điểm (x, y) trong vườn. */
    func sx(_ x: CGFloat) -> CGFloat { vox + x * vu }
    func sy(_ y: CGFloat) -> CGFloat { voy - cuon + y * vu }

    private func datCuon(_ t: CGFloat, _ muot: Bool) {
        cuonV.layer.removeAllAnimations()
        if muot {
            UIView.animate(withDuration: 0.6, delay: 0, options: [.curveEaseInOut, .allowUserInteraction, .beginFromCurrentState]) {
                self.cuonV.contentOffset = CGPoint(x: 0, y: t)
            }
        } else { cuonV.setContentOffset(CGPoint(x: 0, y: t), animated: false) }
    }
    /** Cuộn để chỗ có tung độ y (ô) nằm giữa phần vườn còn nhìn thấy; duoiPx: phần bị che ở đáy (mặc định hàng nút dưới). */
    func cuonToi(_ y: CGFloat, _ muot: Bool, _ duoiPx: CGFloat? = nil) {
        guard bounds.height > 10, khungNen.W > 0 else { choCuon = { [weak self] in self?.cuonToi(y, false, duoiPx) }; return }
        let ky0 = voy
        let top = mapHead()
        let dd = duoiPx ?? mapFoot()
        let room = bounds.height - top - dd
        var t = (ky0 + y * vu - (top + room / 2)).clamped(lo(), hi())
        if !dangSua && vGT == nil {
            // cuonToi 21/12: ưu tiên điểm dừng thấy trọn các hàng 5 đèn (đỉnh hàng: đèn - 2,15 ô; đáy: sao dưới đèn + 28 dp)
            let V = art.V
            func s(_ t: CGFloat) -> CGFloat { t + top - ky0 }
            var stops = [CGFloat]()
            for j in stride(from: 0, to: VM, by: 5) {
                let a = (V.choJ(j).y - 2.15) * vu, b = V.choJ(j + 2).y * vu + dp(28)
                stops.append(a - top + ky0); stops.append(b - room - top + ky0)
            }
            func vua(_ t: CGFloat) -> Bool {
                if t < lo() - 0.5 || t > hi() + 0.5 { return false }
                let q = y * vu - s(t)
                if q < vu || q > room - 1.2 * vu - dp(25) { return false }
                for j in stride(from: 0, to: VM, by: 5) {
                    let a = (V.choJ(j).y - 2.15) * vu - s(t), b = V.choJ(j + 2).y * vu + dp(28) - s(t)
                    if b > 0 && a < room && (a < -0.5 || b > room + 0.5) { return false }
                }
                return true
            }
            if !vua(t), let g = stops.filter(vua).min(by: { abs($0 - t) < abs($1 - t) }) { t = g }
        }
        datCuon(t, muot)
    }
    /** Cuộn tới đáy trang: hàng đèn đầu của khu nằm ngay trên hàng nút. */
    private func cuonDayKhu(_ muot: Bool) {
        guard bounds.height > 10, khungNen.W > 0 else { choCuon = { [weak self] in self?.cuonDayKhu(false) }; return }
        datCuon(hi(), muot)
    }
    /** Mép dưới phần đầu (thanh khu + 8 dp): bản đồ lộ từ đây (--map-head của web). */
    func mapHead() -> CGFloat { vkhu.frame.height > 0 ? vkhu.frame.maxY + dp(8) : safeAreaInsets.top + dp(128) }
    /** Phần che ở đáy: từ đỉnh nút Chơi + 10 dp (--map-foot của web). */
    func mapFoot() -> CGFloat { vbot.frame.height > 0 ? bounds.height - (vbot.frame.minY + dp(34)) + dp(10) : dp(96) + safeAreaInsets.bottom }

    func scrollViewWillBeginDragging(_ s: UIScrollView) { ketTruot() }

    // ---------- mở khu vườn ----------
    /** Mở game lại khi chưa xong đoạn "lần đầu ra vườn" thì vào đúng đoạn đang dở. */
    private func batDau(_ thap: WinInfo?) {
        let vi = pr.vi
        let n = app.levels.count
        let chuaVuon = !(vi.has("vv") || (n > DAY && (DAY..<n).contains { pr.stars($0) > 0 }))
        let xong5 = n >= DAY && (0..<DAY).allSatisfy { pr.stars($0) > 0 }
        let lanDau = chuaVuon && xong5
        if lanDau { moVuon(nil); hen(0.06) { [weak self] in self?.chucMung() } }
        else if vi.optInt("vv") == 1 {
            moVuon(thap)
            if pr.dangO(0, QUA) < 0 { hen(0.3) { [weak self] in self?.quaTang(nil) } } else { vi.put("vv", 2); pr.save() }
        } else { moVuon(thap) }
        GardenScreen.nguon = "back_button"
        if let k = GardenScreen.keo, k.count >= 2 {
            GardenScreen.keo = nil
            if !lanDau { let K = Keo(k: k[0], p: k[1]); keoK = K; choVuon(K) }
        }
    }

    /** Mở khu vườn. thap: màn vừa thắng cần diễn cảnh lên đèn. */
    private func moVuon(_ thap: WinInfo?) {
        let t = toi()
        let toiMan = thap?.i ?? (t < 0 ? app.levels.count - 1 : t)
        vp = (toiMan / VM).clamped(0, VSO - 1)
        xoaTia(); vA = nil
        if let th = thap, th.moi || th.hoa {
            let k = th.i / 5
            var tron = th.moi
            for i in (k * 5)..<(k * 5 + 5) where pr.stars(i) <= 0 { tron = false }
            let c = Progress.O_CAN.firstIndex(of: pr.thangVung(k)) ?? -1
            vA = DenAnim(i: th.i, t: th.moi ? 0 : 0.84, s: th.moi ? 0 : 1, moi: th.moi, hoa: th.hoa, goc: tron ? k : -1, th: th.reward,
                         o: th.moi && c >= 0 ? k * 3 + c : -1, old: GardenScreen.saoCu(th))
        }
        // chơi lại không thêm đèn / hoa: chỉ diễn phần nhìn, đồng hồ bắt đầu ở .52
        vR = thap.flatMap { th in vA == nil ? DenAnim(i: th.i, t: 0.52, s: 1, moi: false, hoa: false, old: GardenScreen.saoCu(th)) : nil }
        dangSua = false; oChon = -1; xemDo = ""
        vsua.isHidden = true; duoi = 0
        let cho = thap.map { $0.reward.n + $0.reward.vung } ?? 0
        sHien = pr.suong - cho; ghiS(sHien)
        nutVuon(); nutChoi(thap); nutTrang(); chamLuat()
        hienKhu()
        cuonToi(art.V.choJ(toiMan % VM).y - 1.2, false)
        // moVuon của LopVuon: đổi bộ hạt theo khu
        lopV?.datKhuVuon(vp, vm: VM)
        if cho > 0 && vA == nil, let th = thap {
            let c = choDen(th.i)
            let p = th.i / VM
            hen(0.35) { [weak self] in self?.bayGiot(p, c.x, c.y - 0.6, cho, ve: true) { self?.sfx("suong"); self?.demSuong(self?.pr.suong ?? 0) } }
        }
        if pr.vi.has("bao") {
            let n = pr.vi.optInt("bao")
            hen(0.5) { [weak self] in guard let self = self else { return }; self.pr.vi.remove("bao"); self.pr.save(); self.bao(Chu.T("cosan", ["n": n]), 3.2) }
        }
    }

    /** Hàng năm biểu tượng phía trên: chạm để sang khu vườn khác. Khu chưa tới thì tối và khoá. */
    private func nutVuon() {
        for (p, b) in khuNut.enumerated() {
            let mo = moKhu(p)
            b.dat(mo: mo, chon: p == vp)
            b.accessibilityLabel = Chu.T("khuvuon", ["a": p + 1, "b": VSO]) + (mo ? "" : " 🔒")
        }
    }

    @objc private func bamKhu(_ b: UIControl) { chamKhu(b.tag) }
    /** Chọn khu trên thanh: trang trượt ngang sang, dừng ở đáy trang (màn tới lượt ở hàng trên cùng thì cuộn tới đó); chọn lại khu đang xem cũng cuộn vậy. */
    private func chamKhu(_ p: Int) {
        if vA != nil || vGT != nil { return }
        ketTruot(); boHuyChuong()
        if !moKhu(p) { app.haptic("rigid"); bao(Chu.T("truoc", ["n": p * VM]), 1.8); return }
        sfx("go", r: 1.1, g: 0.7)
        if p == vp {
            let next = toi() - p * VM
            if next >= 15 && next < VM { cuonToi(art.V.choJ(next).y - 1.2, true) } else { cuonDayKhu(true) }
        } else { truotKhu(p, dau: true) }
    }

    // ---------- lướt sang khu khác (revealGarden 22/12) ----------
    /** Trang cũ đang trượt ra; nil: không trong lúc chuyển. */
    private var truotCu: (cu: GardenKhu, moi: GardenKhu, dom: CALayer, lan: Int)?
    private var lanTruot = 0
    /** Trang cũ trượt ra −100%, trang mới vào từ 86%, mép giao mờ 12%, 0,46 giây; bảy đốm sáng trôi theo mép. Giảm chuyển động: đổi ngay. */
    private func truotKhu(_ p: Int, dau: Bool = false) {
        guard p != vp else { return }
        ketTruot()
        let cu = khus[vp], huong: CGFloat = p > vp ? 1 : -1, c0 = cuon
        guard !calmG, khungNen.W > 0, window != nil else { doiKhu(p, dau: dau); return }
        doiKhu(p, dau: dau, giuCu: true)
        let moi = khus[p], W = bounds.width, T = 0.46, bd = CACurrentMediaTime()
        let nhip = CAMediaTimingFunction(controlPoints: 0.32, 0.05, 0.18, 1)
        CATransaction.begin(); CATransaction.setDisableActions(true)
        // trang cũ giữ đúng chỗ đang thấy dù trang mới đã đặt vị trí cuộn khác
        cu.isHidden = false
        cu.layer.transform = CATransform3DMakeTranslation(0, cuon - c0, 0)
        /** Mặt nạ rộng 114%, mờ 12% ở phía giao nhau; dời theo mốc thời gian ts (0: mép mờ nằm ngoài, 1: nằm trong trang). */
        func matNa(_ v: GardenKhu, phai: Bool, _ ts: [NSNumber], _ vs: [CGFloat]) {
            let m = CAGradientLayer(), w = W * 1.14
            m.colors = [UIColor.clear.cgColor, UIColor.black.cgColor]; m.locations = [0, 0.12]
            m.startPoint = CGPoint(x: phai ? 1 : 0, y: 0.5); m.endPoint = CGPoint(x: phai ? 0 : 1, y: 0.5)
            m.frame = CGRect(x: 0, y: 0, width: w, height: v.bounds.height)
            // phai: mép mờ bên phải, nằm trong trang khi mặt nạ canh phải; ngược lại canh trái
            func x(_ u: CGFloat) -> CGFloat { let t: CGFloat = phai ? W - w : 0, n: CGFloat = phai ? 0 : W - w; return n + (t - n) * u + w / 2 }
            m.position.x = x(vs.last ?? 0)
            let a = CAKeyframeAnimation(keyPath: "position.x"); a.values = vs.map { x($0) }; a.keyTimes = ts; a.duration = T; a.beginTime = 0
            a.timingFunctions = nil; v.layer.mask = m; m.add(a, forKey: "truot")
        }
        matNa(cu, phai: huong > 0, [0, 0.15, 1], [0, 1, 1])
        matNa(moi, phai: huong < 0, [0, 0.84, 1], [1, 1, 0])
        func dich(_ v: GardenKhu, _ a: CGFloat, _ b: CGFloat) {
            let an = CABasicAnimation(keyPath: "transform.translation.x"); an.fromValue = a; an.toValue = b; an.duration = T; an.timingFunction = nhip
            an.fillMode = .forwards; an.isRemovedOnCompletion = false
            v.layer.add(an, forKey: "truot")
        }
        dich(cu, 0, -huong * W); dich(moi, huong * 0.86 * W, 0)
        // bảy đốm sáng ở mép giao, đi cùng trang cũ
        let dom = CALayer(); dom.frame = bounds; dom.zPosition = 1.2; layer.addSublayer(dom)
        let ad = CABasicAnimation(keyPath: "transform.translation.x"); ad.fromValue = 0; ad.toValue = -huong * W; ad.duration = T; ad.timingFunction = nhip; ad.fillMode = .forwards; ad.isRemovedOnCompletion = false
        dom.add(ad, forKey: "truot")
        let mau = ["#ceff84", "#79f6ff", "#ff9ccd", "#97baff", "#ffc570"][p % 5]
        for (y, off, len, co) in [(23, 9, 13, 3), (34, 26, 26, 4), (39, 7, 14, 2), (53, 18, 36, 3), (66, 34, 28, 4), (72, 12, 16, 2), (81, 24, 22, 3)] as [(CGFloat, CGFloat, CGFloat, CGFloat)] {
            let g = CALayer(), q = CALayer(), R = dp(co / 2 + 11)
            q.contents = art.sang(co == 4 ? mau : "#ffe096"); q.frame = CGRect(x: -R, y: -R, width: 2 * R, height: 2 * R); q.compositingFilter = "plusL"
            let l = CALayer(); l.backgroundColor = DuongTG.hx("#fffce1"); l.frame = CGRect(x: -dp(co / 2), y: -dp(co / 2), width: dp(co), height: dp(co)); l.cornerRadius = dp(co / 2)
            g.addSublayer(q); g.addSublayer(l); g.opacity = 0
            g.position = CGPoint(x: huong > 0 ? W : 0, y: bounds.height * y / 100)
            let vt = CAKeyframeAnimation(keyPath: "transform.translation"); vt.keyTimes = [0, 0.37, 1]
            vt.values = [CGSize(width: -huong * dp(off), height: 0), CGSize(width: huong * dp(off * 0.35), height: -dp(len * 0.42)), CGSize(width: huong * dp(off * 1.8), height: -dp(len))].map { NSValue(cgSize: $0) }
            let mo = CAKeyframeAnimation(keyPath: "opacity"); mo.keyTimes = [0, 0.37, 1]; mo.values = [0, 0.92, 0]
            let n = CAAnimationGroup(); n.animations = [vt, mo]; n.duration = T - 0.06; n.beginTime = bd + Double(off) / 1000; n.fillMode = .both; n.isRemovedOnCompletion = false
            g.add(n, forKey: "bay"); dom.addSublayer(g)
        }
        CATransaction.commit()
        lanTruot += 1
        let lan = lanTruot
        truotCu = (cu, moi, dom, lan)
        khuNut[safe: p]?.nay()
        hen(T) { [weak self] in if self?.truotCu?.lan == lan { self?.ketTruot() } }
    }
    /** Dừng ngay cảnh trượt (kéo, cuộn, đổi cỡ màn, chọn tab khác): chỉ còn trang mới. */
    private func ketTruot() {
        guard let t = truotCu else { return }
        truotCu = nil
        CATransaction.begin(); CATransaction.setDisableActions(true)
        for v in [t.cu, t.moi] { v.layer.removeAnimation(forKey: "truot"); v.layer.mask = nil; v.layer.transform = CATransform3DIdentity }
        t.dom.removeFromSuperlayer()
        CATransaction.commit()
        hienKhu()
    }

    /** Tự sang khu kế (vừa đủ 20/20, vừa trang trí xong): bản đồ mờ đi .26 giây rồi hiện khu mới. Trượt ngang chỉ dành cho lúc người chơi chọn thanh khu. */
    private func doiKhuMo(_ p: Int) {
        ketTruot()
        if calmG { doiKhu(p); return }
        UIView.animate(withDuration: 0.26, animations: { self.cuonV.alpha = 0; self.lopV?.view.alpha = 0 }) { [weak self] _ in
            guard let self = self else { return }
            self.doiKhu(p)
            UIView.animate(withDuration: 0.26) { self.cuonV.alpha = 1; self.lopV?.view.alpha = 1 }
        }
    }

    private func doiKhu(_ p: Int, giu: Bool = false, dau: Bool = false, giuCu: Bool = false) {
        if p == vp { return }
        ketTruot(); ketVA()
        let cu = vp
        vp = p; xoaTia(); oChon = -1; xemDo = ""
        nutVuon()
        vR = nil
        hienKhu(giu: giuCu ? cu : nil)
        if dau { let next = toi() - p * VM; if next >= 15 && next < VM { cuonToi(art.V.choJ(next).y - 1.2, false) } else { cuonDayKhu(false) } }
        else if !giu { let t = toi(); cuonToi(art.V.choJ(t >= 0 && t / VM == p ? t % VM : 0).y - 1.2, false) }
        nutTrang()
        lopV?.datKhuVuon(p, vm: VM)
    }

    /** Nút lớn phía dưới: màn tới lượt (đã thắng hết thì chơi lại từ màn 1). */
    private func nutChoi(_ thap: WinInfo? = nil) {
        let t = toi()
        let i = t < 0 ? 0 : t
        vchoiI = i
        app.nauTruoc(i)
        vchoi.chu.text = t < 0 ? Chu.T("choi1") : Chu.T("choiman", ["n": i + 1])
        vchoi.accessibilityLabel = vchoi.chu.text
        vchoi.setNeedsLayout()
    }

    private func bamChoi() {
        if vGT != nil || vHD != nil { return }
        sfx("go")
        app.playLevel(vchoiI)
    }

    // ---------- chạm vào vườn ----------
    @objc private func chamVuon(_ g: UITapGestureRecognizer) { cham(g.location(in: self)) }

    private func cham(_ pt: CGPoint) {
        if vGT != nil { return }
        ketTruot()
        let V = art.V
        if dangSua {
            var best = -1, bd = CGFloat.greatestFiniteMagnitude
            for j in 0..<12 {
                let X = sx(V.oDat[j].x), Y = sy(V.oDat[j].y)
                if abs(pt.x - X) <= dp(38) && pt.y >= Y - dp(60) && pt.y <= Y + dp(24) {
                    let d = abs(pt.x - X) + abs(pt.y - Y)
                    if d < bd { bd = d; best = vp * 12 + j }
                }
            }
            if best < 0 { return }
            if vHD != nil { chamHD(best); return }
            if !pr.moO(best) {
                let k = best / 3
                app.haptic("rigid")
                bao(Chu.T("moo", ["n": Progress.O_CAN[best % 3] - pr.thangVung(k), "g": goc(k)]), 2.2)
                return
            }
            chonO(best == oChon ? -1 : best)
            return
        }
        if vbot.isHidden || vbot.alpha < 0.5 { return }
        var best = -1, bd = CGFloat.greatestFiniteMagnitude
        for i in manV(vp) {
            let c = V.choJ(i % VM)
            let X = sx(c.x), Y = sy(c.y)
            if abs(pt.x - X) <= max(dp(30), 0.86 * vu) && pt.y >= Y - max(dp(66), 2.0 * vu) && pt.y <= Y + dp(20) {
                let d = abs(pt.x - X) + abs(pt.y - Y + dp(20))
                if d < bd { bd = d; best = i }
            }
        }
        if best < 0 { return }
        if choi(best) { sfx("go"); app.playLevel(best); return }
        khus[vp].dens[best]?.lac()
        app.haptic("rigid")
        bao(Chu.T("truoc", ["n": toi() + 1]), 1.6)
    }

    // ---------- câu báo ngắn ----------
    private func bao(_ t: String, _ s: Double = 1.8) {
        vbaoChu.text = t
        setNeedsLayout(); layoutIfNeeded()
        vbao.transform = CGAffineTransform(translationX: 0, y: -dp(14))
        UIView.animate(withDuration: 0.25) { self.vbao.alpha = 1; self.vbao.transform = .identity }
        baoLan += 1
        let lan = baoLan
        hen(s) { [weak self] in
            guard let self = self, self.baoLan == lan else { return }
            UIView.animate(withDuration: 0.25) { self.vbao.alpha = 0; self.vbao.transform = CGAffineTransform(translationX: 0, y: -dp(14)) }
        }
    }

    // ---------- hạt sương ----------
    private func ghiS(_ v: Int) {
        vs.text = "\(v)"; ssuong.text = "\(v)"; vgtSo.text = "\(v)"
        setNeedsLayout()
    }
    private var demTimer: Timer?
    /** Bộ đếm chạy dần tới số mới. */
    private func demSuong(_ to: Int) {
        demTimer?.invalidate()
        let a = sHien
        let n = min(18, abs(to - a))
        if n == 0 { sHien = to; ghiS(to); return }
        var i = 0
        let tm = Timer(timeInterval: 0.034, repeats: true) { [weak self] t in
            guard let self = self else { t.invalidate(); return }
            i += 1
            self.sHien = Int((CGFloat(a) + CGFloat(to - a) * CGFloat(i) / CGFloat(n)).rounded())
            self.ghiS(self.sHien)
            if i >= n { t.invalidate() }
        }
        RunLoop.main.add(tm, forMode: .common)
        demTimer = tm
        for e in [vsGiot, ssGiot] { nay(e) }
        if !vgt.isHidden { nay(vgtGiot) }
    }

    private func nay(_ e: UIView) {
        e.layer.removeAllAnimations()
        UIView.animateKeyframes(withDuration: 0.5, delay: 0, options: [.allowUserInteraction]) {
            UIView.addKeyframe(withRelativeStartTime: 0, relativeDuration: 0.3) { e.transform = CGAffineTransform(translationX: 0, y: -dp(3)).scaledBy(x: 1.45, y: 1.45) }
            UIView.addKeyframe(withRelativeStartTime: 0.3, relativeDuration: 0.3) { e.transform = CGAffineTransform(scaleX: 0.9, y: 0.9) }
            UIView.addKeyframe(withRelativeStartTime: 0.6, relativeDuration: 0.4) { e.transform = .identity }
        }
    }

    /** Giọt sương đang bay giữa một chỗ trong vườn và bộ đếm. */
    private final class Giot {
        let x0: CGFloat, y0: CGFloat, x1: CGFloat, y1: CGFloat, jx: CGFloat, jy: CGFloat, cx: CGFloat, cy: CGFloat, t0: CGFloat
        let xong: (() -> Void)?
        let g = CALayer(), q = CALayer()
        init(_ x0: CGFloat, _ y0: CGFloat, _ x1: CGFloat, _ y1: CGFloat, _ jx: CGFloat, _ jy: CGFloat, _ cx: CGFloat, _ cy: CGFloat, _ t0: CGFloat, _ xong: (() -> Void)?) {
            self.x0 = x0; self.y0 = y0; self.x1 = x1; self.y1 = y1; self.jx = jx; self.jy = jy; self.cx = cx; self.cy = cy; self.t0 = t0; self.xong = xong
        }
    }
    private var giots = [Giot]()

    /** ve: true là bay từ vườn (khu p, điểm gx, gy) về bộ đếm, false là từ bộ đếm ra ô đất. */
    private func bayGiot(_ p: Int, _ gx: CGFloat, _ gy: CGFloat, _ n: Int, ve: Bool, xong: (() -> Void)? = nil) {
        guard bounds.width > 10 else { hen(0.1) { [weak self] in self?.bayGiot(p, gx, gy, n, ve: ve, xong: xong) }; return }
        let e = vGT != nil && !vgt.isHidden ? vgtGiot : dangSua ? ssGiot : vsGiot
        let b = e.convert(CGPoint(x: e.bounds.midX, y: e.bounds.midY), to: self)
        let ax = sx(gx), ay = sy(gy)
        let m = Int((CGFloat(n) / 3).rounded()).clamped(3, 8)
        CATransaction.begin(); CATransaction.setDisableActions(true)
        for i in 0..<m {
            let x0 = ve ? ax : b.x, y0 = ve ? ay : b.y
            let x1 = ve ? b.x : ax, y1 = ve ? b.y : ay
            let q = Giot(x0, y0, x1, y1, dp(U(-26, 26)), dp(U(-26, 10)), (x0 + x1) / 2 + dp(U(-60, 60)), (y0 + y1) / 2 + dp(U(-30, 30)),
                         dongHo + CGFloat(i) * 0.055, i == 0 ? xong : nil)
            q.q.contents = art.quangGiot; q.g.contents = art.giot?.cgImage
            q.q.opacity = 0; q.g.opacity = 0
            giotL.addSublayer(q.q); giotL.addSublayer(q.g)
            giots.append(q)
        }
        CATransaction.commit()
    }

    private func buocGiot() {
        if giots.isEmpty { return }
        var xong = [() -> Void]()
        CATransaction.begin(); CATransaction.setDisableActions(true)
        giots.removeAll { q in
            let u = (dongHo - q.t0) / 0.72
            if u < 0 { return false }
            if u >= 1 { q.g.removeFromSuperlayer(); q.q.removeFromSuperlayer(); if let f = q.xong { xong.append(f) }; return true }
            let e = u * u * (3 - 2 * u)
            let x: CGFloat, y: CGFloat, s: CGFloat, a: CGFloat
            if e < 0.22 { let k = e / 0.22; x = q.x0 + q.jx * k; y = q.y0 + q.jy * k; s = 0.3 + 0.8 * k; a = k }
            else if e < 0.6 { let k = (e - 0.22) / 0.38; x = q.x0 + q.jx + (q.cx - q.x0 - q.jx) * k; y = q.y0 + q.jy + (q.cy - q.y0 - q.jy) * k; s = 1.1 - 0.1 * k; a = 1 }
            else { let k = (e - 0.6) / 0.4; x = q.cx + (q.x1 - q.cx) * k; y = q.cy + (q.y1 - q.cy) * k; s = 1 - 0.4 * k; a = 1 - 0.1 * k }
            let r = dp(13) * s
            q.q.frame = CGRect(x: x - r * 1.8, y: y - r * 1.8, width: r * 3.6, height: r * 3.6); q.q.opacity = Float(a * 200 / 255)
            q.g.frame = CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r); q.g.opacity = Float(a)
            return false
        }
        CATransaction.commit()
        for f in xong { f() }
    }

    /** Bảng nhỏ khi chạm bộ đếm: kiếm và tiêu hạt sương thế nào. */
    @objc private func bamSuong() {
        if vGT != nil { return }
        sfx("go", r: 1.1, g: 0.5)
        let g = { (n: Int) in "💧\(n)" }
        func dong(_ s: String) -> UILabel { Ui.text(14, color: Ui.TEXT, s) }
        let cot = UIStackView(); cot.axis = .vertical; cot.spacing = dp(4); cot.alignment = .fill
        cot.addArrangedSubview(Ui.text(15, bold: true, color: Ui.GOLD, Chu.T("cachco")))
        cot.addArrangedSubview(dong(Chu.T("h1", ["a": g(Progress.THUONG[1]), "b": g(Progress.THUONG[3])])))
        cot.addArrangedSubview(dong(Chu.T("h2")))
        cot.addArrangedSubview(dong(Chu.T("h3", ["a": g(Progress.THUONG_VUNG)])))
        cot.addArrangedSubview(dong(Chu.T("h4")))
        let dd = Ui.text(15, bold: true, color: Ui.GOLD, Chu.T("dungde"))
        cot.addArrangedSubview(dd); cot.setCustomSpacing(dp(10), after: cot.arrangedSubviews[cot.arrangedSubviews.count - 2])
        cot.addArrangedSubview(dong(Chu.T("h5", ["a": g(Progress.DO[0].gia)])))
        if !Progress.GY_VOHAN { cot.addArrangedSubview(dong(Chu.T("h6", ["a": g(Progress.GIA_GY)]))) }
        cot.addArrangedSubview(dong(Chu.T("h7", ["n": Progress.THEM, "a": g(Progress.GIA_DOM)])))
        let them = Ui.text(14, bold: true, color: Ui.SOFT, center: true)
        them.attributedText = NSAttributedString(string: Chu.T("them200"), attributes: [.underlineStyle: NSUnderlineStyle.single.rawValue, .font: Ui.font(14), .foregroundColor: Ui.SOFT])
        them.isUserInteractionEnabled = true
        them.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(them200)))
        let card = Ui.card(Chu.T("hat"), [cot, Ui.nut(Chu.T("xong"), chinh: true) { [weak self] in self?.app.showCard(nil) }, them])
        card.onBack = { [weak self] in self?.app.showCard(nil) }
        app.showCard(card)
    }
    @objc private func them200() {
        pr.them(200); app.showCard(nil); sfx("suong"); demSuong(pr.suong); nutTrang()
        if dangSua { chonO(oChon) }
    }

    private func bamLuat() {
        if vGT != nil || vHD != nil { return }
        sfx("go", r: 1.1, g: 0.5)
        app.moLuatVuon { [weak self] in self?.chamLuat() }
    }
    /** Chấm đỏ ở nút "?" khi còn thẻ luật chưa xem. */
    private func chamLuat() { vluatCham.isHidden = !BangLuat.coMoi(app) }

    private func bamCaiDat() {
        if vGT != nil || vHD != nil { return }
        sfx("go", r: 1.1, g: 0.5)
        moCaiDat()
    }

    // ---------- chế độ trang trí ----------
    /** Có ô trống đã mở và có món đặt được ngay thì nút Trang trí có chấm đỏ. */
    private func datDuoc() -> Bool { oKhu().contains { pr.moO($0) && pr.monO($0) == nil } && pr.muaDuoc(vp) }

    private func nutTrang() {
        vtrangKhung.isHidden = soXong() == 0
        vtrangCham.isHidden = !datDuoc()
        setNeedsLayout()
    }

    private func lopTren(_ hien: Bool) {
        for v in [vtop, vbot] { v.isHidden = !hien }
        vkhu.isHidden = !hien || khuAnGT
        vdau.isHidden = vkhu.isHidden
    }

    /** Ô để cuộn tới khi mở Trang trí: ô trống đã mở của góc goc (nếu có), không thì ô trống gần chỗ trang trí lần trước
     *  (hoặc gần màn đang tới), không còn ô trống thì ô vừa trang trí / ô có món gần nhất. */
    private func oDich(_ goc: Int? = nil) -> Int? {
        let V = art.V
        let ds = oKhu()
        let trong = ds.filter { pr.moO($0) && pr.monO($0) == nil }
        if let g = goc, let t = trong.first(where: { ($0 % 12) / 3 == g }) { return t }
        let c0 = pr.oc(vp)
        let cu: Int? = c0 >= 0 && c0 / 12 == vp ? c0 : nil
        let t = toi()
        let ref: CGPoint = cu.map { V.oDat[$0 % 12] } ?? (t >= 0 && t / VM == vp ? V.choJ(t % VM) : soXongV() == VM ? V.choJ(VM - 1) : V.choJ(0))
        func kc(_ o: Int) -> CGFloat { hypot(V.oDat[o % 12].x - ref.x, V.oDat[o % 12].y - ref.y) }
        if !trong.isEmpty { return trong.min { kc($0) < kc($1) } }
        if let cu = cu { return cu }
        return ds.filter { pr.monO($0) != nil }.min { kc($0) < kc($1) }
    }

    @discardableResult
    private func moTrang(_ goc: Int? = nil) -> Int? {
        if vGT != nil { return nil }
        ketTruot(); boHuyChuong()
        if vA != nil { ketVA(); nutVuon() }
        dangSua = true; oChon = -1; xemDo = ""
        lopTren(false); vsua.isHidden = false
        demSuong(pr.suong)
        khus[vp].cheDoSua(true, animated: true)
        chonO(-1)
        let t = oDich(goc)
        if let t = t { cuonToi(art.V.oDat[t % 12].y - 0.3, true, vsua.bounds.height > 0 ? vsua.bounds.height : dp(90)) }
        return t
    }

    @objc private func bamXong() {
        if vHD != nil { return }
        if oChon >= 0 { chonO(-1) } else { dongTrang() }
    }

    private func dongTrang() {
        if keoK?.buoc == "trang" { ketKeo(); return }
        dongTrang0()
    }
    private func dongTrang0() {
        dangSua = false; oChon = -1; xemDo = ""
        vsua.isHidden = true; duoi = 0
        apGioiHan()
        lopTren(true)
        sHien = pr.suong; ghiS(sHien)
        khus[vp].cheDoSua(false, animated: true)
        khus[vp].capNhatO()
        nutTrang()
    }

    private func chonO(_ o: Int) {
        oChon = o
        xemDo = o >= 0 ? (pr.monO(o) ?? "") : ""
        let mo = o >= 0
        sxongChu.text = Chu.T(mo ? "quaylai" : "xong")
        sxong.isHidden = vHD != nil
        sten.text = mo ? (xemDo.isEmpty ? Chu.T("chonmon") : (Progress.DOK[xemDo]?.ten ?? xemDo)) : Chu.T("chamo")
        sdem.text = Chu.T("somon", ["a": pr.soMon(vp), "b": pr.cuaHang(vp).count])
        sdsCuon.isHidden = !mo
        if mo {
            // món đang ở ô này đứng đầu, rồi món trong kho, rồi theo giá
            func hang(_ k: String) -> Int { pr.dangO(vp, k) == o ? -1 : pr.coMon(vp, k) ? (pr.dangO(vp, k) < 0 ? 0 : 2) : 1 }
            let ds = pr.cuaHang(vp).enumerated().sorted { a, b in
                let x = (hang(a.element.k), a.element.gia, a.offset), y = (hang(b.element.k), b.element.gia, b.offset)
                return x < y
            }.map { $0.element }
            sds.forEach { $0.removeFromSuperview() }
            sds = ds.map { d in
                let v = GardenTheMon(self, d, o: o)
                v.addTarget(self, action: #selector(bamMon(_:)), for: .touchUpInside)
                sdsCuon.addSubview(v)
                return v
            }
            sdsCuon.contentOffset = .zero
        }
        chonMon(xemDo, im: true)
        let h = xepSua()
        duoi = mo ? h : dp(40)
        apGioiHan()
        if mo { cuonToi(art.V.oDat[o % 12].y - 0.5, true, h) }
    }

    @objc private func bamMon(_ v: GardenTheMon) { if vHD == nil { chonMon(v.k, im: false) } }

    private func toMon() { for v in sds { v.chon = v.k == xemDo } }

    private func chonMon(_ k: String, im: Bool) {
        xemDo = k
        toMon()
        sdat.isHidden = k.isEmpty || oChon < 0
        khus[vp].capNhatO()
        defer { setNeedsLayout() }
        if k.isEmpty { if oChon >= 0 { sten.text = Chu.T("chonmon") }; return }
        guard let d = Progress.DOK[k] else { return }
        let ow = pr.dangO(vp, k)
        sten.text = d.ten
        if ow == oChon { sdat.kieu(1, nil); sdat.chu.text = Chu.T("cat") }
        else if ow >= 0 { sdat.kieu(0, nil); sdat.chu.text = Chu.T("chuyen") }
        else if pr.coMon(vp, k) { sdat.kieu(0, nil); sdat.chu.text = Chu.T("dat") }
        else if pr.suong >= d.gia { sdat.kieu(2, d.gia); sdat.chu.text = Chu.T("mua") }
        else { sdat.kieu(3, d.gia - pr.suong); sdat.chu.text = Chu.T("conthieu") }
        sdat.accessibilityLabel = sdat.chu.text
        sdat.setNeedsLayout()
        if !im { sfx("go", r: 1.15, g: 0.7) }
    }

    /** decor_place của bản Android: đặt, dời, cất hay mua món trang trí. */
    private func doDatMon(_ o: Int, _ k: String, _ a: String) {
        Do.su("decor_place", ["garden": vp + 1, "corner": (o % 12) / 3 + 1, "slot": o % 3 + 1, "item": k, "action": a, "price": Progress.DOK[k]?.gia])
        Do.nguoi("decor_count", String(pr.vi.optJ("o")?.d.count ?? 0))
    }
    private func bamDat() {
        let o = oChon, k = xemDo
        if o < 0 || k.isEmpty { return }
        let q = art.V.oDat[o % 12]
        let khu = khus[vp]
        if pr.monO(o) == k { pr.catDo(o); doDatMon(o, k, "store"); sfx("lui"); chonO(o); nutTrang(); khu.veSang(); return }
        let cu = pr.dangO(vp, k)
        let kq = pr.datDo(vp, o, k)
        if kq == 0 { app.haptic("rigid"); bao(Chu.T("themhat"), 1.9); return }
        doDatMon(o, k, kq == 2 ? "buy_place" : cu >= 0 ? "move" : "place_owned")
        if kq == 2 { Do.su("spend_virtual_currency", ["virtual_currency_name": "dew", "value": Progress.DOK[k]?.gia ?? 0, "item_name": "decor_\(k)", "balance_after": pr.suong]) }
        let p = vp
        if kq == 2 { vNo[o] = -1 }
        chonO(-1)
        let hien = { [weak self] in
            guard let self = self else { return }
            self.vNo[o] = nil
            self.sfx("dat", x: q.x); self.app.haptic("heavy")
            self.tia(p, q.x, q.y - 0.4, 26, GardenArt.GOLD); self.tia(p, q.x, q.y - 0.3, 12, GardenArt.WHITE)
            khu.veSang()
        }
        if kq == 2 {
            demSuong(pr.suong); sfx("suong")
            khu.oView(o)?.nay(sau: 0.64)
            bayGiot(p, q.x, q.y - 0.4, (Progress.DOK[k]?.gia ?? 20) / 4, ve: false)
            hen(0.64) { hien() }
        } else { khu.oView(o)?.nay(sau: 0); hien() }
        nutTrang()
        if vHD != nil { xongHD(); return }
        if let K = keoK, K.buoc == "trang" { K.buoc = "dat"; hen(1.5) { [weak self] in if self?.keoK === K { self?.ketKeo() } } }
        let n = pr.soMon(vp), ten = Progress.DOK[k]?.ten ?? k
        if kq == 2 { hen(0.9) { [weak self] in guard let self = self else { return }; self.bao(n == self.pr.cuaHang(p).count ? Chu.T("dumon", ["n": n]) : Chu.T("daco", ["t": ten]), 2) } }
    }

    // ---------- hạt sáng ----------
    private final class Tia {
        var x: CGFloat, y: CGFloat, vx: CGFloat, vy: CGFloat, l: CGFloat
        let m: CGFloat, s: CGFloat
        let L = CALayer()
        init(_ x: CGFloat, _ y: CGFloat, _ vx: CGFloat, _ vy: CGFloat, _ l: CGFloat, _ m: CGFloat, _ s: CGFloat) {
            self.x = x; self.y = y; self.vx = vx; self.vy = vy; self.l = l; self.m = m; self.s = s
        }
    }
    private var vTia = [Tia]()

    /** n hạt sáng màu c bung ra từ điểm (x, y) của khu p. */
    private func tia(_ p: Int, _ x: CGFloat, _ y: CGFloat, _ n0: Int, _ c: Int) {
        guard p >= 0, p < khus.count else { return }
        // lớp LOP bật: nửa số tia 2D, cộng hiệu ứng của bộ (tia của LopVuon)
        var n = n0
        if vA != nil || vGT != nil {
            // 21/12: lúc diễn cảnh thắng / lần đầu ra vườn chỉ còn hạt 2D (22/12: 4 / 2 / 1), bỏ chùm nổ của bộ
            if calmG { return }
            n = n0 >= 30 ? 4 : n0 >= 12 ? 2 : 1
        } else if let l = lopV, l.ok, p == vp { n = (n0 + 1) / 2; l.tiaVuon(x, y, n0, c) }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        for _ in 0..<n {
            let a = U(0, 6.283), v = U(0.5, 2.6)
            let q = Tia(x, y, cos(a) * v, sin(a) * v - 0.6, U(0.5, 1.3), 1.3, U(0.05, 0.13))
            q.L.contents = art.dot[CGFloat.random(in: 0...1) < 0.3 ? GardenArt.WHITE : c]
            q.L.opacity = 0
            khus[p].tiaL.addSublayer(q.L)
            vTia.append(q)
        }
        if vTia.count > 400 { for q in vTia.prefix(vTia.count - 400) { q.L.removeFromSuperlayer() }; vTia.removeFirst(vTia.count - 400) }
        CATransaction.commit()
    }
    private func xoaTia() { for q in vTia { q.L.removeFromSuperlayer() }; vTia.removeAll() }

    private func buocTia(_ dt: CGFloat) {
        if vTia.isEmpty { return }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        vTia.removeAll { q in
            q.l -= dt
            if q.l <= 0 { q.L.removeFromSuperlayer(); return true }
            q.vx *= 1 - 2 * dt; q.vy += 0.9 * dt; q.x += q.vx * dt; q.y += q.vy * dt
            let r = q.s * 1.6 * vu
            q.L.frame = CGRect(x: q.x * vu - r, y: q.y * vu - r, width: 2 * r, height: 2 * r)
            q.L.opacity = Float(min(1, q.l / q.m * 2))
            return false
        }
        CATransaction.commit()
    }

    // ---------- lần đầu ra khu vườn ----------
    /** Ô cảnh của bảng chúc mừng / quà tặng: nền xanh đêm bo góc, tia sáng xoay chậm ở giữa. */
    private func oCanh(_ cao: CGFloat, _ xep: @escaping (UIView, CGRect) -> Void) -> GardenCanh {
        let v = GardenCanh(xep)
        v.heightAnchor.constraint(equalToConstant: dp(cao)).isActive = true
        if let t = app.kit.img("tiasang") {
            let iv = UIImageView(image: t); iv.tag = 77; iv.contentMode = .scaleToFill; iv.alpha = 0.9
            v.addSubview(iv)
            let a = CABasicAnimation(keyPath: "transform.rotation.z"); a.fromValue = 0; a.toValue = 2 * Double.pi; a.duration = 24; a.repeatCount = .infinity; a.isRemovedOnCompletion = false
            iv.layer.add(a, forKey: "xoay")
        }
        return v
    }

    // ---------- bộ đếm sương lớn (lần đầu ra vườn) ----------
    /** Viền vàng nhạt và quầng xanh; no: lúc đủ hạt thì viền vàng đậm 3, quầng vàng lớn (#vgt.no của web). */
    private func vgtNo(_ no: Bool) {
        vgt.layer.borderWidth = dp(no ? 3 : 2)
        vgt.layer.borderColor = (no ? UIColor(rgb: 0xFFD36E) : UIColor(255, 210, 122, 140)).cgColor
        vgt.layer.shadowColor = (no ? UIColor(255, 211, 110) : UIColor(110, 190, 255)).cgColor
        vgt.layer.shadowOpacity = no ? 0.8 : 0.45; vgt.layer.shadowRadius = dp(no ? 27 : 17); vgt.layer.shadowOffset = .zero
    }
    /** Hiện bộ đếm lớn: từ trên rơi xuống, nhỏ .6 bật ra (vgt .55 s, trễ .1 s); bộ đếm góc ẩn đi trong lúc diễn. */
    private func hienVgt() {
        vgt.layer.removeAllAnimations(); vgt.transform = .identity; vgt.alpha = 1; vgtNo(false); vgt.isHidden = false
        setNeedsLayout()
        UIView.animate(withDuration: 0.45) { self.vsuong.alpha = 0 }
        if calmG { return }
        let a = CABasicAnimation(keyPath: "transform")
        a.fromValue = NSValue(caTransform3D: CATransform3DScale(CATransform3DMakeTranslation(0, -dp(30), 0), 0.6, 0.6, 1)); a.toValue = NSValue(caTransform3D: CATransform3DIdentity)
        let o = CABasicAnimation(keyPath: "opacity"); o.fromValue = 0; o.toValue = 1
        let g = CAAnimationGroup(); g.animations = [a, o]; g.duration = 0.55
        g.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 1.5, 0.4, 1)
        g.beginTime = CACurrentMediaTime() + 0.1; g.fillMode = .backwards
        vgt.layer.add(g, forKey: "vgt")
    }
    /** Số trên bộ đếm lớn nảy .6 s lúc đủ hạt. */
    private func naySo() {
        if calmG { return }
        let a = CAKeyframeAnimation(keyPath: "transform")
        a.values = [CATransform3DIdentity, CATransform3DScale(CATransform3DMakeTranslation(0, -dp(3), 0), 1.45, 1.45, 1), CATransform3DMakeScale(0.9, 0.9, 1), CATransform3DIdentity].map { NSValue(caTransform3D: $0) }
        a.keyTimes = [0, 0.3, 0.6, 1]; a.duration = 0.6
        vgtSo.layer.add(a, forKey: "nay")
    }
    /** Bộ đếm lớn thu nhỏ .36 bay về chỗ bộ đếm góc (620 ms), rồi bộ đếm góc hiện lại và nảy (veGoc của web). */
    private func veGoc() {
        guard !vgt.isHidden else { return }
        let xong = { [weak self] in
            guard let self = self else { return }
            self.anVgt(); self.nay(self.vsGiot)
        }
        if calmG { xong(); return }
        let b = vsuong.convert(CGPoint(x: vsuong.bounds.midX, y: vsuong.bounds.midY), to: self), a = vgt.center
        let an = UIViewPropertyAnimator(duration: 0.62, controlPoint1: CGPoint(x: 0.5, y: 0), controlPoint2: CGPoint(x: 0.3, y: 1)) {
            self.vgt.transform = CGAffineTransform(translationX: b.x - a.x, y: b.y - a.y).scaledBy(x: 0.36, y: 0.36); self.vgt.alpha = 0.9
        }
        an.addCompletion { _ in xong() }
        an.startAnimation()
    }
    private func anVgt() {
        vgt.layer.removeAllAnimations(); vgt.isHidden = true; vgt.transform = .identity; vgt.alpha = 1; vgtNo(false)
        UIView.animate(withDuration: 0.45) { self.vsuong.alpha = 1 }
    }
    /** Lơ lửng qua lại (luon của web): (−3, 5) ↔ (4, −7), ease-in-out, đi rồi về. */
    private func luon(_ l: CALayer, _ T: Double, tre: Double) {
        if calmG { return }
        let a = CABasicAnimation(keyPath: "transform.translation")
        a.fromValue = NSValue(cgSize: CGSize(width: -dp(3), height: dp(5))); a.toValue = NSValue(cgSize: CGSize(width: dp(4), height: -dp(7)))
        a.duration = T; a.autoreverses = true; a.repeatCount = .infinity
        a.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        a.beginTime = l.convertTime(CACurrentMediaTime(), from: nil) + tre; a.fillMode = .backwards
        l.add(a, forKey: "luon")
    }
    /** Quầng toả quanh ảnh (drop-shadow 0 0 r của web). */
    private func quang(_ v: UIView, _ c: UIColor, _ a: Float, _ r: CGFloat, dy: CGFloat = 0) {
        v.layer.shadowColor = c.cgColor; v.layer.shadowOpacity = a; v.layer.shadowRadius = r; v.layer.shadowOffset = CGSize(width: 0, height: dy)
        // bóng theo hình ảnh (không có shadowPath) phải vẽ riêng mỗi khung; ảnh đứng yên nên vẽ sẵn một lần, chỉ dời/phóng ảnh đã vẽ
        v.layer.shouldRasterize = true; v.layer.rasterizationScale = UIScreen.main.scale
    }

    private func chucMung() {
        let dan = (0..<DAY).map { COL[art.mauDen($0) % COL.count] }
        var dens = [(tat: UIImageView, sang: UIImageView)]()
        var dds = [UIImageView]()
        let nha = UIImageView(image: app.kit.img("nha")); nha.contentMode = .scaleAspectFit
        quang(nha, UIColor(255, 196, 96), 0.65, dp(11))
        // bố cục theo tỉ lệ của .mung trên web: nhà cao 47% cách trên 9%; dãy đèn cao 40%, cách đáy 7%, hai bên 4%; đom đóm cao 17%
        // cao như .mung của web: min(46% màn hình, 320); màn thấp (≤ 700) thì 230
        let Hdp = Dp.man.height / dp(1)
        let canh = oCanh(Hdp <= 700 ? 230 : min(Hdp * 0.46, 320)) { v, b in
            v.viewWithTag(77)?.bounds = CGRect(x: 0, y: 0, width: b.height * 1.6, height: b.height * 1.6)
            v.viewWithTag(77)?.center = CGPoint(x: b.midX, y: b.midY)
            let nh = b.height * 0.47, nw = nh * (nha.image.map { $0.size.width / max(1, $0.size.height) } ?? 1)
            nha.bounds = CGRect(x: 0, y: 0, width: nw, height: nh); nha.center = CGPoint(x: b.midX, y: b.height * 0.09 + nh / 2)
            let x0 = b.width * 0.04, w = b.width * 0.92 / CGFloat(max(1, dens.count)), H = b.height * 0.40, day = b.height * 0.93
            for (k, d) in dens.enumerated() {
                let h = H * (k == 2 ? 0.78 : k % 2 == 1 ? 0.88 : 1)
                for iv in [d.tat, d.sang] { iv.bounds = CGRect(x: 0, y: 0, width: w, height: h); iv.center = CGPoint(x: x0 + w * (CGFloat(k) + 0.5), y: day - h / 2) }
            }
            let dh = b.height * 0.17
            for (k, d) in dds.enumerated() {
                let dw = dh * (d.image.map { $0.size.width / max(1, $0.size.height) } ?? 0.6)
                let L = k == 2 ? 0.46 : 0.09 + CGFloat(k) * 0.18, T = k == 2 ? 0.03 : 0.18 + CGFloat((k - 2) * (k - 2)) * 0.07
                d.bounds = CGRect(x: 0, y: 0, width: dw, height: dh); d.center = CGPoint(x: b.width * L + dh * 0.285, y: b.height * T + dh / 2)   // hình mới có cánh nên rộng hơn: canh theo tâm con cũ (rộng .57 chiều cao)
            }
        }
        canh.nenTron([0x3B4FA6, 0x1B2460, 0x0D1238], [0, 0.46, 1], tam: CGPoint(x: 0.5, y: 0.58))
        canh.addSubview(nha)
        let now = CACurrentMediaTime()
        // nhà bật lên từ nhỏ .3 (nhan .6 s)
        if !calmG {
            let a = CABasicAnimation(keyPath: "transform.scale"); a.fromValue = 0.3; a.toValue = 1
            let o = CABasicAnimation(keyPath: "opacity"); o.fromValue = 0; o.toValue = 1
            let g = CAAnimationGroup(); g.animations = [a, o]; g.duration = 0.6; g.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 1.6, 0.4, 1)
            nha.layer.add(g, forKey: "nhan")
        }
        // năm đèn: đèn tắt nằm dưới, đèn sáng hiện lần lượt, phóng 1,12 rồi về (batden .45 s, trễ .35 + k·.19 s)
        for (k, c) in dan.enumerated() {
            let tat = UIImageView(image: app.kit.img("den\(c)0")); tat.contentMode = .scaleAspectFit
            let sang = UIImageView(image: app.kit.img("den\(c)1")); sang.contentMode = .scaleAspectFit
            quang(sang, UIColor(255, 220, 140), 0.8, dp(6))
            canh.addSubview(tat); canh.addSubview(sang); dens.append((tat, sang))
            if !calmG {
                let s = CAKeyframeAnimation(keyPath: "transform.scale"); s.values = [0.9, 1.12, 1]; s.keyTimes = [0, 0.6, 1]
                let o = CAKeyframeAnimation(keyPath: "opacity"); o.values = [0, 1, 1]; o.keyTimes = [0, 0.6, 1]
                let g = CAAnimationGroup(); g.animations = [s, o]; g.duration = 0.45; g.beginTime = now + 0.35 + Double(k) * 0.19; g.fillMode = .backwards
                g.timingFunction = CAMediaTimingFunction(name: .default)
                sang.layer.add(g, forKey: "batden")
            }
        }
        // năm đàn bay vào rồi lơ lửng (vao_ .7 s trễ .5 + k·.12 s; luon 1,7 s)
        for (k, c) in dan.enumerated() {
            let d = UIImageView(image: app.kit.img("dd\(c)1")); d.contentMode = .scaleAspectFit
            quang(d, UIColor(255, 236, 170), 0.9, dp(4.5))
            canh.addSubview(d); dds.append(d)
            if !calmG {
                let o = CABasicAnimation(keyPath: "opacity"); o.fromValue = 0; o.toValue = 1; o.duration = 0.7
                o.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 1.4, 0.4, 1); o.beginTime = now + 0.5 + Double(k) * 0.12; o.fillMode = .backwards
                d.layer.add(o, forKey: "vao")
                luon(d.layer, 1.7, tre: -Double(k) * 0.37)
            }
        }
        // 30 mảnh giấy màu rơi xoay (roi_, lặp mãi); Giảm chuyển động thì không có
        if !calmG {
            let M: [Int] = [0xFF6A5E, 0xFFD15C, 0x62A8FF, 0x6FD087, 0xC58BFF, 0xFF9A4D]
            let giay = CALayer(); giay.frame = CGRect(x: 0, y: 0, width: 1, height: 1); giay.zPosition = 5
            canh.layer.addSublayer(giay)
            canh.dat = { [weak giay, weak self] b in
                guard let self = self, let giay = giay, giay.sublayers == nil else { return }
                for k in 0..<30 {
                    let l = CALayer(); l.backgroundColor = UIColor(rgb: M[k % 6]).cgColor; l.cornerRadius = dp(2)
                    l.bounds = CGRect(x: 0, y: 0, width: dp(8), height: dp(13))
                    l.position = CGPoint(x: b.width * self.U(0.02, 0.96) + dp(4), y: -dp(14) + dp(6.5))
                    let dx = dp(self.U(-34, 34))
                    let a = CABasicAnimation(keyPath: "transform")
                    a.fromValue = NSValue(caTransform3D: CATransform3DIdentity)
                    a.toValue = NSValue(caTransform3D: CATransform3DRotate(CATransform3DMakeTranslation(dx, dp(370), 0), 620 * .pi / 180, 0, 0, 1))
                    a.duration = Double(self.U(1.9, 3.2)); a.repeatCount = .infinity
                    a.beginTime = l.convertTime(CACurrentMediaTime(), from: nil) + Double(self.U(0, 1.6))
                    l.add(a, forKey: "roi")
                    giay.addSublayer(l)
                }
            }
        }
        let tiep = { [weak self] in
            guard let self = self else { return }
            self.sfx("go"); self.app.showCard(nil); self.lanDauRaVuon()
        }
        var daBam = false
        let mot = { if !daBam { daBam = true; tiep() } }
        let card = Ui.card(Chu.T("mung"), [canh, Ui.text(19, bold: true, color: Ui.TEXT, center: true, Chu.T("mung5")),
                                           Ui.nut(Chu.T("tiep"), chinh: true) { mot() }])
        card.onBack = { mot() }
        app.showCard(card)
        sfx("chuong"); app.haptic("heavy")
        for (k, c) in dan.enumerated() { hen(0.35 + Double(k) * 0.19) { [weak self] in self?.sfx("on_\(c)", r: 1 + Float(k) * 0.06, g: 0.7) } }
    }

    /** gt: ẩn các nút trong lúc diễn cảnh lần đầu. */
    private func lopGT(_ gt: Bool) {
        for v in [vbot, vcaiDat, vluat] as [UIView] { v.isHidden = gt }
        khuAnGT = gt
        vkhu.isHidden = vtop.isHidden || gt
        vdau.isHidden = vkhu.isHidden
        cuonV.isScrollEnabled = !gt
    }

    private func lanDauRaVuon() {
        if vp != 0 { doiKhu(0, giu: true) }
        let G = Gt(du: pr.suong)
        vGT = G
        for k in 0..<min(DAY, app.levels.count) {
            let n = min(G.du, Progress.THUONG[pr.stars(k).clamped(0, 3)])
            G.du -= n
            vD[k] = DenAnim(i: k, t: -0.9 - CGFloat(k) * 0.5, s: 0, moi: true, hoa: pr.stars(k) >= 3, n: n)
        }
        lopGT(true)
        sHien = 0; ghiS(0)
        hienVgt()
        nutVuon()
        let khu = khus[0]
        khu.capNhatDen(); khu.veSang(); khu.veNha(); khu.capNhatO()
        cuonToi(art.V.choJ(2).y - 0.2, false)
    }

    private func buocGT(_ dt: CGFloat) {
        guard let G = vGT else { return }
        G.t += dt
        var het = true
        let khu = khus[0]
        for a in vD.values {
            let t0 = a.t
            a.t += dt
            a.s = GardenArt.ease((a.t - 0.85) / 0.56)
            func qua(_ q: CGFloat) -> Bool { t0 < q && a.t >= q }
            let c = choDen(a.i), m = art.mauDen(a.i)
            if qua(0.86) {
                sfx("on_\(COL[m % COL.count])", x: c.x); app.haptic("medium"); tia(0, c.x, c.y - 0.5, 30, m); nutVuon()
                if a.n > 0 { let n = a.n; bayGiot(0, c.x, c.y - 0.6, n, ve: true) { [weak self] in self?.sfx("suong"); G.den += n; self?.demSuong(G.den) } }
            }
            if a.t < 1.9 { het = false }
            if a.t > -0.1 && a.t < 2.2 { khu.dens[a.i]?.capNhat(); khu.capNhatSangDen(a.i, a.s) }
            if a.t > 0.5 && a.t < 2.3 { canhDen(a, khu) } else if a.t >= 2.3 && a.t - dt < 2.3 { khu.dens[a.i]?.hetCanh() }
        }
        if G.g >= 0 { khu.buocHang(0, 4, G.t - G.g) }
        if G.g < 0 {
            if !het { return }
            G.g = G.t
            sfx("chuong"); app.haptic("heavy"); bao(Chu.T("sangtron", ["g": goc(0)]), 2)
            for k in vD.keys { let c = choDen(k); tia(0, c.x, c.y - 0.6, 14, GardenArt.GOLD) }
            if G.du > 0 { bayGiot(0, 5, art.V.choJ(2).y - 0.8, G.du, ve: true) { [weak self] in self?.sfx("suong"); G.den = self?.pr.suong ?? 0; self?.demSuong(G.den) } }
            return
        }
        let q = G.t - G.g
        if q < 1.2 { khu.capNhatSangGoc(0, trongGoc(0)) }
        if G.buoc == 0 && q > 2.1 { G.buoc = 1; demSuong(pr.suong); vgtNo(true); naySo(); sfx("dat", g: 0.6) }
        if G.buoc == 1 && q > 2.9 { G.buoc = 2; veGoc() }
        if G.buoc == 2 && q > 3.8 { G.buoc = 3; quaTang(G) }
    }

    /** Tặng món rẻ nhất: món vào kho ngay, nên tắt máy lúc này vẫn còn quà. */
    private func quaTang(_ G: Gt?) {
        if let G = G, vGT !== G { return }
        vGT = nil; vD.removeAll()
        anVgt()
        lopGT(true)
        pr.vi.put("vv", 1); pr.vi.j("co").put(QUA, 1); pr.save()
        sHien = pr.suong; ghiS(sHien); nutVuon()
        let khu = khus[0]
        khu.veSang(); khu.veNha(); khu.capNhatO()
        for d in khus { d.capNhatDen() }
        let mon = UIImageView(image: art.anhNho(QUA)); mon.contentMode = .scaleAspectFit
        var dd = [UIImageView]()
        // .hqua cao 210, món cao 176; màn thấp (≤ 700) thì 170 và 140
        let thap = Dp.man.height / dp(1) <= 700, mh = dp(thap ? 140 : 176)
        let hinh = oCanh(thap ? 170 : 210) { v, b in
            v.viewWithTag(77)?.bounds = CGRect(x: 0, y: 0, width: b.height * 1.6 * 1.1, height: b.height * 1.6 * 1.1)
            v.viewWithTag(77)?.center = CGPoint(x: b.midX, y: b.midY)
            mon.bounds = CGRect(x: 0, y: 0, width: mh, height: mh); mon.center = CGPoint(x: b.midX, y: b.midY)
            // bốn đàn ở hai bên (.qdd của web): trái 7% / 17% / 71% / 81%, trên 56% / 13% / 13% / 56%, cao 44
            let L: [CGFloat] = [0.07, 0.17, 0.71, 0.81], T: [CGFloat] = [0.56, 0.13, 0.13, 0.56]
            for (k, d) in dd.enumerated() {
                let dw = dp(44) * (d.image.map { $0.size.width / max(1, $0.size.height) } ?? 0.6)
                d.bounds = CGRect(x: 0, y: 0, width: dw, height: dp(44)); d.center = CGPoint(x: b.width * L[k] + dp(44) * 0.285, y: b.height * T[k] + dp(22))
            }
        }
        hinh.nenTron([0x3B4FA6, 0x1B2460, 0x10163F], [0, 0.6, 1], tam: CGPoint(x: 0.5, y: 0.5))
        quang(mon, UIColor(0, 0, 0), 0.45, dp(7), dy: dp(10))
        hinh.addSubview(mon)
        for (k, c) in ["r", "b", "y", "g"].enumerated() {
            let d = UIImageView(image: app.kit.img("dd\(c)1")); d.contentMode = .scaleAspectFit
            quang(d, UIColor(255, 236, 170), 0.9, dp(4.5))
            hinh.addSubview(d); dd.append(d)
            luon(d.layer, 1.6, tre: -Double(k) * 0.43)   // lơ lửng 1,6 s, mỗi con lệch nhịp .43 s
        }
        // món rơi từ trên xuống, bật nhẹ quá đà (quaroi .75 s, trễ .15 s)
        if !calmG {
            let a = CABasicAnimation(keyPath: "transform")
            a.fromValue = NSValue(caTransform3D: CATransform3DScale(CATransform3DMakeTranslation(0, -mh, 0), 0.5, 0.5, 1)); a.toValue = NSValue(caTransform3D: CATransform3DIdentity)
            let o = CABasicAnimation(keyPath: "opacity"); o.fromValue = 0; o.toValue = 1
            let g = CAAnimationGroup(); g.animations = [a, o]; g.duration = 0.75; g.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 1.5, 0.4, 1)
            g.beginTime = CACurrentMediaTime() + 0.15; g.fillMode = .backwards
            mon.layer.add(g, forKey: "quaroi")
        }
        var daBam = false
        let mot = { [weak self] in
            guard let self = self, !daBam else { return }
            daBam = true
            self.sfx("go"); self.app.showCard(nil); self.datQua()
        }
        let card = Ui.card(Chu.T("qua"), [hinh, Ui.text(19, bold: true, color: Ui.TEXT, center: true, Progress.DOK[QUA]?.ten ?? QUA),
                                          Ui.text(14, bold: true, color: Ui.SOFT, center: true, Chu.T("quachu")),
                                          Ui.nut(Chu.T("trangtri"), chinh: true) { mot() }])
        card.onBack = { mot() }
        app.showCard(card)
        sfx("dau"); app.haptic("medium")
    }

    /** Bàn tay chỉ: chạm ô đất → món tặng hiện sẵn ở ô đó → chạm nút Đặt. Ô đất nào đang trống cũng được. */
    private func datQua() {
        lopGT(false)
        if vp != 0 { doiKhu(0, giu: true) }
        vHD = "o"
        moTrang()
        let ds = oKhu().filter { pr.moO($0) && pr.monO($0) == nil }
        oHD = ds[safe: 1] ?? ds.first ?? 0
        cuonToi(art.V.oDat[oHD % 12].y, true, dp(150) + safeAreaInsets.bottom)
    }

    private func chamHD(_ o: Int) {
        if vHD == "cho" { return }
        if !pr.moO(o) { app.haptic("rigid"); return }
        oHD = o; chonO(o); chonMon(QUA, im: false); vHD = "dat"
    }

    private func xongHD() {
        vHD = "cho"
        pr.vi.put("vv", 2); pr.save()
        hen(1.5) { [weak self] in
            guard let self = self, self.vHD == "cho" else { return }
            self.vHD = nil
            if !self.dangSua { return }
            self.dongTrang(); self.nutChoi()
            self.nhanLai(nhip: false)
            self.bao(Chu.T("daco", ["t": Progress.DOK[self.QUA]?.ten ?? self.QUA]), 2.4)
            self.hen(3.2) { [weak self] in self?.app.moiNhac() }   // phần giới thiệu vườn vừa xong: mời bật lời nhắc
            self.hen(1.5) { [weak self] in
                guard let self = self, !self.dangSua, self.vA == nil else { return }
                self.cuonToi(self.art.V.choJ(max(0, self.toi()) % self.VM).y - 1.2, true)
            }
        }
    }

    // ---------- F54: mời ra vườn trang trí sau khi thắp trọn một góc ----------
    private final class Keo { let k: Int; let p: Int; var buoc = "cho"; init(k: Int, p: Int) { self.k = k; self.p = p } }
    private var keoK: Keo?
    /** Ô bàn tay đang chỉ (lúc mời trang trí). */
    private var tayO = -1
    /** Bàn tay chỉ nút Chơi tới lúc này (giây của dongHo). */
    private var tayChoiHet: CGFloat = 0

    /** Chờ cảnh góc sáng trọn chạy xong (vA, vGT rảnh 3 nhịp 150 ms) rồi mới mở Trang trí. */
    private func choVuon(_ K: Keo, _ n: Int = 0) {
        hen(0.15) { [weak self] in
            guard let self = self, self.keoK === K else { return }
            if self.vA != nil || self.vGT != nil { self.choVuon(K, 0); return }
            if n + 1 < 3 { self.choVuon(K, n + 1); return }
            self.batDauKeo(K)
        }
    }
    private func batDauKeo(_ K: Keo) {
        if vp != K.p { doiKhu(K.p.clamped(0, VSO - 1), giu: false) }
        K.buoc = "trang"
        guard let o = moTrang(K.k % 4) else { ketKeo(); return }
        tayO = o
    }
    private func ketKeo() {
        if keoK == nil { return }
        keoK = nil; tayO = -1
        if dangSua { dongTrang0() }
        nutChoi()
        let t = toi()
        let sang = { [weak self] in
            guard let self = self else { return }
            self.nhanLai(nhip: true)
            self.hen(0.7) { [weak self] in guard let self = self, !self.dangSua else { return }; self.tayChoiHet = self.dongHo + 5.2 }
        }
        if t >= 0 && t / VM != vp { doiKhuMo(t / VM); hen(0.28) { sang() } }
        else { if t >= 0 { cuonToi(art.V.choJ(t % VM).y - 1.2, true) }; sang() }
    }
    /** Nút Trang trí và nút Chơi nảy lên; nhip: nút Chơi phập phồng 3 nhịp. */
    private func nhanLai(nhip: Bool) {
        layoutIfNeeded()
        for (j, v) in [vtrangKhung, vchoi as UIView].enumerated() {
            v.layer.removeAllAnimations()
            v.alpha = 0; v.transform = CGAffineTransform(translationX: 0, y: dp(26)).scaledBy(x: 0.7, y: 0.7)
            UIView.animate(withDuration: 0.6, delay: Double(j) * 0.15, usingSpringWithDamping: 0.55, initialSpringVelocity: 0.8, options: [.allowUserInteraction]) {
                v.alpha = 1; v.transform = .identity
            }
        }
        guard nhip else { return }
        func dap(_ n: Int) {
            if n >= 3 { return }
            UIView.animate(withDuration: 0.55, delay: 0, options: [.curveEaseInOut, .allowUserInteraction], animations: {
                self.vchoi.transform = CGAffineTransform(scaleX: 1.05, y: 1.05)
            }) { _ in
                UIView.animate(withDuration: 0.55, delay: 0, options: [.curveEaseInOut, .allowUserInteraction], animations: { self.vchoi.transform = .identity }) { _ in dap(n + 1) }
            }
        }
        hen(0.9) { dap(0) }
    }

    // ---------- bàn tay chỉ ----------
    private func buocTay() {
        let h: String?
        if let x = vHD { h = x }
        else if keoK?.buoc == "trang" && dangSua && oChon < 0 && tayO >= 0 { h = "keo" }
        else if !dangSua && dongHo < tayChoiHet && vGT == nil { h = "choi" }
        else { h = nil }
        guard let h = h, h == "o" || h == "dat" || h == "keo" || h == "choi", let tay = tayV.image else { if !tayV.isHidden { tayV.isHidden = true }; return }
        let px: CGFloat, py: CGFloat
        if h == "o" || h == "keo" {
            let j = (h == "o" ? oHD : tayO) % 12
            px = sx(art.V.oDat[j].x) - dp(6); py = sy(art.V.oDat[j].y) - dp(27)
        } else if h == "choi" {
            let r = vchoi.convert(vchoi.bounds, to: self)
            px = r.minX + r.width * 0.42; py = r.minY + r.height * 0.40
        } else {
            if sdat.isHidden { tayV.isHidden = true; return }
            let r = sdat.convert(sdat.bounds, to: self)
            px = r.minX + r.width * 0.74; py = r.minY + r.height * 0.46
        }
        let hh = dp(84), ww = hh * tay.size.width / max(1, tay.size.height)
        let k = 0.5 - 0.5 * cos(time * 6.283)
        tayV.isHidden = false
        tayV.bounds = CGRect(x: 0, y: 0, width: ww, height: hh)
        tayV.center = CGPoint(x: px + dp(6) * k + ww / 2, y: py + dp(12) * k + hh / 2)
        tayV.transform = CGAffineTransform(rotationAngle: -24 * .pi / 180)
    }

    // ---------- cảnh thắp đèn màn vừa thắng ----------
    /** Kết thúc ngay cảnh đèn đang diễn (đổi khu, mở trang trí): đèn về trạng thái cuối. */
    private func ketVA() {
        guard let a = vA else { return }
        vA = nil
        let k = khus[(a.i / VM).clamped(0, VSO - 1)]
        k.dens[a.i]?.hetCanh(); k.buocHang(0, 0, -1)
        langDen(a.i / VM)
        demSuong(pr.suong)
    }
    /** Vẽ lại toàn bộ khu p theo tiến độ hiện tại. */
    private func langDen(_ p: Int) {
        guard p >= 0, p < khus.count else { return }
        let k = khus[p]
        k.veSang(); k.veNha(); k.capNhatDen(); k.capNhatO()
    }

    private func buocDen(_ dt: CGFloat) {
        guard let a = vA else { return }
        let t0 = a.t
        a.t += dt
        func qua(_ q: CGFloat) -> Bool { t0 < q && a.t >= q }
        let p = (a.i / VM).clamped(0, VSO - 1)
        let khu = khus[p]
        let c = choDen(a.i), m = art.mauDen(a.i)
        let caKhu = a.moi && a.goc >= 0 && soXongV(p) == VM
        if caKhu && huyChuong == nil && qua(0.86) { batHuyChuong(p, tu: 0.86) }
        a.s = a.moi ? GardenArt.ease((a.t - 0.85) / 0.56) : 1
        if a.moi && a.t > 0.8 && a.t < 2.0 { khu.dens[a.i]?.capNhat(); khu.capNhatSangDen(a.i, a.s) }
        canhDen(a, khu)
        if a.goc >= 0 && p == vp && !caKhu { khu.buocHang((a.goc % 4) * 5, a.i % 5, a.t - 1.6) }
        if qua(0.86), let th = a.th, th.n > 0 {
            let n = th.n
            bayGiot(p, c.x, c.y - 0.6, n, ve: true) { [weak self] in guard let self = self else { return }; self.sfx("suong"); self.demSuong(self.sHien + n) }
        }
        if a.moi && qua(0.86) { sfx("on_\(COL[m % COL.count])", x: c.x); app.haptic("medium"); tia(p, c.x, c.y - 0.5, 34, m) }
        if a.hoa && qua(1.2) { sfx("dau", x: c.x) }
        if a.goc >= 0 {
            if qua(1.6) {
                sfx("chuong"); app.haptic("heavy")
                if !caKhu { bao(Chu.T("sangtron", ["g": goc(a.goc)]), 2.6) }
                if let th = a.th, th.vung > 0 {
                    let v = th.vung
                    bayGiot(p, 5, art.V.choJ(a.goc % 4 * 5).y - 1.6, v, ve: true) { [weak self] in guard let self = self else { return }; self.sfx("suong"); self.demSuong(self.sHien + v) }
                }
                for k in 0..<5 { let q = choDen(a.goc * 5 + k); tia(p, q.x, q.y - 0.6, 12, GardenArt.GOLD) }
                // 21/12: chùm nổ trongGocVe của lớp LOP bỏ, thay bằng ánh chạy qua hàng (buocHang); cả khu sáng trọn vẫn còn caVuonVe
                if p == vp, lopV != nil, soXongV(p) == VM { let r = vungNhin(); hen(0.6) { [weak self] in guard let self = self, self.vp == p else { return }; self.lopV?.caVuonVe(y0: r.0, y1: r.1) } }
            }
            if a.t > 1.45 && a.t < 2.6 { khu.capNhatSangGoc(a.goc % 4, trongGoc(a.goc)) }
        }
        if a.o >= 0 && qua(2.0) {
            let q = art.V.oDat[a.o % 12]
            tia(p, q.x, q.y - 0.1, 18, GardenArt.GOLD)
            if a.goc < 0 { bao(Chu.T("themo"), 2.2) }
        }
        if a.t > 2.7 {
            vA = nil
            khu.dens[a.i]?.hetCanh(); khu.buocHang(0, 0, -1)
            nutVuon(); demSuong(pr.suong); nutTrang()
            langDen(p)
            let t = toi()
            if a.moi && t >= 0 {
                if t / VM == vp { cuonToi(art.V.choJ(t % VM).y - 1.2, true) }
            }
        }
    }

    /** Số sao trước lần thắng (WinInfo chưa mang oldStars): thắng lần đầu 0; lên 3 sao thì 1 hoặc 2 (lấy 2 nếu thắng 3 sao lần này,
        tức sao thứ ba là sao mới); không đổi thì bằng số sao hiện có. */
    static func saoCu(_ th: WinInfo) -> Int { th.old }
    /** Mỗi khung của đèn đang diễn cảnh: đom đóm mang lửa tới, loé, đốm lửa lượn quanh, sao nảy, tia sao (gardenFlash / lanternOrbit8 / gardenStars / gardenFanfare). */
    private func canhDen(_ a: DenAnim, _ khu: GardenKhu) {
        guard let d = khu.dens[a.i] else { return }
        // chỗ trống phía trên đèn (ô) tính từ mép dưới thanh khu: tia sao bay thấp lại khi đèn sát mép trên
        let q = choDen(a.i)
        let space = (sy(q.y - 0.5) - (vGT != nil ? 0 : mapHead())) / vu
        d.buocCanh(a.t, lift: ((space - 0.13) / 1.06).clamped(0, 1), tren: space, moi: a.moi)
        if !calmG && !dangSua && khu.p == vp { d.soV.nay(a.t, old: a.old, n: pr.stars(a.i)) }
    }
    /** Cảnh chơi lại (vR): đồng hồ riêng, hết sau 2 giây. */
    private func buocLai(_ dt: CGFloat) {
        guard let a = vR else { return }
        a.t += dt
        let p = (a.i / VM).clamped(0, VSO - 1)
        if p != vp || dangSua || vA != nil { vR = nil; khus[p].dens[a.i]?.hetCanh(); return }
        if a.t > 2.52 { vR = nil; khus[p].dens[a.i]?.hetCanh(); return }
        canhDen(a, khus[p])
    }

    // ---------- cả khu đủ 20 đèn: huy chương, vệt vàng, mở khu kế (gardenFinish 22/12) ----------
    /** t: đồng hồ của cảnh thắng (đèn bật lúc .86). */
    private final class Huy { let p: Int; var t: CGFloat; let v: GardenHuyChuong; var chuyen = false; init(_ p: Int, _ t: CGFloat, _ v: GardenHuyChuong) { self.p = p; self.t = t; self.v = v } }
    private var huyChuong: Huy?
    private func batHuyChuong(_ p: Int, tu t: CGFloat) {
        boHuyChuong()
        let v = GardenHuyChuong(so: "\(VM)/\(VM)", ten: Chu.at("tg", p * 2 % 10))
        v.layer.zPosition = 3; v.alpha = 0
        addSubview(v); datHuyChuong(v)
        huyChuong = Huy(p, t, v)
    }
    private func datHuyChuong(_ v: GardenHuyChuong) {
        let w = bounds.width * 0.44, W = max(dp(172), min(w, dp(260)))
        dat(v, CGRect(x: (bounds.width - W) / 2, y: safeAreaInsets.top + dp(6), width: W, height: dp(50)))
    }
    private func boHuyChuong() { guard let h = huyChuong else { return }; huyChuong = nil; h.v.removeFromSuperview(); khus[h.p].buocQuet(-1); khuNut.forEach { $0.boMo() } }
    private func buocHuyChuong(_ dt: CGFloat) {
        guard let h = huyChuong else { return }
        let t0 = h.t; h.t += dt
        func qua(_ q: CGFloat) -> Bool { t0 < q && h.t >= q }
        if dangSua { boHuyChuong(); return }
        let ke = h.p + 1
        if qua(1.47) {
            h.v.alpha = 1
            if !calmG {
                let a = CAKeyframeAnimation(keyPath: "transform"); a.keyTimes = [0, 0.64, 1]
                a.values = [(CGFloat(5), CGFloat(0.84)), (-1, 1.06), (0, 1)].map { NSValue(caTransform3D: CATransform3DScale(CATransform3DMakeTranslation(0, dp($0.0), 0), $0.1, $0.1, 1)) }
                let o = CABasicAnimation(keyPath: "opacity"); o.fromValue = 0; o.toValue = 1; o.duration = 0.2
                a.duration = 0.34; a.timingFunction = CAMediaTimingFunction(name: .easeOut)
                h.v.layer.add(a, forKey: "nay"); h.v.layer.add(o, forKey: "hien")
            }
        }
        if h.p == vp { khus[h.p].buocQuet(h.t - 1.58) }
        if qua(2.59) {
            sfx("suong")
            if soXong() >= app.levels.count { h.v.dat(so: "\(app.levels.count)/\(app.levels.count)", ten: Chu.T("xonghet")) }
            else if ke < VSO, soXongV(ke) < VM { h.v.dat(so: Chu.T("damo"), ten: Chu.at("tg", ke * 2 % 10)); nutVuon(); khuNut[safe: ke]?.mo_(calm: calmG) }
        }
        if !h.chuyen && h.t >= 3.6 && vA == nil && h.t < 6 {
            h.chuyen = true
            let t = toi()
            if t >= 0 && t / VM != vp && vHD == nil && keoK == nil { doiKhuMo(t / VM) }
        }
        if h.t >= 4.74 { h.v.alpha = max(0, 1 - (h.t - 4.74) / 0.30) }
        if h.t >= 5.04 { boHuyChuong() }
    }

    // ---------- vòng lặp khung hình ----------
    private var link: CADisplayLink?
    private var lastT: CFTimeInterval = 0

    private func batVong() {
        guard link == nil else { return }
        let l = CADisplayLink(target: GardenNhip(self), selector: #selector(GardenNhip.tick(_:)))
        l.add(to: .main, forMode: .common)
        link = l; lastT = 0
    }
    private func tatVong() { link?.invalidate(); link = nil }

    #if DEBUG
    /** Bản thử -doVuon 1: bỏ 2 giây đầu, đo 6 giây khung hình của vườn, ghi một dòng vào Documents/fps-vuon.txt. */
    private var doBD: CFTimeInterval = 0, doT0: CFTimeInterval = 0, doN = 0, doMax: CFTimeInterval = 0, doXong = false
    private func doKhung(_ l: CADisplayLink) {
        guard !doXong, lastT > 0, UserDefaults.standard.bool(forKey: "doVuon") else { return }
        if doBD == 0 { doBD = l.timestamp }
        if l.timestamp - doBD < 2 { return }
        if doT0 == 0 { doT0 = l.timestamp; return }
        doN += 1; doMax = max(doMax, l.timestamp - lastT)
        guard l.timestamp - doT0 >= 6 else { return }
        doXong = true
        let fps = Double(doN) / (l.timestamp - doT0)
        let dong = String(format: "%@ | khu %d | vườn | %.1f khung/giây | khung chậm nhất %.1f ms | tia %d\n", ISO8601DateFormatter().string(from: Date()), vp + 1, fps, doMax * 1000, vTia.count)
        if let d = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first {
            let f = d.appendingPathComponent("fps-vuon.txt")
            if let h = try? FileHandle(forWritingTo: f) { h.seekToEndOfFile(); h.write(dong.data(using: .utf8)!); h.closeFile() } else { try? dong.write(to: f, atomically: true, encoding: .utf8) }
        }
        print("FPS VUON", dong)
    }
    #endif

    fileprivate func nhip(_ l: CADisplayLink) {
        #if DEBUG
        doKhung(l)
        #endif
        let dt = lastT == 0 ? 1.0 / 60 : min(0.05, l.timestamp - lastT)
        lastT = l.timestamp
        buocKhung(CGFloat(dt))
    }

    private func buocKhung(_ dt: CGFloat) {
        guard khungNen.W > 0 else { return }
        time += dt; dongHo += dt
        buocDen(dt)
        buocLai(dt)
        buocGT(dt)
        buocHuyChuong(dt)
        buocGiot()
        buocTia(dt)
        buocTay()
        buocLop(dt)
    }

    // ---------- lớp hiệu ứng LOP (LopVuon.kt của bản Android) ----------
    /** Phần khu động đang nhìn thấy, tính theo ô vườn. */
    private func vungNhin() -> (CGFloat, CGFloat) {
        let y0 = (cuon - voy) / vu
        return (y0, y0 + bounds.height / max(1, vu))
    }
    private func buocLop(_ dt: CGFloat) {
        guard let l = lopV, l.ok, vu > 0 else { return }
        let r = vungNhin()
        // quầng và nhịp thở của đèn do GardenDen vẽ (22/12), lớp hạt chỉ còn hạt nền và hạt ở nhà
        l.view.isHidden = truotCu != nil
        l.buocVuon(Float(dt), y0: r.0, y1: r.1, nha: art.V.nha, den: [], calm: calmG)
        l.ve(cs: vu, ox: vox, oy: voy - cuon)
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil { batVong() }
        else { tatVong(); daDong = true; demTimer?.invalidate() }
    }

    // ---------- giao tiếp với bộ điều khiển ----------
    /** Nút Back: true nếu đã xử lý trong vườn (đóng bảng trang trí...). */
    func onBack() -> Bool {
        if vGT != nil || vHD != nil { return true }
        if dangSua { if oChon >= 0 { chonO(-1) } else { dongTrang() }; return true }
        return false
    }

    /** Đọc lại chữ sau khi đổi ngôn ngữ. */
    func refreshTexts() {
        datChu()
        nutChoi()
        nutVuon()
        if dangSua { let o = oChon, k = xemDo; chonO(o); if !k.isEmpty { chonMon(k, im: true) } }
        setNeedsLayout()
    }
}

/** Giữ yếu GardenScreen cho CADisplayLink (display link giữ chặt target). */
private final class GardenNhip: NSObject {
    weak var s: GardenScreen?
    init(_ s: GardenScreen) { self.s = s }
    @objc func tick(_ l: CADisplayLink) { if let s = s { s.nhip(l) } else { l.invalidate() } }
}

/** Ô cảnh trong bảng chúc mừng / quà tặng: nền tròn xanh đêm bo góc; các ảnh con xếp trong xep. */
final class GardenCanh: UIView {
    private let xep: (UIView, CGRect) -> Void
    private let nen = CAGradientLayer()
    /** Gọi một lần khi đã có cỡ (dựng lớp cần biết cỡ, như giấy màu). */
    var dat: ((CGRect) -> Void)?
    /** Nền tròn toả tới góc xa nhất (radial-gradient circle của web): tâm theo tỉ lệ khung. */
    private var tam = CGPoint(x: 0.5, y: 0.5)
    init(_ xep: @escaping (UIView, CGRect) -> Void) {
        self.xep = xep
        super.init(frame: .zero)
        clipsToBounds = true
        layer.cornerRadius = dp(16)
        nen.type = .radial
        nen.colors = [UIColor(rgb: 0x2E3678).cgColor, UIColor(rgb: 0x131A46).cgColor]
        nen.startPoint = CGPoint(x: 0.5, y: 0.5); nen.endPoint = CGPoint(x: 1.1, y: 1.1)
        layer.addSublayer(nen)
    }
    required init?(coder: NSCoder) { fatalError() }
    /** Đổi nền: các màu (0xRRGGBB) ở các mốc, tâm theo tỉ lệ khung. */
    func nenTron(_ mau: [Int], _ moc: [NSNumber], tam: CGPoint) {
        nen.colors = mau.map { UIColor(rgb: $0).cgColor }; nen.locations = moc; self.tam = tam
        nen.startPoint = tam; setNeedsLayout()
    }
    override func layoutSubviews() {
        super.layoutSubviews()
        nen.frame = bounds
        if nen.locations != nil, bounds.width > 1, bounds.height > 1 {
            let dx = max(tam.x, 1 - tam.x) * bounds.width, dy = max(tam.y, 1 - tam.y) * bounds.height, r = hypot(dx, dy)
            nen.endPoint = CGPoint(x: tam.x + r / bounds.width, y: tam.y + r / bounds.height)
        }
        xep(self, bounds)
        if bounds.width > 1, let d = dat { dat = nil; d(bounds) }
    }
}

/** Nút dưới của khu vườn và nút của bảng trang trí (22/12): mặt màu như nút trên các bảng, không biểu tượng; có thể kèm giá hạt sương.
    Kiểu 0 vàng, 1 tím, 2 vàng kèm giá, 3 thiếu hạt (mờ). */
final class GardenGoBtn: UIControl {
    private let nen = NutNen(.vang)
    let chu = UILabel()
    private let giot = UIImageView()
    private let gia = UILabel()
    private let on: () -> Void

    init(_ art: GardenArt, on: @escaping () -> Void) {
        self.on = on
        super.init(frame: .zero)
        for v in [nen, chu, giot, gia] as [UIView] { v.isUserInteractionEnabled = false; addSubview(v) }
        chu.font = Ui.font(19); chu.numberOfLines = 1; chu.textAlignment = .center; chu.lineBreakMode = .byTruncatingTail
        chu.adjustsFontSizeToFitWidth = true; chu.minimumScaleFactor = 0.6; chu.baselineAdjustment = .alignCenters
        gia.font = Ui.font(18)
        giot.image = art.giot; giot.contentMode = .scaleAspectFit
        isAccessibilityElement = true; accessibilityTraits = .button
        addTarget(self, action: #selector(bam), for: .touchUpInside)
        kieu(0, nil)
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func bam() { on() }
    override var isHighlighted: Bool {
        didSet {
            if isHighlighted == oldValue { return }
            nen.nhan = isHighlighted
            transform = isHighlighted ? CGAffineTransform(translationX: 0, y: 2).scaledBy(x: 0.985, y: 0.985) : .identity
        }
    }

    func kieu(_ k: Int, _ g: Int?) {
        nen.kieu = k == 1 ? .tim : .vang; nen.tat = k == 3
        let c = UIColor(hex: k == 1 ? "#FFF8DF" : k == 3 ? "#3A3340" : "#58250E"), b = UIColor(hex: k == 1 ? "#372457" : k == 3 ? "#A79F9A" : "#FFECAA")
        for l in [chu, gia] { l.textColor = c; Ui.shadow(l, b, dy: dp(1)) }
        giot.isHidden = g == nil; gia.isHidden = g == nil
        gia.text = g.map { "\($0)" } ?? ""
        giot.alpha = k == 3 ? 0.6 : 1
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        nen.frame = bounds
        let cs = chu.sizeThatFits(CGSize(width: dp(600), height: bounds.height))
        gia.sizeToFit()
        let gw = gia.isHidden ? 0 : dp(6) + dp(22) + gia.bounds.width
        let cw = min(ceil(cs.width), max(dp(30), bounds.width - dp(20) - gw)), ch = min(ceil(cs.height), bounds.height - dp(8))
        var x = (bounds.width - cw - gw) / 2
        let my = (bounds.height - Nut.GO) / 2
        chu.frame = CGRect(x: x, y: my - ch / 2, width: cw, height: ch); x += cw
        if !gia.isHidden {
            giot.frame = CGRect(x: x + dp(6), y: my - dp(11), width: dp(22), height: dp(22))
            gia.frame = CGRect(x: x + dp(28), y: my - gia.bounds.height / 2, width: gia.bounds.width, height: gia.bounds.height)
        }
    }
}

/** Nền bảng trang trí: xanh đêm đổ dọc, viền vàng mảnh, bo hai góc trên, bóng hắt lên. */
final class GardenBang: UIView {
    private let g = CAGradientLayer(), v = CAShapeLayer()
    init() {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        g.colors = [DuongTG.hx("#28375e"), DuongTG.hx("#101936")]
        g.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        v.fillColor = nil; v.strokeColor = DuongTG.hx("#ffda8bb8"); v.lineWidth = 1
        layer.addSublayer(g); layer.addSublayer(v)
        layer.shadowColor = DuongTG.hx("#03051b"); layer.shadowOpacity = 0.5; layer.shadowRadius = 14; layer.shadowOffset = CGSize(width: 0, height: -10)
    }
    required init?(coder: NSCoder) { fatalError() }
    override func layoutSubviews() {
        super.layoutSubviews()
        let r = dp(30), b = bounds.insetBy(dx: 0.5, dy: 0.5)
        CATransaction.begin(); CATransaction.setDisableActions(true)
        g.frame = bounds; g.cornerRadius = r; v.frame = bounds
        let p = CGMutablePath()
        p.move(to: CGPoint(x: b.minX, y: b.maxY + 2)); p.addLine(to: CGPoint(x: b.minX, y: b.minY + r))
        p.addArc(tangent1End: CGPoint(x: b.minX, y: b.minY), tangent2End: CGPoint(x: b.minX + r, y: b.minY), radius: r)
        p.addArc(tangent1End: CGPoint(x: b.maxX, y: b.minY), tangent2End: CGPoint(x: b.maxX, y: b.minY + r), radius: r)
        p.addLine(to: CGPoint(x: b.maxX, y: b.maxY + 2))
        v.path = p
        layer.shadowPath = UIBezierPath(roundedRect: bounds, byRoundingCorners: [.topLeft, .topRight], cornerRadii: CGSize(width: r, height: r)).cgPath
        CATransaction.commit()
    }
}

/** Huy chương "20/20" trên cùng lúc cả khu vừa sáng trọn, sau đó báo khu vừa mở: dòng vàng 21 giữa hai sao, dòng nhỏ 14 bên dưới. */
final class GardenHuyChuong: UIView {
    private let tren = UILabel(), duoi = UILabel(), sao = [UIImageView(), UIImageView()]
    init(so: String, ten: String) {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        tren.font = UIFont.systemFont(ofSize: dp(21), weight: .black); tren.textColor = UIColor(hex: "#ffdf84")
        duoi.font = UIFont.systemFont(ofSize: dp(14), weight: .heavy); duoi.textColor = UIColor(hex: "#fff4d4")
        for l in [tren, duoi] {
            l.textAlignment = .center; l.adjustsFontSizeToFitWidth = true; l.minimumScaleFactor = 0.6
            l.layer.shadowColor = UIColor(hex: "#0b1434").cgColor; l.layer.shadowOpacity = 1; l.layer.shadowRadius = dp(2); l.layer.shadowOffset = CGSize(width: 0, height: dp(1))
            addSubview(l)
        }
        for s in sao { s.contentMode = .scaleToFill; addSubview(s) }
        dat(so: so, ten: ten)
    }
    required init?(coder: NSCoder) { fatalError() }
    func dat(so: String, ten: String) { tren.text = so; duoi.text = ten; accessibilityLabel = "\(so) \(ten)"; setNeedsLayout() }
    override func layoutSubviews() {
        super.layoutSubviews()
        let S = dp(20), P = SaoVe.le(S), w = min(ceil(tren.sizeThatFits(CGSize(width: 999, height: 99)).width), bounds.width - 2 * (S + dp(8)))
        tren.frame = CGRect(x: (bounds.width - w) / 2, y: 0, width: w, height: dp(28))
        for (k, s) in sao.enumerated() {
            s.image = SaoVe.anh(S, 1)
            let cx = bounds.width / 2 + (k == 0 ? -1 : 1) * (w / 2 + dp(6) + S / 2)
            s.frame = CGRect(x: cx - S / 2 - P, y: dp(14) - S / 2 - P, width: S + 2 * P, height: S + 2 * P)
        }
        duoi.frame = CGRect(x: 0, y: dp(29), width: bounds.width, height: dp(19))
    }
}

/** Một món trong cửa hàng trang trí: ảnh, tên (tối đa 2 dòng), trạng thái (đang ở đây / ô khác / trong kho) hoặc giá. */
final class GardenTheMon: UIControl {
    let k: String
    private let nenL = CAShapeLayer()
    var chon = false { didSet { if chon != oldValue { setNeedsLayout() } } }

    init(_ s: GardenScreen, _ d: Mon, o: Int) {
        k = d.k
        super.init(frame: .zero)
        let pr = s.pr
        let co = pr.coMon(s.vp, d.k)
        let ow = pr.dangO(s.vp, d.k)
        let dat = !co && pr.suong < d.gia
        layer.addSublayer(nenL)
        let anh = UIImageView(image: s.art.anhNho(d.k)); anh.contentMode = .scaleAspectFit; anh.alpha = dat ? 0.72 : 1; anh.tag = 1
        let ten = Ui.text(13.5, bold: true, color: UIColor(rgb: 0xFFF1CD), center: true, d.ten); ten.numberOfLines = 2; ten.tag = 2
        ten.adjustsFontSizeToFitWidth = true; ten.minimumScaleFactor = 0.75
        addSubview(anh); addSubview(ten)
        if co {
            let l = Ui.text(13, bold: true, color: UIColor(rgb: 0x82EFBA), center: true, Chu.T(ow == o ? "oday" : ow >= 0 ? "okhac" : "kho_"))
            l.numberOfLines = 1; l.adjustsFontSizeToFitWidth = true; l.minimumScaleFactor = 0.7; l.tag = 3
            addSubview(l)
        } else {
            let g = UIImageView(image: s.art.giot); g.contentMode = .scaleAspectFit; g.tag = 4
            let l = Ui.text(15, bold: true, color: dat ? UIColor(rgb: 0x8C95BF) : UIColor(rgb: 0xD4E5FF), "\(d.gia)"); l.numberOfLines = 1; l.tag = 5
            addSubview(g); addSubview(l)
        }
        for v in subviews { v.isUserInteractionEnabled = false }
        isAccessibilityElement = true; accessibilityTraits = .button; accessibilityLabel = d.ten
    }
    required init?(coder: NSCoder) { fatalError() }
    override var isHighlighted: Bool { didSet { transform = isHighlighted ? CGAffineTransform(scaleX: 0.96, y: 0.96) : .identity } }

    override func layoutSubviews() {
        super.layoutSubviews()
        let w = bounds.width
        CATransaction.begin(); CATransaction.setDisableActions(true)
        nenL.frame = bounds
        nenL.path = UIBezierPath(roundedRect: bounds.insetBy(dx: dp(1.5), dy: dp(1.5)), cornerRadius: dp(18)).cgPath
        nenL.fillColor = UIColor(rgb: chon ? 0x483459 : 0x101C3C).cgColor
        nenL.strokeColor = UIColor(rgb: chon ? 0xFFCF6E : 0x485988).cgColor
        nenL.lineWidth = chon ? dp(2) : 1
        CATransaction.commit()
        viewWithTag(1)?.frame = CGRect(x: (w - dp(88)) / 2, y: dp(4), width: dp(88), height: dp(84))
        viewWithTag(2)?.frame = CGRect(x: dp(4), y: dp(88), width: w - dp(8), height: dp(34))
        viewWithTag(3)?.frame = CGRect(x: dp(4), y: dp(122), width: w - dp(8), height: dp(18))
        if let l = viewWithTag(5) as? UILabel, let g = viewWithTag(4) {
            l.sizeToFit()
            let tw = dp(17) + dp(2) + l.bounds.width
            g.frame = CGRect(x: (w - tw) / 2, y: dp(122), width: dp(17), height: dp(17))
            l.frame = CGRect(x: (w - tw) / 2 + dp(19), y: dp(121), width: l.bounds.width, height: dp(19))
        }
    }
}

/** Nút một khu trên thanh năm khu (bản 21/12): mặt tròn xanh đêm có ánh trong, ảnh đảo 86% có bóng, khoá khi chưa tới (mặt sẫm, ảnh xám tối);
    khu đang xem: viền vàng 2,5 dp, mặt nâu ấm toả tròn, bóng nâu + quầng vàng, phóng 1,08 (ảnh 1,06). Nhấn: lún 1 dp, co .95. */
final class GardenKhuNut: UIControl {
    private let anh = UIImageView()
    private let khoa = UIImageView()
    private let bongL = CALayer()
    private let quangL = CALayer()
    private let matL = CAGradientLayer()
    private let anhTrong = CAShapeLayer()
    private let vienL = CAGradientLayer()
    private let vienMat = CAShapeLayer()
    private let goc: UIImage?
    private var xam: UIImage?
    init(anh img: UIImage?, khoa k: UIImage?) {
        goc = img
        super.init(frame: .zero)
        quangL.shadowColor = UIColor(hex: "#ffbd4f").cgColor; quangL.shadowOpacity = 0.44; quangL.shadowRadius = dp(4.5); quangL.shadowOffset = .zero
        quangL.isHidden = true
        bongL.shadowOffset = CGSize(width: 0, height: dp(2)); bongL.shadowOpacity = 1
        for l in [quangL, bongL, matL, anhTrong, vienL] as [CALayer] { layer.addSublayer(l) }
        anhTrong.fillColor = UIColor.clear.cgColor; anhTrong.lineWidth = dp(1); anhTrong.lineCap = .round
        vienL.colors = ["#fff3b9", "#ffca56", "#f79b30"].map { UIColor(hex: $0).cgColor }; vienL.locations = [0, 0.38, 1]
        vienMat.fillColor = UIColor.clear.cgColor; vienMat.strokeColor = UIColor.white.cgColor; vienMat.lineWidth = dp(2.5)
        vienL.mask = vienMat; vienL.isHidden = true
        anh.image = img; anh.contentMode = .scaleAspectFit
        anh.layer.shadowColor = UIColor(hex: "#050c28").cgColor; anh.layer.shadowOpacity = 0.56; anh.layer.shadowRadius = dp(0.5); anh.layer.shadowOffset = CGSize(width: 0, height: dp(2))
        khoa.image = k; khoa.contentMode = .scaleAspectFit; khoa.isHidden = true
        for v in [anh, khoa] { v.isUserInteractionEnabled = false; addSubview(v) }
        isAccessibilityElement = true; accessibilityTraits = .button
    }
    required init?(coder: NSCoder) { fatalError() }
    private var chon = false, mo = true
    func dat(mo: Bool, chon: Bool) {
        if !mo && xam == nil { xam = goc.flatMap { GardenKhuNut.xamToi($0) } }
        anh.image = mo ? goc : xam
        khoa.isHidden = mo
        self.chon = chon; self.mo = mo
        accessibilityTraits = chon ? [.button, .selected] : .button
        CATransaction.begin(); CATransaction.setDisableActions(true)
        if chon {
            matL.type = .radial
            matL.colors = ["#a75e24", "#4f2d2b", "#4f2d2b"].map { UIColor(hex: $0).cgColor }; matL.locations = [0, 0.72, 1]
            matL.startPoint = CGPoint(x: 0.5, y: 0.5); matL.endPoint = CGPoint(x: 1.2, y: 1.2)
            bongL.shadowColor = UIColor(hex: "#904212").cgColor; bongL.shadowRadius = 0
        } else {
            matL.type = .axial; matL.startPoint = CGPoint(x: 0.5, y: 0); matL.endPoint = CGPoint(x: 0.5, y: 1)
            matL.colors = (mo ? ["#586c98", "#293d66", "#172548"] : ["#2b3b62", "#233258", "#1b274a"]).map { UIColor(hex: $0).cgColor }
            matL.locations = [0, 0.55, 1]
            bongL.shadowColor = UIColor(hex: "#070d25").cgColor; bongL.shadowRadius = dp(1)
        }
        anhTrong.strokeColor = DuongTG.hx(mo && !chon ? "#c3e3ff7d" : "#00000040")
        vienL.isHidden = !chon; quangL.isHidden = !chon
        CATransaction.commit()
        transform = chon ? CGAffineTransform(scaleX: 1.08, y: 1.08) : .identity
        anh.transform = chon ? CGAffineTransform(scaleX: 1.06, y: 1.06) : .identity
    }
    /** Tab vừa chọn nảy: ảnh .94 → 1,11 → 1,06 trong .32 giây (chaoKhu 22/12). */
    func nay() {
        let a = CAKeyframeAnimation(keyPath: "transform.scale"); a.values = [0.94, 1.11, 1.06]; a.keyTimes = [0, 0.6, 1]; a.duration = 0.32
        a.timingFunctions = [CAMediaTimingFunction(name: .easeOut), CAMediaTimingFunction(name: .easeOut)]
        anh.layer.add(a, forKey: "nay")
    }
    /** Khu vừa mở khoá (20/20 ở khu trước): ổ khoá bay lên tan đi .44 giây, ảnh khu nhấc nhẹ .78 giây, một sao loé .86 giây trễ .14. */
    func mo_(calm: Bool) {
        if calm { return }
        khoa.isHidden = false; khoa.alpha = 1; khoa.transform = .identity
        UIView.animateKeyframes(withDuration: 0.44, delay: 0, options: []) {
            UIView.addKeyframe(withRelativeStartTime: 0, relativeDuration: 0.3) { self.khoa.transform = CGAffineTransform(scaleX: 1.2, y: 1.2) }
            UIView.addKeyframe(withRelativeStartTime: 0.3, relativeDuration: 0.7) { self.khoa.alpha = 0; self.khoa.transform = CGAffineTransform(translationX: 0, y: -dp(14)).scaledBy(x: 0.55, y: 0.55) }
        } completion: { _ in
            self.khoa.isHidden = self.mo; self.khoa.alpha = 1; self.khoa.transform = .identity
        }
        let n = CAKeyframeAnimation(keyPath: "transform.scale"); n.values = [0.93, 1.16, 1]; n.keyTimes = [0, 0.45, 1]; n.duration = 0.78
        n.timingFunctions = [CAMediaTimingFunction(name: .easeOut), CAMediaTimingFunction(name: .easeInEaseOut)]
        anh.layer.add(n, forKey: "nhac")
        let s = CALayer(), R = bounds.width * 0.42
        s.contents = saoMo; s.frame = CGRect(x: bounds.width * 0.78 - R, y: bounds.height * 0.18 - R, width: 2 * R, height: 2 * R); s.opacity = 0
        let k = CAKeyframeAnimation(keyPath: "transform.scale"); k.values = [0.2, 1, 0.2]
        let o = CAKeyframeAnimation(keyPath: "opacity"); o.values = [0, 1, 0]
        let g = CAAnimationGroup(); g.animations = [k, o]; g.duration = 0.86; g.beginTime = CACurrentMediaTime() + 0.14; g.fillMode = .both; g.isRemovedOnCompletion = false
        s.add(g, forKey: "loe"); layer.addSublayer(s); saoL = s
        after(1.1) { [weak self] in self?.boMo() }
    }
    private var saoL: CALayer?
    var saoMo: CGImage?
    func boMo() { saoL?.removeFromSuperlayer(); saoL = nil }
    /** Ảnh khu chưa mở: grayscale(.5) brightness(.5). */
    private static func xamToi(_ img: UIImage) -> UIImage? {
        guard let ci = CIImage(image: img) else { return nil }
        let f = CIFilter(name: "CIColorControls")!
        f.setValue(ci, forKey: kCIInputImageKey); f.setValue(0.5, forKey: kCIInputSaturationKey)
        let m = CIFilter(name: "CIColorMatrix")!
        m.setValue(f.outputImage, forKey: kCIInputImageKey)
        for (k, v) in [("inputRVector", CIVector(x: 0.5, y: 0, z: 0, w: 0)), ("inputGVector", CIVector(x: 0, y: 0.5, z: 0, w: 0)), ("inputBVector", CIVector(x: 0, y: 0, z: 0.5, w: 0))] { m.setValue(v, forKey: k) }
        guard let out = m.outputImage, let cg = CIContext().createCGImage(out, from: ci.extent) else { return nil }
        return UIImage(cgImage: cg, scale: img.scale, orientation: img.imageOrientation)
    }
    override var isHighlighted: Bool {
        didSet {
            let b: CGAffineTransform = chon ? CGAffineTransform(scaleX: 1.08, y: 1.08) : .identity
            UIView.animate(withDuration: 0.16, delay: 0, options: [.curveEaseOut, .allowUserInteraction, .beginFromCurrentState]) {
                self.transform = self.isHighlighted ? b.concatenating(CGAffineTransform(translationX: 0, y: dp(1))).scaledBy(x: 0.95, y: 0.95) : b
            }
        }
    }
    override func layoutSubviews() {
        super.layoutSubviews()
        let b = bounds
        CATransaction.begin(); CATransaction.setDisableActions(true)
        let tron = UIBezierPath(ovalIn: b).cgPath
        for l in [quangL, bongL] { l.frame = b; l.shadowPath = tron }
        matL.frame = b.insetBy(dx: dp(1), dy: dp(1)); matL.cornerRadius = matL.bounds.width / 2
        anhTrong.frame = b
        let q = b.insetBy(dx: dp(1.5), dy: dp(1.5))
        anhTrong.path = UIBezierPath(arcCenter: CGPoint(x: q.midX, y: q.midY), radius: q.width / 2, startAngle: 1.15 * .pi, endAngle: 1.85 * .pi, clockwise: true).cgPath
        vienL.frame = b; vienMat.frame = b
        vienMat.path = UIBezierPath(ovalIn: b.insetBy(dx: dp(1.25), dy: dp(1.25))).cgPath
        CATransaction.commit()
        let s = b.width * 0.86
        anh.bounds = CGRect(x: 0, y: 0, width: s, height: s); anh.center = CGPoint(x: b.midX, y: b.midY)
        khoa.frame = CGRect(x: b.width - dp(18) + dp(1), y: b.height - dp(20), width: dp(18), height: dp(20))
    }
}

/** Khung chứa cho chạm xuyên qua phần trống (hàng nút trên / dưới không chặn cuộn vườn), như LinearLayout không bấm được của bản Android. */
final class GardenXuyen: UIView {
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let v = super.hitTest(point, with: event)
        return v === self ? nil : v
    }
}

/** Danh sách món cuộn ngang: kéo bắt đầu trên thẻ món (UIControl) vẫn cuộn được. */
final class GardenCuonNgang: UIScrollView {
    override func touchesShouldCancel(in view: UIView) -> Bool { true }
}

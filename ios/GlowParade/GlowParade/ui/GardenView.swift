// Phần vẽ của khu vườn (chuyển từ ui/GardenView.kt: veNen, veNha, veDen, veTrangTri, veMon, veNut), viết lại bằng UIKit / CALayer.
// Bản 22/12: mỗi khu (20 màn) là một trang riêng, chỉ trang đang mở mới hiện; đổi khu thì hai trang trượt ngang. Toạ độ vườn tính bằng ô:
// rộng 10, cao 23,8; vu điểm một ô. Không vẽ lại cả màn hình mỗi khung: ảnh lớn là CALayer tĩnh, chỉ những gì đang chuyển động mới đổi.
// Ánh sáng: vườn đêm, rồi lớp ánh đèn cộng kiểu screen (.44) qua mặt nạ tròn mờ ở mỗi chỗ có đèn;
// lớp nền này được đệm thành ảnh (shouldRasterize) nên cuộn không phải ghép lại.
import UIKit

/** Một khu vườn: nền đêm và ánh đèn, nhà, món trang trí, đèn và ô số của 20 màn. */
final class GardenKhu: UIView {
    unowned let s: GardenScreen
    let p: Int
    private var art: GardenArt { s.art }
    private var V: GardenData { s.art.V }

    private let nenL = CALayer()
    private let demL = CALayer()
    private let ngayL = CALayer()
    private let matNaL = CALayer()
    /** Mọi thứ vẽ theo ô vườn nằm trong veV: toạ độ trong khung = ô × vu. */
    let veV = UIView()
    private let nhaV = UIView()
    private let doV = UIView()
    private let denV = UIView()
    /** Ô số và hàng sao của mọi đèn. */
    private let soVV = UIView()
    /** Hạt sáng (tia) của khu này. */
    let tiaL = CALayer()
    private(set) var dens = [Int: GardenDen]()
    private(set) var oV = [GardenO]()
    private var sangDen = [Int: CALayer]()
    private var sangGoc = [CALayer]()
    private var nhaSangL: CALayer?
    /** Số đo lúc dựng trang; nil: chưa dựng (khu chưa mở lần nào ở cỡ màn này). */
    private(set) var khungXep: GardenArt.Khung?
    var daXep: Bool { khungXep != nil }

    init(_ s: GardenScreen, _ p: Int) {
        self.s = s; self.p = p
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        isHidden = true
        layer.addSublayer(nenL)
        nenL.addSublayer(demL); nenL.addSublayer(ngayL)
        ngayL.mask = matNaL; ngayL.opacity = 0.44; ngayL.compositingFilter = "screenBlendMode"
        // lớp nền đứng yên phần lớn thời gian: đệm thành ảnh để lúc cuộn chỉ việc dời đi
        nenL.shouldRasterize = true
        nenL.rasterizationScale = Net.sc
        nenL.backgroundColor = UIColor(hex: GardenArt.TROI[p % 5]).cgColor
        for v in [veV, nhaV, doV, denV, soVV] { v.isUserInteractionEnabled = false; v.backgroundColor = .clear }
        addSubview(veV)
        veV.addSubview(nhaV); veV.addSubview(doV); veV.addSubview(denV); veV.addSubview(soVV)
        veV.layer.addSublayer(tiaL)
        veV.layer.insertSublayer(hangL, above: denV.layer)
        hangL.isHidden = true
    }
    required init?(coder: NSCoder) { fatalError() }

    private func khung(_ x0: CGFloat, _ y0: CGFloat, _ x1: CGFloat, _ y1: CGFloat) -> CGRect {
        let vu = s.vu
        return CGRect(x: x0 * vu, y: y0 * vu, width: (x1 - x0) * vu, height: (y1 - y0) * vu)
    }
    /** Đặt ảnh tròn mờ img tâm (x, y) bán kính r ô (dẹt dọc ky). */
    private func tron(_ l: CALayer, _ img: CGImage, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, ky: CGFloat = 1) {
        l.contents = img
        l.frame = khung(x - r, y - r * ky, x + r, y + r * ky)
    }

    /** Khu chưa dựng ở cỡ màn này thì dựng. */
    func xepNeuCan() { if khungXep != s.khungNen { xep() } else { napNen() } }
    /** Cỡ màn đã đổi: bỏ đánh dấu, lần mở tới dựng lại. */
    func boXep() { khungXep = nil }

    /** Dựng lại toàn bộ khu theo cỡ màn hình hiện tại. */
    func xep() {
        let k = s.khungNen, vu = k.vu
        khungXep = k
        CATransaction.begin(); CATransaction.setDisableActions(true)
        frame = CGRect(x: 0, y: 0, width: k.W, height: k.vH)
        let r = CGRect(x: k.vox, y: k.voy, width: V.w * vu, height: V.h * vu)
        nenL.frame = bounds
        for l in [demL, ngayL] { l.frame = nenL.bounds }
        matNaL.frame = r
        veV.frame = r
        for v in [nhaV, doV, denV, soVV] { v.frame = veV.bounds }
        tiaL.frame = veV.bounds
        hangL.frame = veV.bounds
        CATransaction.commit()
        napNen()
        dungO()
        dungDen()
        veNha()
        veSang()
    }

    private func napNen() {
        guard let k = khungXep else { return }
        func dat(_ d: CGImage, _ n: CGImage) {
            CATransaction.begin(); CATransaction.setDisableActions(true)
            demL.contents = d; ngayL.contents = n
            CATransaction.commit()
        }
        if let n = art.nen(p, k) { dat(n.dem, n.ngay); return }
        demL.contents = nil; ngayL.contents = nil
        art.nap(p, k) { [weak self] d, n in
            guard let self = self, self.khungXep == k else { return }
            dat(d, n)
        }
    }
    /** Trang vừa khuất: thả ảnh nền lớn (GardenArt chỉ giữ nền của khu đang mở và khu kề). */
    func thaNen() { demL.contents = nil; ngayL.contents = nil }

    // ---------- ánh sáng (ghepVuon của web 22/12) ----------
    /** Một chỗ sáng: lớp ánh đèn lộ qua mặt nạ tròn (x, y, bán kính R, dẹt dọc ky), độ sáng a. */
    @discardableResult
    private func sang(_ x: CGFloat, _ y: CGFloat, _ R: CGFloat, _ a: CGFloat, ky: CGFloat = 1) -> CALayer {
        let m = CALayer()
        tron(m, art.matNa, x, y, R, ky: ky)
        m.opacity = Float(min(1, max(0, a)))
        matNaL.addSublayer(m)
        return m
    }
    private static func den(_ e: CGFloat) -> (R: CGFloat, a: CGFloat) { (0.46 + 0.84 * e, 0.71 * min(1, e * 1.6)) }

    /** Dựng lại mọi chỗ sáng của khu (đổi khi có đèn mới, món mới, góc sáng trọn). */
    func veSang() {
        guard daXep else { return }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        matNaL.sublayers?.forEach { $0.removeFromSuperlayer() }
        sangDen.removeAll(); sangGoc.removeAll()
        let pr = s.pr
        sang(V.nha.x, V.nha.y + 0.10, 2.5, 0.6)
        for i in s.manV(p) where pr.stars(i) > 0 {
            let c = s.choDen(i), q = GardenKhu.den(s.denMo(i)?.s ?? 1)
            sangDen[i] = sang(c.x, c.y - 0.35, q.R, q.a)
        }
        for k in 0..<4 { sangGoc.append(sang(5, V.choJ(k * 5).y - 1.75, 4.9, 0.22 * s.trongGoc(p * 4 + k), ky: 0.35)) }
        for j in 0..<12 {
            let o = p * 12 + j
            guard let k = pr.monO(o), (s.vNo[o] ?? 0) >= 0 else { continue }
            let q = V.oDat[j]
            sang(q.x, q.y - 0.35, 1.06 * (GardenKhu.SANG_TO.contains(k) ? 1.25 : 1), 0.42, ky: 0.77)
        }
        if s.soXongV(p) == s.VM, let k = khungXep {
            // cả khu sáng trọn: ánh đèn phủ nhẹ khắp trang (13%)
            let l = CALayer(); l.backgroundColor = UIColor.white.cgColor; l.frame = CGRect(x: -k.vox, y: -k.voy, width: k.W, height: k.vH); l.opacity = 0.13
            matNaL.addSublayer(l)
        }
        nhaSangL?.opacity = Float(0.40 + 0.6 * CGFloat(s.soXongV(p)) / CGFloat(s.VM))
        CATransaction.commit()
    }

    /** Món có đèn: sáng rộng hơn. */
    static let SANG_TO: Set<String> = ["denda", "leu", "cay", "coi", "b7", "b13", "b15", "k7", "n3", "n7", "n15", "d2", "d6"]

    /** Cập nhật chỗ sáng của đèn màn i đang diễn cảnh sáng lên (e: 0..1). */
    func capNhatSangDen(_ i: Int, _ e: CGFloat) {
        guard daXep, s.pr.stars(i) > 0 else { return }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        let c = s.choDen(i), q = GardenKhu.den(e)
        if let m = sangDen[i] { tron(m, art.matNa, c.x, c.y - 0.35, q.R); m.opacity = Float(q.a) }
        else { sangDen[i] = sang(c.x, c.y - 0.35, q.R, q.a) }
        CATransaction.commit()
    }
    /** Cập nhật độ sáng góc k (0..3 trong khu) lúc vừa sáng trọn. */
    func capNhatSangGoc(_ k: Int, _ so: CGFloat) {
        guard k >= 0, k < sangGoc.count else { return }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        sangGoc[k].opacity = Float(0.22 * so)
        CATransaction.commit()
    }

    // ---------- nhà ----------
    func veNha() {
        nhaV.layer.sublayers?.forEach { $0.removeFromSuperlayer() }
        let x = V.nha.x, y = V.nha.y + 0.30
        let xong = CGFloat(s.soXongV(p)) / CGFloat(s.VM)
        let q = CALayer(); tron(q, art.warm, x, y - 0.9, 2); q.opacity = Float(min(1, 0.36 + 0.35 * xong)); nhaV.layer.addSublayer(q)
        let k = art.tenNha(p)
        let sc: CGFloat = 1.1
        let H = 2.45 / art.kit.ratio(k) * sc, w = H * art.kit.ratio(k), ax = art.kit.anchorX(k)
        let r = khung(x - w * ax, y + 0.01 * sc - H, x - w * ax + w, y + 0.01 * sc)
        let toi = CALayer(); toi.contents = art.nha(p, sang: false)?.cgImage; toi.frame = r; nhaV.layer.addSublayer(toi)
        let sa = CALayer(); sa.contents = art.nha(p, sang: true)?.cgImage; sa.frame = r; sa.opacity = Float(0.40 + 0.6 * xong); nhaV.layer.addSublayer(sa)
        nhaSangL = sa
        // cửa sổ sáng thở theo nhịp và cổng xoáy trong khung cửa (veNha + paintPortal của web, hút = 0,25)
        let sang = 0.40 + 0.6 * xong
        if p == 0 {
            let A = 0.14 + 0.49 * sang
            for wx: CGFloat in [-0.706, 0.706] { let l = CALayer(); tron(l, art.warm, x + wx * sc, y - 0.85 * sc, 0.46 * sc); tho(l, 0.9 * A, A); nhaV.layer.addSublayer(l) }
            nhaV.layer.addSublayer(cong(CGPoint(x: x * s.vu, y: y * s.vu), sc * s.vu, 1, 1, sang))
        } else if let N = GameView.NEO[p * 2 % 10] {
            let px = art.kit.px(k), kk: CGFloat = 0.00387, sL = w / (px.width * kk)
            let ox = x - w * ax + N.0 / px.width * w, oy = y + 0.01 * sc - H + N.1 / px.height * H
            let A = 0.28 + 0.45 * sang
            for wx in [-N.2, N.2] { let l = CALayer(); tron(l, art.warm, ox + wx * kk * sL, oy - N.3 * kk * sL, 112 * kk * sL); tho(l, 0.92 * A, A); nhaV.layer.addSublayer(l) }
            nhaV.layer.addSublayer(cong(CGPoint(x: ox * s.vu, y: (oy + 0.09 * sL) * s.vu), sL * s.vu, 0.765, 0.9, sang))
        }
        // quầng ấm trước cửa thở theo nhịp: 0,22 + 0,12 nhịp
        let cua = CALayer(); tron(cua, art.warm, x, y - 0.5 * sc, 0.8 * sc); tho(cua, 0.22, 0.34); nhaV.layer.addSublayer(cua)
        // khu 1: mỗi góc vườn sáng trọn thì nhà thắp thêm một chấm sáng trên mũ
        if p == 0 {
            for g in 0..<4 {
                let so = s.trongGoc(g)
                if so < 0.01 { continue }
                let d = CALayer()
                tron(d, art.dot[[0, 3, 2, 5][g]], x + (-0.62 + CGFloat(g) * 0.41) * sc, y + (-H / sc * 0.72 + (g == 1 || g == 2 ? -0.12 : 0)) * sc, 0.3 * sc)
                d.opacity = Float(so * 0.8)
                nhaV.layer.addSublayer(d)
            }
        }
    }

    private var calm: Bool { UIAccessibility.isReduceMotionEnabled }
    /** Thở theo nhịp chung của nhà (0,5 + 0,5 sin 2,2t): độ mờ qua lại giữa a và b. */
    private func tho(_ l: CALayer, _ a: CGFloat, _ b: CGFloat) {
        if calm { l.opacity = Float((a + b) / 2); return }
        l.opacity = Float(a)
        let an = CABasicAnimation(keyPath: "opacity"); an.fromValue = a; an.toValue = b; an.duration = .pi / 2.2
        an.autoreverses = true; an.repeatCount = .infinity; an.isRemovedOnCompletion = false
        an.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        l.add(an, forKey: "tho")
    }
    /** Cổng xoáy trong khung cửa nhà vườn (paintPortal của web): lòng cửa, hai lớp xoáy quay ngược chiều kim đồng hồ, 3 vòng co vào, lõi trắng thở,
        nhà chưa sáng trọn thì cửa sẫm lại. o: chân bậc cửa (điểm), S: điểm cho một đơn vị của nhà, (kx, ky): co dẹt của nhà các thế giới sau.
        Vườn quay theo hutP += 0,0045 mỗi khung của web (0,27/giây). */
    private func cong(_ o: CGPoint, _ S: CGFloat, _ kx: CGFloat, _ ky: CGFloat, _ sang: CGFloat) -> CALayer {
        let cr: CGFloat = 0.328, c0: CGFloat = 0.31, c1: CGFloat = 0.63, c2: CGFloat = 0.95, r: CGFloat = 0.52, my = -(c0 + c2) / 2, hut: CGFloat = 0.25
        let goc = CALayer(); goc.bounds = .zero; goc.position = o; goc.transform = CATransform3DMakeScale(kx, ky, 1)
        // khung: hộp (-1, -2) → (1, 0) đơn vị, đổi toạ độ bằng P / R
        let khungL = CALayer(); khungL.frame = CGRect(x: -S, y: -2 * S, width: 2 * S, height: 2 * S); goc.addSublayer(khungL)
        func P(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: (x + 1) * S, y: (y + 2) * S) }
        func R(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect { CGRect(origin: P(x, y), size: CGSize(width: w * S, height: h * S)) }
        let cuaP = CGMutablePath()
        cuaP.move(to: P(-cr, -c0)); cuaP.addLine(to: P(-cr, -c1))
        for i in 1...24 { let a = .pi + .pi * CGFloat(i) / 24; cuaP.addLine(to: P(cr * cos(a), -c1 + (c2 - c1) * sin(a))) }
        cuaP.addLine(to: P(cr, -c0)); cuaP.closeSubpath()
        let mat = CAShapeLayer(); mat.frame = khungL.bounds; mat.path = cuaP; mat.fillColor = UIColor.white.cgColor; khungL.mask = mat
        let long = CALayer(); long.contents = GameView.LONGCUA.cgImage; long.frame = R(-r, my - r * 1.05, 2 * r, 2.1 * r); khungL.addSublayer(long)
        for (z, v, a) in [(CGFloat(1.12), CGFloat(1), CGFloat(0.8)), (0.78, 1.7, 0.5)] {
            let l = CALayer(); l.contents = GameView.XOAYC.cgImage
            l.bounds = CGRect(x: 0, y: 0, width: 2 * r * z * S, height: 2 * r * z * S); l.position = P(0, my)
            l.compositingFilter = "plusL"; l.opacity = Float(a * (0.62 + 0.38 * hut))
            if calm { l.transform = CATransform3DMakeRotation(0.6, 0, 0, 1) } else {
                let q = CABasicAnimation(keyPath: "transform.rotation.z"); q.fromValue = 0; q.toValue = -2 * CGFloat.pi
                q.duration = 2 * .pi / (0.27 * 5.2 * v); q.repeatCount = .infinity; q.isRemovedOnCompletion = false
                l.add(q, forKey: "xoay")
            }
            khungL.addSublayer(l)
        }
        if !calm {
            let T = 1 / (0.27 * 1.15), n = 20
            let us = (0...n).map { CGFloat($0) / CGFloat(n) }
            func elip(_ s: CGFloat) -> CGPath { CGPath(ellipseIn: R(-r * 0.74 * s, my - r * 0.8 * s, 2 * r * 0.74 * s, 2 * r * 0.8 * s), transform: nil) }
            for i in 0..<3 {
                let v = CAShapeLayer(); v.frame = khungL.bounds; v.fillColor = UIColor.clear.cgColor; v.strokeColor = UIColor(255, 243, 207).cgColor
                v.compositingFilter = "plusL"; v.opacity = 0; v.path = elip(1)
                let pa = CAKeyframeAnimation(keyPath: "path"); pa.values = us.map { elip(pow(1 - $0, 1.25)) }
                let lw = CAKeyframeAnimation(keyPath: "lineWidth"); lw.values = us.map { (0.008 + 0.024 * pow(1 - $0, 1.25)) * S }
                let op = CAKeyframeAnimation(keyPath: "opacity"); op.values = us.map { min(1, $0 * 4) * (1 - $0 * 0.4) * (0.4 + 0.4 * hut) }
                let gr = CAAnimationGroup(); gr.animations = [pa, lw, op]; gr.duration = T; gr.repeatCount = .infinity; gr.isRemovedOnCompletion = false
                gr.timeOffset = T * Double(i) / 3
                v.add(gr, forKey: "hut"); khungL.addSublayer(v)
            }
        }
        let k0 = 0.15 * (1 + 0.35 * hut)
        let loi = CALayer(); loi.contents = art.dot[GardenArt.WHITE]; loi.frame = R(-k0, my - k0, 2 * k0, 2 * k0); loi.compositingFilter = "plusL"
        tho(loi, 0.6, 0.85); khungL.addSublayer(loi)
        if sang < 1 {
            let sam = CALayer(); sam.frame = R(-r, my - r * 1.2, 2 * r, 2.4 * r); sam.backgroundColor = UIColor(146, 93, 90).cgColor
            sam.compositingFilter = "multiplyBlendMode"; sam.opacity = Float((1 - sang) * 0.65); khungL.addSublayer(sam)
        }
        return goc
    }

    // ---------- đèn, ô số ----------
    private func dungDen() {
        dens.values.forEach { $0.soV.removeFromSuperview(); $0.removeFromSuperview() }
        dens.removeAll()
        for i in s.manV(p).sorted(by: { V.choJ($0 % s.VM).y < V.choJ($1 % s.VM).y }) {
            let d = GardenDen(s, i)
            denV.addSubview(d)
            soVV.addSubview(d.soV)
            dens[i] = d
            d.xep()
        }
    }
    func capNhatDen() { for d in dens.values { d.capNhat() } }

    // ---------- ánh chạy qua hàng vừa sáng trọn (gardenRowLight 21/12, thay chùm nổ trongGocVe của lớp LOP) ----------
    private let hangL = CALayer()
    private var hang = [[CALayer]]()
    /** Hàng 5 đèn first…first+4 sáng lần lượt từ đèn origin ra hai bên: mỗi đèn quầng #ffbf54 và một sao loé bên cạnh bay lên, cả hàng ~1,06 s. */
    func buocHang(_ first: Int, _ origin: Int, _ elapsed: CGFloat) {
        CATransaction.begin(); CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        if elapsed < 0 || elapsed > 1.06 || calm { hangL.isHidden = true; return }
        if hang.isEmpty {
            for _ in 0..<5 {
                let b = [CALayer(), CALayer(), CALayer()]
                b[0].contents = art.sang("#ffbf54"); b[1].contents = art.sang("#ffce57"); b[2].contents = art.loe("#fff6b7")
                b[0].compositingFilter = "plusL"; b[1].compositingFilter = "plusL"
                for l in b { hangL.addSublayer(l) }
                hang.append(b)
            }
        }
        hangL.isHidden = false
        let vu = s.vu
        func dat(_ l: CALayer, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ a: CGFloat) {
            l.isHidden = a <= 0.005 || r <= 0
            l.frame = CGRect(x: (x - r) * vu, y: (y - r) * vu, width: 2 * r * vu, height: 2 * r * vu); l.opacity = Float(min(1, a))
        }
        for j in 0..<5 {
            let b = hang[j]
            let t = (elapsed - 0.12 * CGFloat(abs(j - origin))) / 0.56
            if t <= 0 || t >= 1 { b.forEach { $0.isHidden = true }; continue }
            let q = s.choDen(p * s.VM + first + j), pulse = pow(sin(.pi * t), 2)
            dat(b[0], q.x, q.y - 0.5, 0.92, 0.46 * pulse)
            let px = q.x + (j % 2 == 1 ? -0.44 : 0.44), py = q.y - 0.82 - 0.19 * t
            dat(b[1], px, py, 0.32, 0.92 * pulse)
            dat(b[2], px, py, 1.5 * 0.16 * pulse, 1)
        }
    }

    // ---------- cả khu sáng trọn: vệt vàng chạy từ hàng trên xuống (paintGardenFinish 22/12) ----------
    private let quetL = CALayer()
    private var quet = [[CALayer]]()
    /** t: giây kể từ lúc vệt bắt đầu; ngoài 0…1,65 thì cất. */
    func buocQuet(_ t: CGFloat) {
        if t < 0 || t > 1.65 || calm {
            if !quet.isEmpty { quet.forEach { $0.forEach { $0.removeFromSuperlayer() } }; quet.removeAll(); quetL.removeFromSuperlayer() }
            return
        }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        if quet.isEmpty {
            quetL.frame = veV.bounds; veV.layer.insertSublayer(quetL, above: denV.layer)
            for _ in 0..<s.VM {
                let b = [CALayer(), CALayer(), CALayer(), CALayer()]
                b[0].contents = art.sang("#ffc75a"); b[1].contents = art.sang("#ffbd3a"); b[2].contents = art.loe("#ffce63"); b[3].contents = art.loe("#fffce1")
                b[0].compositingFilter = "plusL"; b[1].compositingFilter = "plusL"
                for l in b { l.isHidden = true; quetL.addSublayer(l) }
                quet.append(b)
            }
        }
        let vu = s.vu
        for (j, b) in quet.enumerated() {
            let q = s.choDen(p * s.VM + j), u = (t - CGFloat(3 - j / 5) * 0.25 - (q.x - 1.5) * 0.054) / 0.50
            if u <= 0 || u >= 1 { b.forEach { $0.isHidden = true }; continue }
            let f = pow(sin(.pi * u), 2), X = q.x + 0.85 * (u - 0.5), Y = q.y - 1.04 - 0.08 * f
            func dat(_ l: CALayer, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ a: CGFloat) {
                l.isHidden = r <= 0; l.frame = CGRect(x: (x - r) * vu, y: (y - r) * vu, width: 2 * r * vu, height: 2 * r * vu); l.opacity = Float(min(1, a))
            }
            dat(b[0], q.x, q.y - 0.5, 0.91, 0.49 * f); dat(b[1], X, Y, 0.4, 0.92 * f)
            dat(b[2], X, Y, 1.5 * 0.19 * f, 1); dat(b[3], X, Y, 1.5 * 0.13 * f, 1)
        }
    }

    /** Toạ độ (trong veV) của ô số màn i. */
    func diemSo(_ i: Int) -> CGPoint { let c = V.choJ(i % s.VM); return CGPoint(x: c.x * s.vu, y: c.y * s.vu) }

    // ---------- ô đất, món trang trí ----------
    private func dungO() {
        oV.forEach { $0.removeFromSuperview() }
        oV = (0..<12).map { GardenO(s, p * 12 + $0) }
        for v in oV { doV.addSubview(v); v.frame = doV.bounds; v.capNhat(force: true) }
    }
    func capNhatO(force: Bool = false) { for v in oV { v.capNhat(force: force) } }
    func oView(_ o: Int) -> GardenO? { oV.first { $0.o == o } }

    /** Bật / tắt các dấu ô đất (khoá, dấu cộng) và phần huy hiệu theo chế độ trang trí. */
    func cheDoSua(_ sua: Bool, animated: Bool) {
        let f = {
            for d in self.dens.values { d.huyV.alpha = sua ? 0 : 1; d.soV.alpha = sua ? 0 : 1 }
            for v in self.oV { v.dauV.alpha = sua ? 1 : 0 }
        }
        if animated { UIView.animate(withDuration: 0.28, animations: f) } else { f() }
    }
}

/** Đèn của một màn (veDenVuon 22/12): huy hiệu tròn màu của khu, đèn lồng đứng giữa (tắt / thắp), quầng màu, ánh đổ dọc trụ, ô số và hàng sao.
    Màn tới lượt: kính đèn sáng lên, vành vàng thở và một tia chạy quanh viền. Đèn chưa thắp thỉnh thoảng loé ở kính.
    Đèn vừa thắng: đom đóm mang lửa tới, loé sau kính, đốm lửa lượn một vòng, tia sao hai bên. */
final class GardenDen: UIView {
    unowned let s: GardenScreen
    let i: Int
    let c: Int
    let huyV = UIView()
    private let bongL = CAShapeLayer()
    private let vongV = GardenVong()
    /** Dấu màn tới lượt (gardenCurrent8). */
    private let nhayL = CALayer()
    /** Loé sáng sau kính lúc đèn bật (gardenFlash). */
    private let loeL = CALayer()
    private let tatV = UIImageView()
    private let sangV = UIImageView()
    /** Ánh sáng đổ dọc trụ đèn (postLight8). */
    private let truL = CALayer()
    /** Quầng màu của đèn đã thắp (gardenFlame): độ đục = năng lượng, lớp con tự nhịp bằng CAAnimation. */
    private let quangL = CALayer(), haloW = CALayer(), haloL = CALayer()
    /** Tia loé trên kính đèn chưa thắp (glassStar8). */
    private let kinhL = CALayer()
    /** Tia sao hai bên đèn lúc vừa thắng (gardenFanfare): 6 bộ (quầng, sao to, sao nhỏ, chấm). */
    private let phaoL = CALayer()
    private var phao = [[CALayer]]()
    /** Đốm lửa lượn quanh đèn vừa thắp và đom đóm mang lửa tới: chỉ có lúc diễn. */
    private var quayV: GardenQuay?
    private var truyen: (CALayer, CALayer)?
    let soV = GardenSo()
    private var sv: CGFloat = -1
    private var dangToi = false
    private var daVe = false
    private var calm: Bool { UIAccessibility.isReduceMotionEnabled }

    init(_ s: GardenScreen, _ i: Int) {
        self.s = s; self.i = i; self.c = s.art.mauDen(i)
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        for v in [huyV, tatV, sangV, soV] as [UIView] { v.isUserInteractionEnabled = false }
        addSubview(huyV)
        huyV.layer.addSublayer(bongL)
        huyV.addSubview(vongV)
        huyV.layer.addSublayer(nhayL)
        haloW.addSublayer(haloL); quangL.addSublayer(haloW)
        for l in [haloL, loeL] { l.compositingFilter = "plusL" }
        layer.addSublayer(loeL); layer.addSublayer(quangL)
        addSubview(tatV); addSubview(sangV)
        layer.addSublayer(truL); layer.addSublayer(kinhL); layer.addSublayer(phaoL)
        loeL.opacity = 0; truL.opacity = 0; kinhL.opacity = 0
        tatV.contentMode = .scaleToFill; sangV.contentMode = .scaleToFill
    }
    required init?(coder: NSCoder) { fatalError() }

    private var dinh: Bool { s.app.levels[i].dinh }
    private var to: CGFloat { dinh ? 1.16 : 1 }
    /** Bán kính huy hiệu (ô). */
    private var hr: CGFloat { 0.68 + (to - 1) * 0.39 }
    /** Tâm huy hiệu (ô). */
    private var tam: CGPoint { let q = s.choDen(i); return CGPoint(x: q.x, y: q.y - 0.5) }
    private var thang: Bool { s.pr.stars(i) > 0 }
    private func caoDen(_ thang: Bool) -> CGFloat { (thang ? 1.02 : 1.08) * to }

    /** Khung vuông tâm (x, y) bán kính r ô. */
    private func vuong(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> CGRect { let vu = s.vu; return CGRect(x: (x - r) * vu, y: (y - r) * vu, width: 2 * r * vu, height: 2 * r * vu) }

    func xep() {
        guard let sup = superview else { return }
        frame = sup.bounds
        huyV.frame = bounds
        for l in [quangL, phaoL] { l.frame = bounds }
        let vu = s.vu, art = s.art, q = tam, hr = self.hr
        CATransaction.begin(); CATransaction.setDisableActions(true)
        let rb = hr * 1.06
        bongL.path = UIBezierPath(ovalIn: CGRect(x: (q.x - rb) * vu, y: (q.y + 0.10 - rb) * vu, width: 2 * rb * vu, height: 2 * rb * vu)).cgPath
        bongL.fillColor = UIColor(hex: "#060A18").cgColor
        bongL.opacity = 0.45
        vongV.frame = CGRect(x: (q.x - hr) * vu - 4, y: (q.y - hr) * vu - 4, width: 2 * hr * vu + 8, height: 2 * hr * vu + 8)
        vongV.vu = vu; vongV.khu = i / s.VM
        nhayL.frame = CGRect(x: q.x * vu, y: q.y * vu, width: 0, height: 0)
        loeL.contents = art.sang("#ffbf51"); loeL.frame = vuong(q.x, q.y, 1.16 * to)
        // quầng: khung đặt ở cỡ lớn nhất của nhịp, nhịp co giãn bằng transform
        let R = GardenDen.RQ * to
        haloW.bounds = CGRect(x: 0, y: 0, width: 2 * R * vu, height: 2 * R * vu)
        haloW.position = CGPoint(x: q.x * vu, y: q.y * vu); haloW.transform = CATransform3DIdentity
        haloL.contents = art.halo[c]; haloL.frame = haloW.bounds
        CATransaction.commit()
        nhipQuang()
        // ô số ở đúng chỗ đèn (0, 0), hàng sao trên vành huy hiệu: cao 2,4 ô phía trên ô số
        let g = art.V.choJ(i % s.VM), a = max(dp(45), 1.2 * vu)
        soV.vu = vu; soV.dinh = dinh; soV.so = i + 1
        soV.frame = CGRect(x: g.x * vu - a, y: (g.y - 2.4) * vu, width: 2 * a, height: 2.4 * vu + dp(18))
        sv = -1; daVe = false
        dungPhao()
        capNhat()
    }

    private static let RQ: CGFloat = 0.965
    /** Nhịp quầng (glassPulse8): pulse = .5 + .5·cos(2πt/2,55 + 2,4i); bán kính .85 + .115p, độ đục .50 + .14p. Giảm chuyển động: đứng ở .46. */
    private func nhipQuang() {
        haloL.removeAllAnimations()
        func co(_ p: CGFloat) -> CGFloat { (0.85 + 0.115 * p) / GardenDen.RQ }
        if calm { haloL.setAffineTransform(CGAffineTransform(scaleX: co(0.46), y: co(0.46))); haloL.opacity = 0.56; return }
        let n = 24, T = 2.55
        let ps = (0...n).map { 0.5 + 0.5 * cos(2 * .pi * CGFloat($0) / CGFloat(n)) }
        let sc = CAKeyframeAnimation(keyPath: "transform.scale"); sc.values = ps.map { co($0) }
        let op = CAKeyframeAnimation(keyPath: "opacity"); op.values = ps.map { 0.50 + 0.14 * $0 }
        let g = CAAnimationGroup(); g.animations = [sc, op]; g.duration = T; g.repeatCount = .infinity; g.isRemovedOnCompletion = false
        g.timeOffset = (Double(i) * 2.39996 / (2 * .pi)).truncatingRemainder(dividingBy: 1) * T
        haloL.add(g, forKey: "nhip")
    }

    /** Đặt ảnh đèn kiểu k (0 tắt, 1 thắp, 2 tới lượt): chân ở giữa huy hiệu + nửa chiều cao (đã thắng thấp thêm .055). */
    private func khungDen(_ ten: String, _ thang: Bool) -> CGRect {
        let vu = s.vu, kit = s.art.kit, H = caoDen(thang), q = tam, fy = q.y + H * 0.5 + (thang ? 0.055 : 0)
        let px = kit.px(ten), h = H * px.height / 252, w = h * kit.ratio(ten)
        return CGRect(x: (q.x - w * kit.anchorX(ten)) * vu, y: (fy - h) * vu, width: w * vu, height: h * vu)
    }

    /** Đọc lại trạng thái (sao, màn tới lượt, độ sáng đang diễn) và vẽ lại phần đổi. */
    func capNhat() {
        let thang = self.thang, an = s.denMo(i)
        let svN: CGFloat = thang ? (an?.s ?? 1) : 0
        let toi = s.laToi(i), kit = s.art.kit
        if !daVe || abs(svN - sv) > 0.004 || toi != dangToi {
            let k0 = GardenArt.den(c, toi ? 2 : 0), k1 = GardenArt.den(c, 1), kt = "dc\(COL[c % COL.count])"
            tatV.image = kit.img(k0); tatV.frame = khungDen(k0, thang)
            if sangV.image == nil { sangV.image = kit.img(k1) }
            sangV.frame = khungDen(k1, thang)
            sangV.isHidden = svN <= 0
            CATransaction.begin(); CATransaction.setDisableActions(true)
            if thang { truL.contents = kit.img(kt)?.cgImage; truL.frame = khungDen(kt, thang) }
            CATransaction.commit()
            vongV.dat(sv: svN, toi: toi, dinh: dinh)
            sv = svN
            datLua(svN)
        }
        if toi != dangToi || !daVe { dangToi = toi; nhay(toi) }
        nhayKinh()
        soV.dat(st: s.saoHien(i), la: s.laSo(i))
        daVe = true
    }
    /** Độ đục các lớp sáng theo độ sáng s và độ loé f lúc vừa bật. */
    private func datLua(_ sv: CGFloat) {
        CATransaction.begin(); CATransaction.setDisableActions(true)
        let st = thang
        sangV.alpha = min(1, sv * (0.9925 + 0.12 * lua))
        truL.opacity = st ? Float(min(1, 1.08 * sv * (1 + 0.08 * lua))) : 0
        loeL.opacity = Float(st ? 0.66 * lua : 0)
        quangL.opacity = Float(st ? min(1, sv + 0.56 * lua) : 0)
        let k = 1 + 0.24 * lua / 0.9
        haloW.transform = CATransform3DMakeScale(k, k, 1)
        CATransaction.commit()
    }

    // ---------- cảnh thắng (gardenFlash, gardenFlame lúc loé, lanternOrbit8, gardenFanfare, veDanVuon) ----------
    /** Độ loé hiện tại (0 khi không diễn). */
    private var lua: CGFloat = 0
    /** Mỗi khung lúc đèn này đang diễn cảnh (thắng lần đầu, chơi lại, lần đầu ra vườn). t: đồng hồ của cảnh, lift: chỗ trống phía trên đèn (0..1),
        tren: khoảng từ đèn lên mép trên phần nhìn thấy (ô), moi: thắng lần đầu (có đom đóm mang lửa tới). */
    func buocCanh(_ t: CGFloat, lift: CGFloat, tren: CGFloat, moi: Bool) {
        let u = t - GardenScreen.MOI_LUA
        let f: CGFloat = !calm && u >= 0 && u < 0.72 ? pow(sin(.pi * pow(u / 0.72, 0.6)), 2) : 0
        if f > 0 || lua > 0 { lua = f; datLua(thang ? (s.denMo(i)?.s ?? 1) : 0) }
        buocQuay(u)
        buocTruyen(moi ? t : -1, tren)
        CATransaction.begin(); CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        // tia sao hai bên đèn, u trong 0..0,94
        if calm || s.dangSua || u < 0 || u >= 0.94 || phao.isEmpty { phaoL.isHidden = true; return }
        phaoL.isHidden = false
        let vu = s.vu, q = tam
        for (n, b) in phao.enumerated() {
            let sign: CGFloat = n < 3 ? -1 : 1, j = CGFloat(n % 3)
            let delay = 0.085 * j + (sign > 0 ? 0.026 : 0), uu = (u - delay) / (0.94 - delay)
            if uu <= 0 || uu >= 1 { b.forEach { $0.isHidden = true }; continue }
            let fq = sin(.pi * pow(uu, 0.72)), r = (n % 3 == 1 ? 0.138 : 0.099) * fq
            let dx = sign * (0.21 + (0.66 - j * 0.17) * uu * (2 - uu)), dy = -(0.29 + j * 0.38) * lift * uu * (3 - 2.25 * uu)
            let X = (q.x + dx) * vu, Y = (q.y + dy) * vu
            func dat(_ l: CALayer, _ x: CGFloat, _ y: CGFloat, _ R: CGFloat, _ a: CGFloat) {
                l.isHidden = R <= 0 || a <= 0; l.bounds = CGRect(x: 0, y: 0, width: 2 * R * vu, height: 2 * R * vu); l.position = CGPoint(x: x, y: y); l.opacity = Float(min(1, a))
            }
            dat(b[0], X, Y, 0.255, 0.96 * fq)
            dat(b[1], X, Y, 1.5 * r * 1.2, 1)
            dat(b[2], X, Y, 1.5 * r * 0.8, 1)
            dat(b[3], (q.x + dx * 0.81) * vu, (q.y + dy * 0.84) * vu, 0.25 * r, 1); b[3].cornerRadius = 0.25 * r * vu
        }
    }
    /** Đốm lửa lượn quanh đèn trong .96 giây đầu. */
    private func buocQuay(_ age: CGFloat) {
        let manh: CGFloat = calm || age < 0 || age >= 0.96 || !thang ? 0 : min(1, age / 0.10, (0.96 - age) / 0.24)
        if manh <= 0 { quayV?.removeFromSuperview(); quayV = nil; return }
        let vu = s.vu, H = caoDen(true) * vu, q = tam
        if quayV == nil { let v = GardenQuay(s.art, c); insertSubview(v, aboveSubview: sangV); quayV = v }
        quayV?.frame = CGRect(x: q.x * vu - 0.7 * H, y: q.y * vu + 0.055 * vu - 0.7 * H, width: 1.4 * H, height: 1.4 * H)
        quayV?.dat(H, age, manh)
    }
    /** Đom đóm mang lửa tới đèn vừa thắng (veDanVuon 22/12): một con, bay vòng cung ngắn trong đúng cột của đèn, giây .08–1,02 của cảnh. */
    private func buocTruyen(_ t: CGFloat, _ tren: CGFloat) {
        if calm || s.dangSua || t < 0.08 || t >= 1.02 { if let v = truyen { v.0.removeFromSuperlayer(); v.1.removeFromSuperlayer(); truyen = nil }; return }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        if truyen == nil {
            let a = CALayer(), b = CALayer()
            a.contents = s.art.sang(GardenArt.GLIT[c % 6]); b.contents = s.art.kit.img("dd\(COL[c % COL.count])1")?.cgImage
            layer.addSublayer(a); layer.addSublayer(b); truyen = (a, b)
        }
        guard let v = truyen else { return }
        func es(_ x: CGFloat) -> CGFloat { let q = x.clamped(0, 1); return q * q * (3 - 2 * q) }
        let vu = s.vu, q = tam, u = (t - 0.08) / 0.94, f = 1 - u * u * (3 - 2 * u)
        let rise = (tren - 0.22).clamped(0.45, 1.64), side: CGFloat = q.x > 5 ? -1 : 1
        let X = q.x + side * (0.46 * f + 0.28 * sin(.pi * u)), Y = q.y - rise * f, fade = es(u / 0.22) * (1 - es((u - 0.72) / 0.28))
        v.0.frame = vuong(X, Y + 0.07, 0.34); v.0.opacity = Float(fade * 0.64)
        let w = (0.25 + 0.13 * fade) * (0.52 + 0.48 * f) * 0.0109 * 210 / 1.92, h = w * 204 / 210
        v.1.bounds = CGRect(x: 0, y: 0, width: w * vu, height: h * vu); v.1.position = CGPoint(x: X * vu, y: Y * vu); v.1.opacity = Float(fade)
        // vỗ cánh: thân co ngang nhẹ theo nhịp cánh
        v.1.setAffineTransform(CGAffineTransform(scaleX: 0.94 + 0.06 * sin(u * 27), y: 1))
    }
    /** Hết cảnh: trả lửa về nhịp thường, ẩn tia. */
    func hetCanh() {
        lua = 0
        phaoL.isHidden = true
        buocQuay(-1); buocTruyen(-1, 0)
        soV.hetNay()
        sv = -1
        capNhat()
    }
    private func dungPhao() {
        phao.forEach { $0.forEach { $0.removeFromSuperlayer() } }; phao.removeAll()
        phaoL.isHidden = true
        guard thang else { return }   // chỉ đèn đã thắng mới có lúc diễn; đèn mới thắng thì khu được dựng sau khi đã ghi sao
        let art = s.art
        let tint = GardenArt.GLIT[c % 6]
        for n in 0..<6 {
            let b = [CALayer(), CALayer(), CALayer(), CALayer()]
            b[0].contents = n % 3 == 1 ? art.sang(tint) : art.sang("#ffbd44"); b[0].compositingFilter = "plusL"
            b[1].contents = art.loe("#ffba3a"); b[2].contents = art.loe("#fffbe2")
            b[3].backgroundColor = UIColor(hex: "#fff2ad").cgColor; b[3].cornerRadius = 0
            for l in b { l.isHidden = true; phaoL.addSublayer(l) }
            phao.append(b)
        }
    }

    // ---------- màn tới lượt (gardenCurrent8) ----------
    /** Ánh vàng #ffbd52, vành vàng thở, viền sáng và một tia chạy quanh viền 2,8 giây một vòng, kéo đuôi 1,88 rad. */
    private func nhay(_ bat: Bool) {
        nhayL.sublayers?.forEach { $0.removeFromSuperlayer() }
        guard bat else { return }
        let vu = s.vu, hr = self.hr, art = s.art, T = 2.8, n = 56
        func hop(_ r: CGFloat) -> CGRect { CGRect(x: -r * vu, y: -r * vu, width: 2 * r * vu, height: 2 * r * vu) }
        func lap(_ l: CALayer, _ ds: [(String, [Any])]) {
            let g = CAAnimationGroup()
            g.animations = ds.map { let a = CAKeyframeAnimation(keyPath: $0.0); a.values = $0.1; return a }
            g.duration = T; g.repeatCount = .infinity; g.isRemovedOnCompletion = false
            l.add(g, forKey: "vong")
        }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        let cyc = (0...n).map { 2 * CGFloat.pi * CGFloat($0) / CGFloat(n) }, ps = cyc.map { 0.5 + 0.5 * sin(2 * $0) }
        let g = CALayer(); g.contents = art.sang("#ffbd52"); g.compositingFilter = "plusL"; g.frame = hop(hr * 1.36); g.opacity = 0.295
        let v = CALayer(); v.contents = art.vanh(hr); v.frame = hop(hr + 0.13); v.opacity = 0.825
        let r = CAShapeLayer(); r.path = UIBezierPath(ovalIn: hop(hr)).cgPath; r.fillColor = nil; r.strokeColor = UIColor(hex: "#ffdf72").cgColor; r.lineWidth = 0.065 * vu
        // đuôi tia: dải màu quay quanh tâm, chỉ hiện trên viền
        let R = hr + 0.05, duoi = CAGradientLayer(); duoi.type = .conic; duoi.frame = hop(R)
        duoi.startPoint = CGPoint(x: 0.5, y: 0.5); duoi.endPoint = CGPoint(x: 1, y: 0.5)
        duoi.colors = ["#ffcb4600", "#ffcb4600", "#ffed93ff", "#fffde3ff"].map { DuongTG.hx($0) }
        let a0 = 1 - 1.88 / (2 * CGFloat.pi); duoi.locations = [0, NSNumber(value: Double(a0)), NSNumber(value: Double(a0 + (1 - a0) * 0.55)), 1]
        let vien = CAShapeLayer(); vien.frame = duoi.bounds; vien.fillColor = nil; vien.strokeColor = UIColor.white.cgColor; vien.lineWidth = 0.09 * vu
        vien.path = UIBezierPath(ovalIn: duoi.bounds.insetBy(dx: 0.05 * vu, dy: 0.05 * vu)).cgPath; duoi.mask = vien
        let dau = CALayer(), dq = CALayer(), dl = CALayer()
        dq.contents = art.sang("#ffb127"); dq.compositingFilter = "plusL"; dq.frame = hop(0.28); dq.opacity = 0.98
        let gl: CGFloat = 0.169; dl.contents = art.loe("#fffde0"); dl.frame = hop(1.5 * gl)
        dau.addSublayer(dq); dau.addSublayer(dl)
        for l in [g, v, r, duoi, dau] { nhayL.addSublayer(l) }
        func goc(_ c: CGFloat) -> CGFloat { c - 0.88 }
        func diem(_ a: CGFloat) -> CGPoint { let low = pow(max(0, sin(a)), 6), o = (hr - 0.055 * low) * vu; return CGPoint(x: o * cos(a), y: o * sin(a)) }
        duoi.transform = CATransform3DMakeRotation(goc(0), 0, 0, 1); dau.position = diem(goc(0))
        if calm { return }
        lap(g, [("opacity", ps.map { 0.23 + 0.13 * $0 })])
        lap(v, [("opacity", ps.map { 0.65 + 0.35 * $0 })])
        lap(duoi, [("transform.rotation.z", cyc.map { goc($0) })])
        lap(dau, [("position", cyc.map { NSValue(cgPoint: diem(goc($0))) })])
        lap(dl, [("transform.scale", zip(cyc, ps).map { (c, p) in (0.144 + 0.025 * p) * (1 - 0.48 * pow(max(0, sin(goc(c))), 6)) / gl })])
    }

    /** Tia loé trên kính đèn chưa thắp: mỗi 1,68 giây một lần, lần lượt ba chỗ trên kính; đèn chưa tới lượt loé nhỏ hơn (.46). */
    private func nhayKinh() {
        let bat = !thang, khoa = bat ? (dangToi ? 2 : 1) : 0
        if khoa == kieuKinh && daVe { return }
        kieuKinh = khoa
        kinhL.removeAllAnimations()
        kinhL.isHidden = !bat
        guard bat else { return }
        let vu = s.vu, H = caoDen(false), q = tam, D = GameView.LOE[c % 6], he: CGFloat = (c == 2 ? 0.78 : 1) * (dangToi ? 1 : 0.46)
        let C = H * 0.119 * he * 1.78   // bán kính ảnh ở cỡ lớn nhất
        CATransaction.begin(); CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        kinhL.contents = s.art.saoKinh
        kinhL.bounds = CGRect(x: 0, y: 0, width: 2 * C * vu, height: 2 * C * vu)
        func diem(_ n: Int, _ v: CGFloat) -> CGPoint {
            let tr = (v - 0.5) * 14, d = D[n % D.count]
            return CGPoint(x: (q.x + H * (d.0 + tr) / 252) * vu, y: (q.y + H * (d.1 - 126 - tr * 0.56) / 252) * vu)
        }
        kinhL.position = diem(0, 0.5)
        if calm { kinhL.opacity = 0.42; kinhL.setAffineTransform(CGAffineTransform(scaleX: 0.66, y: 0.66)); return }
        kinhL.opacity = 0
        var mo = [CGFloat](), vt = [NSValue](), tf = [NSValue](), tg = [NSNumber]()
        for n in 0..<3 {
            for j in 0...10 {
                let v = CGFloat(j) / 10, sp = pow(sin(.pi * v), 2), k = (0.049 + 0.070 * sp) / 0.119
                tg.append(NSNumber(value: (Double(n) + 0.53 * Double(v)) / 3))
                mo.append(sp); vt.append(NSValue(cgPoint: diem(n, v)))
                tf.append(NSValue(caTransform3D: CATransform3DScale(CATransform3DMakeRotation(-0.17 + 0.25 * v, 0, 0, 1), k, k, 1)))
            }
        }
        tg.append(1); mo.append(0); vt.append(vt[0]); tf.append(tf[0])
        let T = 3 * 1.68, g = CAAnimationGroup()
        g.animations = [("opacity", mo as [Any]), ("position", vt), ("transform", tf)].map { let a = CAKeyframeAnimation(keyPath: $0.0); a.values = $0.1; a.keyTimes = tg; return a }
        g.duration = T; g.repeatCount = .infinity; g.isRemovedOnCompletion = false
        g.timeOffset = (Double(i) * 1.618034 + Double(c) * 0.147).truncatingRemainder(dividingBy: 3) * 1.68
        kinhL.add(g, forKey: "kinh")
    }
    private var kieuKinh = -1

    /** Lắc ô số (chạm màn chưa tới lượt). */
    func lac() {
        let a = CAKeyframeAnimation(keyPath: "transform.translation.x")
        a.values = stride(from: 0.0, through: 0.34, by: 0.02).map { u -> CGFloat in CGFloat(sin(u * 40)) * dp(6) * CGFloat(1 - u / 0.34) }
        a.duration = 0.34
        soV.layer.add(a, forKey: "lac")
    }
}

/** Đốm lửa lượn một vòng nghiêng quanh đèn vừa thắp, kéo theo vệt ngắn (lanternOrbit8, cùng công thức với domQuay trong màn chơi).
    Vẽ cả hai nửa trên một lớp trước đèn: đoạn khuất sau thân tự mờ đi. */
final class GardenQuay: UIView {
    private let art: GardenArt, c: Int
    private var H: CGFloat = 0, age: CGFloat = 0, manh: CGFloat = 0
    init(_ art: GardenArt, _ c: Int) { self.art = art; self.c = c; super.init(frame: .zero); isOpaque = false; backgroundColor = .clear; isUserInteractionEnabled = false; layer.compositingFilter = "plusL" }
    required init?(coder: NSCoder) { fatalError() }
    func dat(_ H: CGFloat, _ age: CGFloat, _ manh: CGFloat) { self.H = H; self.age = age; self.manh = manh; setNeedsDisplay() }
    override func draw(_ rect: CGRect) {
        guard let g = UIGraphicsGetCurrentContext(), manh > 0.02 else { return }
        let u = min(1, age / 0.72), rush = (1 - u) * (1 - u), th = 2 * .pi * (age / 2.5 + 0.712 * (1 - rush)) - 0.74
        let R = 0.379 + 0.064 * sin(.pi * u), S: CGFloat = 0.26, quet = 0.96 + 1.12 * rush + 0.36 * (1 - u)
        let mo = GameView.KINH[c % 6], sang = UIColor(red: mo.0 + (1 - mo.0) * 0.38, green: mo.1 + (249 / 255 - mo.1) * 0.38, blue: mo.2 + (221 / 255 - mo.2) * 0.38, alpha: 1).cgColor
        let mau = UIColor(red: mo.0, green: mo.1, blue: mo.2, alpha: 0.55).cgColor
        g.translateBy(x: bounds.midX, y: bounds.midY + H * (GameView.TAM_KINH[c % 6] / 252 - 0.5)); g.scaleBy(x: H, y: H); g.rotate(by: -0.39)
        g.setBlendMode(.plusLighter); g.setLineCap(.round)
        func hien(_ a: CGFloat) -> CGFloat { sin(a) >= 0 ? 1 : 0.82 * max(0, min(1, (abs(cos(a) * R) - 0.22) / 0.10)) }
        let al = min(1, manh) * (0.76 + 0.24 * (1 - u))
        for i in 0..<12 {
            let k = (CGFloat(i) + 0.5) / 12, a = th - (1 - k) * quet, da = quet / 24, h = hien(a)
            if h <= 0.01 { continue }
            let p = CGMutablePath(); p.move(to: CGPoint(x: cos(a - da) * R, y: sin(a - da) * S)); p.addLine(to: CGPoint(x: cos(a + da) * R, y: sin(a + da) * S))
            g.addPath(p); g.setAlpha(al * k * k * 0.64 * h); g.setStrokeColor(mau); g.setLineWidth(0.052 * k); g.strokePath()
            g.addPath(p); g.setAlpha(al * k * h); g.setStrokeColor(sang); g.setLineWidth(0.021 * k); g.strokePath()
        }
        let x = R * cos(th), y = S * sin(th), r = 0.041 + 0.012 * (1 - u), h = hien(th), q = UIImage(cgImage: art.sang(GardenArt.GLIT[c % 6]))
        for (k, a) in [(CGFloat(3.6), CGFloat(0.88)), (2.2, 0.72)] { q.draw(in: CGRect(x: x - r * k, y: y - r * k, width: 2 * r * k, height: 2 * r * k), blendMode: .plusLighter, alpha: a * al * h) }
        g.setAlpha(al * h); g.setFillColor(DuongTG.hx("#fffbe3")); g.fillEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
    }
}

/** Mặt tròn của huy hiệu đèn (lamHH, veHuyHieu 22/12): màu của khu lúc đêm, sáng dần khi đèn thắp, viền .065 ô. */
final class GardenVong: UIView {
    var vu: CGFloat = 40
    var khu = 0
    private var sv: CGFloat = 0
    private var toi = false
    private var dinh = false
    override init(frame: CGRect) { super.init(frame: frame); isOpaque = false; backgroundColor = .clear; contentMode = .redraw; isUserInteractionEnabled = false }
    required init?(coder: NSCoder) { fatalError() }
    func dat(sv: CGFloat, toi: Bool, dinh: Bool) {
        if abs(sv - self.sv) < 0.004 && toi == self.toi && dinh == self.dinh && layer.contents != nil { return }
        self.sv = sv; self.toi = toi; self.dinh = dinh
        setNeedsDisplay()
    }
    override func draw(_ rect: CGRect) {
        guard let c = UIGraphicsGetCurrentContext() else { return }
        let q = bounds.insetBy(dx: 4, dy: 4), hr = q.width / 2, k = hr / 80, cs = CGColorSpaceCreateDeviceRGB()
        let (m0, m1) = GardenArt.HH[khu % 5], nhan = UIColor(hex: "#8B9ACB")
        func toiDi(_ h: String) -> UIColor { let a = GardenArt.rgb(UIColor(hex: h)), b = GardenArt.rgb(nhan); return UIColor(red: a.0 * b.0, green: a.1 * b.1, blue: a.2 * b.2, alpha: 1) }
        func mat(_ a: UIColor, _ b: UIColor, _ mo: CGFloat) {
            guard let g = CGGradient(colorsSpace: cs, colors: [a.withAlphaComponent(mo).cgColor, b.withAlphaComponent(mo).cgColor] as CFArray, locations: [0, 1]) else { return }
            c.drawRadialGradient(g, startCenter: CGPoint(x: q.midX, y: q.minY + 66 * k), startRadius: 5 * k, endCenter: CGPoint(x: q.midX, y: q.midY), endRadius: 83 * k, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        }
        c.saveGState(); c.addEllipse(in: q); c.clip()
        mat(toiDi(m0), toiDi(m1), 1)
        c.setFillColor(DuongTG.hx("#08162c59")); c.fillEllipse(in: CGRect(x: q.midX - 30 * k, y: q.minY + 132 * k, width: 60 * k, height: 14 * k))
        if sv > 0 {
            let e = min(1, sv)
            mat(UIColor(hex: m0), UIColor(hex: m1), 0.28 * e)
            c.setFillColor(UIColor(red: 13 / 255, green: 19 / 255, blue: 49 / 255, alpha: 0.32 * e).cgColor); c.fill(q)
        }
        c.restoreGState()
        let mau: UIColor = toi ? UIColor(hex: "#FFD36E") : sv > 0 ? GardenArt.mix(UIColor(70, 82, 134), UIColor(255, 202, 103), min(1, sv)) : UIColor(hex: dinh ? "#D88F53" : "#6379AE")
        let p = UIBezierPath(ovalIn: q); p.lineWidth = 0.065 * vu
        mau.setStroke(); p.stroke()
    }
}

/** Ô số màn (viên cao 22 dp) đặt trên mặt đường và hàng 3 sao trên vành huy hiệu (bản 22/12). Tâm ô số ở (giữa, 2,4 ô từ mép trên).
    Sao dùng ảnh sao thưởng (SaoVe): giữa .39 ô, hai bên .33 ô nghiêng 13°, thấp hơn; mỗi sao một lớp riêng để nảy lần lượt khi vừa thắng (gardenStars). */
final class GardenSo: UIView {
    var vu: CGFloat = 40 { didSet { if vu != oldValue { setNeedsLayout(); setNeedsDisplay() } } }
    var so = 1 { didSet { if so != oldValue { setNeedsDisplay() } } }
    var dinh = false { didSet { if dinh != oldValue { setNeedsDisplay(); setNeedsLayout() } } }
    private var st = -1
    private var la = false
    /** Ba sao trái, giữa, phải; mỗi sao một ánh loé trắng bốn cánh ở góc trên phải (--flash). */
    private let saoL = [CALayer(), CALayer(), CALayer()]
    private let loeL = [CAShapeLayer(), CAShapeLayer(), CAShapeLayer()]
    private var dangNay = false
    private var yO: CGFloat { 2.4 * vu }
    override init(frame: CGRect) {
        super.init(frame: frame); isOpaque = false; backgroundColor = .clear; contentMode = .redraw; isUserInteractionEnabled = false
        let p = UIBezierPath()
        let pts: [(CGFloat, CGFloat)] = [(0, -1), (0.22, -0.22), (1, 0), (0.22, 0.22), (0, 1), (-0.22, 0.22), (-1, 0), (-0.22, -0.22)]
        for (j, q) in pts.enumerated() { let pt = CGPoint(x: q.0, y: q.1); if j == 0 { p.move(to: pt) } else { p.addLine(to: pt) } }
        p.close()
        for (k, l) in saoL.enumerated() {
            l.contentsGravity = .resize; l.isHidden = true
            l.shadowColor = UIColor(hex: "#ffc544").cgColor; l.shadowOffset = .zero; l.shadowOpacity = 0
            let f = loeL[k]; f.path = p.cgPath; f.fillColor = UIColor(hex: "#fffde5").cgColor; f.opacity = 0
            l.addSublayer(f)
        }
        // giữa vẽ sau cùng (nằm trên)
        for k in [0, 2, 1] { layer.addSublayer(saoL[k]) }
    }
    required init?(coder: NSCoder) { fatalError() }
    func dat(st: Int, la: Bool) {
        if st == self.st && la == self.la { return }
        self.st = st; self.la = la
        setNeedsDisplay()
        xepSao()
    }
    /** Cỡ sao (phần hình sao, không tính lề ảnh): giữa to hơn. */
    private func coSao(_ k: Int) -> CGFloat { (k == 1 ? 0.39 : 0.33) * vu }
    /** Dáng thường của sao k: hai sao bên nghiêng ra ngoài 13°. */
    private func dang(_ k: Int) -> CGAffineTransform { k == 1 ? .identity : CGAffineTransform(rotationAngle: (k == 0 ? -13 : 13) * .pi / 180) }
    override func layoutSubviews() { super.layoutSubviews(); xepSao() }
    private func xepSao() {
        CATransaction.begin(); CATransaction.setDisableActions(true)
        let X = bounds.midX, len: CGFloat = dinh ? 0.055 : 0
        for k in 0..<3 {
            let l = saoL[k]
            l.isHidden = st <= 0
            guard st > 0 else { continue }
            let S = coSao(k), P = SaoVe.le(S), sang = k < st
            l.contents = SaoVe.anh(S, sang ? 1 : 0).cgImage
            l.bounds = CGRect(x: 0, y: 0, width: S + 2 * P, height: S + 2 * P)
            l.position = CGPoint(x: X + CGFloat(k - 1) * 0.375 * vu, y: yO - ((k == 1 ? 1.770 : 1.657) + len) * vu)
            if !dangNay { l.opacity = 1; l.setAffineTransform(dang(k)) }
            // ánh loé: 55% × 70% cỡ sao, trên −18%, phải −8%
            let f = loeL[k], fw = S * 0.55, fh = S * 0.70
            f.bounds = CGRect(x: -1, y: -1, width: 2, height: 2)
            f.position = CGPoint(x: P + S * 1.08 - fw / 2, y: P - S * 0.18 + fh / 2)
            f.setAffineTransform(CGAffineTransform(scaleX: fw / 2, y: fh / 2))
        }
        CATransaction.commit()
    }
    /** Sao nảy lần lượt khi vừa thắng (gardenStars của web). t: đồng hồ cảnh, old: số sao trước đó, n: số sao giờ. */
    func nay(_ t: CGFloat, old: Int, n: Int) {
        guard n > 0, st > 0 else { return }
        func es(_ u: CGFloat) -> CGFloat { let q = u.clamped(0, 1); return q * q * (3 - 2 * q) }
        dangNay = true
        CATransaction.begin(); CATransaction.setDisableActions(true)
        var xong = true
        for j in 0..<min(3, n) {
            let l = saoL[j], earned = j >= old
            if !earned && old < n { continue }
            let tt = (t - GardenScreen.MOI_LUA - 0.105 - 0.132 * CGFloat(earned ? j - old : j)) / 0.39
            if tt >= 1 { thuong(j); continue }
            xong = false
            let u = max(0, tt), pop = pow(sin(.pi * pow(u, 0.72)), 2)
            let size = earned ? 0.35 + 0.65 * es(u / 0.5) + 0.19 * pop : 1 + 0.12 * pop
            l.opacity = Float(earned ? es(u / 0.32) : 1)
            let ty = earned ? 4 * (1 - es(u / 0.55)) : 0
            l.setAffineTransform(dang(j).concatenating(CGAffineTransform(scaleX: size, y: size)).concatenating(CGAffineTransform(translationX: 0, y: dp(ty))))
            l.shadowOpacity = pop > 0.01 ? 1 : 0; l.shadowRadius = dp(3 * pop)
            loeL[j].opacity = Float(pop)
        }
        CATransaction.commit()
        if xong { dangNay = false }
    }
    /** Trả sao j về dáng thường. */
    private func thuong(_ j: Int) {
        let l = saoL[j]
        l.setAffineTransform(dang(j)); l.shadowOpacity = 0; loeL[j].opacity = 0; l.opacity = 1
    }
    /** Hết cảnh: mọi sao về dáng thường. */
    func hetNay() {
        dangNay = false
        CATransaction.begin(); CATransaction.setDisableActions(true)
        for j in 0..<3 { thuong(j) }
        CATransaction.commit()
    }

    override func draw(_ rect: CGRect) {
        guard let c = UIGraphicsGetCurrentContext() else { return }
        let X = bounds.midX, Y = yO, cs = CGColorSpaceCreateDeviceRGB()
        let chu = "\(so)"
        let font = UIFont.systemFont(ofSize: dp(13.5), weight: .black)
        let ts = (chu as NSString).size(withAttributes: [.font: font]), w = max(dp(28), ts.width + dp(14))
        if la, let g = CGGradient(colorsSpace: cs, colors: [UIColor(255, 206, 120, 150).cgColor, UIColor(255, 206, 120, 0).cgColor] as CFArray, locations: [0, 1]) {
            c.drawRadialGradient(g, startCenter: CGPoint(x: X, y: Y), startRadius: 0, endCenter: CGPoint(x: X, y: Y), endRadius: min(dp(22), bounds.height - Y), options: [])
        }
        let r = CGRect(x: X - w / 2, y: Y - dp(11), width: w, height: dp(22)), pill = UIBezierPath(roundedRect: r, cornerRadius: dp(11)), sang = st > 0 || la
        c.saveGState(); pill.addClip()
        if sang {
            let cols = la ? [UIColor(255, 223, 131), UIColor(255, 185, 76)] : [UIColor(hex: "#F0221A33"), UIColor(hex: "#F23C2431")]
            if let g = CGGradient(colorsSpace: cs, colors: cols.map { $0.cgColor } as CFArray, locations: [0, 1]) { c.drawLinearGradient(g, start: CGPoint(x: 0, y: r.minY), end: CGPoint(x: 0, y: r.maxY), options: []) }
        } else { UIColor(14, 21, 48, 242).setFill(); c.fill(r) }
        c.restoreGState()
        if sang {
            c.saveGState()
            c.addPath(pill.cgPath); c.setLineWidth(dp(1.6)); c.replacePathWithStrokedPath(); c.clip()
            let cols = ["#ffefb5", "#d88a36", "#854222", "#eda84d"].map { UIColor(hex: $0).cgColor }
            if let g = CGGradient(colorsSpace: cs, colors: cols as CFArray, locations: [0, 0.38, 0.74, 1]) { c.drawLinearGradient(g, start: CGPoint(x: 0, y: r.minY), end: CGPoint(x: 0, y: r.maxY), options: []) }
            c.restoreGState()
        } else { pill.lineWidth = dp(1.5); DuongTG.ui("#edb964a6").setStroke(); pill.stroke() }
        if dinh {
            let o = UIBezierPath(roundedRect: r.insetBy(dx: -dp(2), dy: -dp(2)), cornerRadius: dp(13))
            o.lineWidth = dp(2); UIColor(rgb: 0xFF9A62).setStroke(); o.stroke()
        }
        let mau: UIColor, bong: UIColor?, dy: CGFloat
        if la { mau = UIColor(rgb: 0x512A0B); bong = UIColor(hex: "#FFE39F"); dy = dp(1) }
        else if st > 0 { mau = UIColor(rgb: 0xFFEDC0); bong = UIColor(rgb: 0x863917); dy = dp(1.2) }
        else { mau = UIColor(rgb: 0xD3DDFF); bong = nil; dy = 0 }
        let o = CGPoint(x: X - ts.width / 2, y: Y - ts.height / 2)
        if let b = bong { (chu as NSString).draw(at: CGPoint(x: o.x, y: o.y + dy), withAttributes: [.font: font, .foregroundColor: b]) }
        (chu as NSString).draw(at: o, withAttributes: [.font: font, .foregroundColor: mau])
    }
}

/** Một ô đất: món đang đặt (hoặc món đang xem thử), quầng ấm ở ô trống lúc trang trí, dấu khoá / dấu cộng. */
final class GardenO: UIView {
    private var calm: Bool { UIAccessibility.isReduceMotionEnabled }
    unowned let s: GardenScreen
    let o: Int
    /** Lớp chứa món, nảy quanh chân món (điểm ô đất). */
    private let monL = CALayer()
    /** Dấu ô (khoá, dấu cộng): hiện lúc trang trí. */
    let dauV = GardenDauO()
    private var khoa = ""

    init(_ s: GardenScreen, _ o: Int) {
        self.s = s; self.o = o
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        layer.addSublayer(monL)
        addSubview(dauV)
        dauV.alpha = 0
    }
    required init?(coder: NSCoder) { fatalError() }

    private var vu: CGFloat { s.vu }
    private var diem: CGPoint { s.art.V.oDat[o % 12] }
    private func R(_ x0: CGFloat, _ y0: CGFloat, _ x1: CGFloat, _ y1: CGFloat) -> CGRect { CGRect(x: x0 * vu, y: y0 * vu, width: (x1 - x0) * vu, height: (y1 - y0) * vu) }

    override func layoutSubviews() {
        super.layoutSubviews()
        let q = diem
        CATransaction.begin(); CATransaction.setDisableActions(true)
        monL.bounds = bounds
        if bounds.width > 0 && bounds.height > 0 { monL.anchorPoint = CGPoint(x: q.x * vu / bounds.width, y: q.y * vu / bounds.height) }
        monL.position = CGPoint(x: q.x * vu, y: q.y * vu)
        CATransaction.commit()
        dauV.frame = CGRect(x: q.x * vu - dp(32), y: q.y * vu - dp(32), width: dp(64), height: dp(64))
    }

    /** Món đang hiện ở ô này (nil nếu trống). */
    func capNhat(force: Bool = false) {
        let pr = s.pr
        let dang = pr.monO(o)
        let xem = o == s.oChon && !s.xemDo.isEmpty && dang != s.xemDo
        var k: String? = xem ? s.xemDo : dang
        let dong = s.dangSua && o / 12 == s.vp   // chỉ khu động mới trang trí
        let trong = dong && pr.moO(o) && k == nil
        if let kk = k, !xem, dong, s.xemDo == kk, o != s.oChon { k = nil }   // món đang xem thử ở ô khác: tạm ẩn ở đây
        let L: CGFloat = xem ? 1 : 0.66 + 0.34 * s.trongGoc(o / 3)
        let chon = o == s.oChon
        let k0 = (o == s.oChon && !s.xemDo.isEmpty) ? s.xemDo : dang
        let dau = dong && k0 == nil ? (pr.moO(o) ? (chon ? 2 : 1) : 3) : 0
        let key = "\(k ?? "-")|\(xem)|\(trong)|\(Int(L * 50))|\(dau)|\(s.bounds.width)"
        dauV.kieu = dau
        if key == khoa && !force { return }
        khoa = key
        setNeedsLayout(); layoutIfNeeded()
        CATransaction.begin(); CATransaction.setDisableActions(true)
        monL.sublayers?.forEach { $0.removeFromSuperlayer() }
        monL.removeAllAnimations()
        let q = diem
        if trong {
            let w = CALayer(); w.contents = s.art.warm
            w.frame = R(q.x - 1.05, q.y - 1.05 * 0.62, q.x + 1.05, q.y + 1.05 * 0.62)
            let a = CABasicAnimation(keyPath: "opacity"); a.fromValue = 0.16; a.toValue = 0.40; a.duration = 1.2; a.autoreverses = true; a.repeatCount = .infinity; a.isRemovedOnCompletion = false
            w.add(a, forKey: "tho"); w.opacity = 0.25
            monL.addSublayer(w)
        }
        if let k = k {
            // 22/12: mặt ô đổi theo món (cỏ, nước, gỗ, đá, cát), món nhỏ lại để không chạm đường
            let m = CALayer(); m.contents = s.art.matO(k); m.frame = R(q.x - 0.75, q.y - 0.455, q.x + 0.75, q.y + 0.455); m.opacity = Float(0.88 * (xem ? 1 : 0.8 + 0.2 * L))
            monL.addSublayer(m)
            veMon(k, q.x, q.y + 0.055, L, xem ? 0.96 : 1, xem: xem)
        }
        CATransaction.commit()
    }

    /** Hai bản của món (đêm và ngày trộn theo độ sáng L), độ đục a, trong khung r (điểm). */
    private func hai(_ k: String, _ r: CGRect, _ L: CGFloat, _ a: CGFloat) -> CALayer {
        let g = CALayer(); g.frame = r
        if L < 1, let d = s.art.monDem(k)?.cgImage {
            let n = CALayer(); n.contents = d; n.frame = g.bounds; n.opacity = Float(a); g.addSublayer(n)
        }
        if let d = s.art.mon(k)?.cgImage {
            let n = CALayer(); n.contents = d; n.frame = g.bounds; n.opacity = Float(a * L); g.addSublayer(n)
        }
        return g
    }

    /** Vẽ món k chân ở (x, y) (veMon). L: độ sáng 0..1, a: độ đục. */
    /** Tàn lửa bay lên từ đống lửa lều (vTia.push trong veMon của web: mỗi khung 5% ra một hạt cam,
        bay lên .35–.7 ô/s, lệch ±.1, sống .5–.9 s, gia tốc ngược −.2). Dùng CAEmitterLayer nên không cần tính từng khung. */
    private func tanLua(_ o: CGPoint) -> CAEmitterLayer {
        let e = CAEmitterLayer(); e.emitterPosition = o; e.emitterShape = .point; e.renderMode = .additive
        let c = CAEmitterCell(); c.contents = s.art.dot[4]
        c.birthRate = 3; c.lifetime = 0.7; c.lifetimeRange = 0.2
        c.velocity = 0.52 * vu; c.velocityRange = 0.17 * vu; c.emissionLongitude = -.pi / 2; c.emissionRange = 0.2
        c.yAcceleration = -0.2 * vu
        c.scale = 0.112 * vu / 64; c.scaleSpeed = -0.05 * vu / 64
        c.alphaSpeed = -1.1
        e.emitterCells = [c]
        return e
    }
    /** Độ mờ chập chờn của quầng món: base·(.90 + .10·sin(7t + p0)·sin(3,1t)), lặp 20π giây (cả hai sóng tròn chu kỳ). */
    static func chapChon(_ base: CGFloat, _ p0: Double) -> CAKeyframeAnimation {
        let an = CAKeyframeAnimation(keyPath: "opacity")
        an.values = GardenO.NHAP.map { NSNumber(value: Double(base) * $0) }
        an.duration = 20 * .pi; an.repeatCount = .infinity; an.isRemovedOnCompletion = false; an.calculationMode = .linear
        an.timeOffset = (p0 / 7).truncatingRemainder(dividingBy: 20 * .pi)
        return an
    }
    static func boHoatAnh(_ l: CALayer) { l.removeAllAnimations(); l.sublayers?.forEach { boHoatAnh($0) } }
    private static let NHAP: [Double] = (0...1257).map { i in let t = Double(i) * 20 * .pi / 1257; return 0.90 + 0.10 * sin(7 * t) * sin(3.1 * t) }

    /** Cỡ từng món so với ô (22/12): nằm gọn giữa đường và hàng kế. */
    private static let CO: [String: CGFloat] = ["khinh": 0.57, "cay": 0.71, "coi": 0.73, "leu": 0.80, "denda": 0.85, "xich": 0.8, "cong": 0.82, "chau": 0.86, "phun": 0.88]
    private func veMon(_ k: String, _ x: CGFloat, _ y: CGFloat, _ L: CGFloat, _ a: CGFloat, xem: Bool) {
        let sc: CGFloat = GardenO.CO[k] ?? 0.93
        let d = s.art.V.mon(k)
        let cy = y - 0.514 * sc
        let p0 = Double(x * 1.7 + y)
        let bs: CGFloat = k == "khinh" ? 0.62 : 1
        let b = CALayer(); b.contents = s.art.bong; b.frame = R(x - 0.80 * sc * bs, y - 0.20 * sc, x + 0.80 * sc * bs, y + 0.24 * sc); b.opacity = Float(0.55 * a)
        monL.addSublayer(b)
        let nhom = CALayer(); nhom.frame = monL.bounds
        var dy: CGFloat = 0
        if k == "khinh", let d = d {
            monL.addSublayer(hai("khinh_neo", R(x - sc, cy - sc, x + sc, cy + sc), L, a))
            dy = -0.30 * sc
            let neo = d["neo"] as? [Any] ?? []
            let day = CAShapeLayer()
            let path = UIBezierPath()
            for (j, v) in neo.enumerated() {
                let n = GardenData.pt(v)
                let sg: CGFloat = j == 1 ? 1 : -1
                path.move(to: CGPoint(x: (x + n.x * sc) * vu, y: (cy + n.y * sc) * vu))
                path.addQuadCurve(to: CGPoint(x: (x + sg * 0.12 * sc) * vu, y: (y - 0.06 * sc + dy) * vu), controlPoint: CGPoint(x: (x + sg * 0.28 * sc) * vu, y: (y - 0.05 * sc) * vu))
            }
            day.path = path.cgPath; day.fillColor = UIColor.clear.cgColor; day.strokeColor = UIColor(217, 195, 154, 190).cgColor; day.lineWidth = 0.018 * vu
            day.opacity = Float(a)
            monL.addSublayer(day)
        }
        nhom.addSublayer(hai(k, R(x - sc, cy - sc + dy, x + sc, cy + sc + dy), L, a))
        if let d = d {
            if let du = d["du"] as? [Any] {
                // xích đu: phần đu đung đưa nhẹ quanh chỗ treo
                let py = cy + GardenData.so(du[safe: 1]) * sc
                let v = hai("xich_v", R(x - sc, cy - sc, x + sc, cy + sc), L, a)
                v.anchorPoint = CGPoint(x: 0.5, y: (py - (cy - sc)) / (2 * sc))
                v.position = CGPoint(x: x * vu, y: py * vu)
                let an = CABasicAnimation(keyPath: "transform.scale.y"); an.fromValue = 0.95; an.toValue = 1.05; an.duration = .pi / 1.7
                an.autoreverses = true; an.repeatCount = .infinity; an.isRemovedOnCompletion = false; an.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                v.add(an, forKey: "du")
                nhom.addSublayer(v)
            }
            for e in (d["quay"] as? [[Any]] ?? []) {
                let Rr = GardenData.so(e[safe: 2]) / 0.97 * sc
                let cx = x + GardenData.so(e[safe: 0]) * sc, cyy = cy + GardenData.so(e[safe: 1]) * sc
                let v = hai(e[safe: 3] as? String ?? "", R(cx - Rr, cyy - Rr, cx + Rr, cyy + Rr), L, a)
                let tv = Double(GardenData.so(e[safe: 4], 1))
                let an = CABasicAnimation(keyPath: "transform.rotation.z")
                an.fromValue = p0.truncatingRemainder(dividingBy: 2 * .pi); an.toValue = p0.truncatingRemainder(dividingBy: 2 * .pi) + 2 * .pi
                an.duration = 2 * .pi / max(0.1, tv); an.repeatCount = .infinity; an.isRemovedOnCompletion = false
                v.add(an, forKey: "quay")
                nhom.addSublayer(v)
            }
            if a >= 0.5 {
                for v in (d["sang"] as? [Any] ?? []) {
                    let q = GardenData.pt(v)
                    let r = (k == "denda" ? 0.85 : k == "leu" ? 0.80 : 0.60) * sc
                    let l = CALayer(); l.contents = s.art.warm
                    let cx = x + q.x * sc, cyy = cy + q.y * sc + dy
                    l.frame = R(cx - r, cyy - r, cx + r, cyy + r); l.opacity = Float(0.62 * a)
                    if !calm { l.add(GardenO.chapChon(0.62 * a, p0), forKey: "chapchon") }   // nh = .90 + .10·sin(7t+p0)·sin(3,1t)
                    nhom.addSublayer(l)
                }
                if let la = (d["lua"] as? [Any])?.first {
                    let q = GardenData.pt(la), r = 0.42 * sc
                    let l = CALayer(); l.contents = s.art.warm
                    l.frame = R(x + q.x * sc - r, cy + q.y * sc - r, x + q.x * sc + r, cy + q.y * sc + r)
                    l.opacity = Float(0.9 * a)
                    if !calm {
                        let an = CABasicAnimation(keyPath: "opacity"); an.fromValue = 0.54 * a; an.toValue = 0.9 * a; an.duration = .pi / 13; an.autoreverses = true; an.repeatCount = .infinity; an.isRemovedOnCompletion = false
                        an.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                        l.add(an, forKey: "lua")
                    }
                    nhom.addSublayer(l)
                    if !calm { nhom.addSublayer(tanLua(CGPoint(x: (x + q.x * sc) * vu, y: (cy + q.y * sc) * vu))) }
                }
                for (j, v) in (d["den"] as? [[Any]] ?? []).enumerated() {
                    let ci = (v[safe: 2] as? NSNumber)?.intValue ?? 0
                    let cx = x + GardenData.so(v[safe: 0]) * sc, cyy = cy + GardenData.so(v[safe: 1]) * sc, r = 0.15 * sc
                    let l = CALayer(); l.contents = s.art.dot[[3, 0, 2, 1][ci % 4]]
                    l.frame = R(cx - r, cyy - r, cx + r, cyy + r); l.opacity = Float(0.5 * a)
                    let an = CABasicAnimation(keyPath: "opacity"); an.fromValue = 0.25 * a; an.toValue = a; an.duration = 1.75
                    an.autoreverses = true; an.repeatCount = .infinity; an.isRemovedOnCompletion = false; an.timeOffset = Double(ci) * 0.87 + Double(j) * 0.11
                    l.add(an, forKey: "nhay"); nhom.addSublayer(l)
                }
            }
        }
        if a >= 0.5 { hieuUng(k, d, Double(x), Double(y), Double(cy), Double(sc), Double(a), p0, nhom) }
        if k == "khinh" {
            // khinh khí cầu bồng bềnh
            let an = CABasicAnimation(keyPath: "transform.translation.y"); an.fromValue = -0.09 * sc * vu; an.toValue = 0.09 * sc * vu
            an.duration = .pi / 0.8; an.autoreverses = true; an.repeatCount = .infinity; an.isRemovedOnCompletion = false; an.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            nhom.add(an, forKey: "bay")
        } else if k == "tho" {
            // đôi thỏ thỉnh thoảng nhảy
            let an = CAKeyframeAnimation(keyPath: "transform.translation.y")
            an.values = [0, -0.11 * sc * vu, 0, -0.11 * sc * vu, 0, 0]
            an.keyTimes = [0, 0.062, 0.124, 0.186, 0.247, 1]
            an.duration = 3.4; an.repeatCount = .infinity; an.isRemovedOnCompletion = false; an.timeOffset = p0.truncatingRemainder(dividingBy: 3.4)
            nhom.add(an, forKey: "nhay")
        }
        // Giảm chuyển động: món đứng yên (bỏ mọi hoạt ảnh lặp: quay, đung đưa, bồng bềnh, khói, nước…), như calm của web
        if calm { GardenO.boHoatAnh(nhom) }
        monL.addSublayer(nhom)
        if xem {
            // 21/12: elip nét đứt thành quầng vàng dẹt (scale 1 × .63, shine r 1,05 #ffc04b, .67)
            let v = CALayer()
            v.contents = s.art.sang("#ffc04b"); v.compositingFilter = "plusL"; v.opacity = 0.67
            v.frame = R(x - 1.05, y - 0.055 - 1.05 * 0.63, x + 1.05, y - 0.055 + 1.05 * 0.63)
            monL.insertSublayer(v, at: 1)
            let n = CABasicAnimation(keyPath: "transform.scale"); n.fromValue = 0.982; n.toValue = 1.018; n.duration = .pi / 4
            n.autoreverses = true; n.repeatCount = .infinity; n.isRemovedOnCompletion = false; n.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            monL.add(n, forKey: "xem")
        }
    }

    // ---------- hiệu ứng sống của món (theo veMon / buomVe của bản web) ----------
    // Mọi chuyển động đều tuần hoàn theo đồng hồ t của bản web, nên làm bằng hoạt cảnh Core Animation lặp mãi
    // (chạy ở tiến trình vẽ của hệ thống, không tốn vòng lặp khung hình): mỗi hạt một hoạt cảnh, lệch pha bằng timeOffset.
    // Đơn vị trong bản web là ô vườn; ở đây nhân vu ra điểm. Các lớp nằm trong nhom nên di chuyển cùng món.

    /** Số dư dương của a chia b (timeOffset phải ≥ 0). */
    private func du(_ a: Double, _ b: Double) -> Double { let r = a.truncatingRemainder(dividingBy: b); return r < 0 ? r + b : r }
    private func kf(_ path: String, _ vals: [Any]) -> CAKeyframeAnimation { let an = CAKeyframeAnimation(keyPath: path); an.values = vals; return an }
    /** Gộp các hoạt cảnh khung khoá thành một vòng chu kỳ T giây, lặp mãi, bắt đầu ở pha lech giây. */
    private func vongLap(_ T: Double, _ lech: Double, _ ds: [CAAnimation]) -> CAAnimationGroup {
        for d in ds { d.duration = T }
        let g = CAAnimationGroup(); g.animations = ds; g.duration = T
        g.repeatCount = .infinity; g.isRemovedOnCompletion = false; g.timeOffset = du(lech, T)
        return g
    }
    /** Chấm tròn bán kính r (điểm), tâm ở position. */
    private func cham(_ r: CGFloat, _ mau: CGColor) -> CALayer {
        let l = CALayer(); l.bounds = CGRect(x: 0, y: 0, width: 2 * r, height: 2 * r); l.cornerRadius = r; l.backgroundColor = mau
        return l
    }

    /** Khói bàn trà, chữ z ghế ngủ, nước phun, bướm bay quanh chậu hoa / cổng. Chỉ vẽ khi món đủ rõ (a ≥ 0.5). */
    private func hieuUng(_ k: String, _ d: [String: Any]?, _ x: Double, _ y: Double, _ cy: Double, _ sc: Double, _ a: Double, _ p0: Double, _ nhom: CALayer) {
        let u = Double(vu)
        let N = 30
        let us = (0...N).map { Double($0) / Double(N) }

        // bàn trà: ba làn khói trắng bốc lên từ khoi[0]; u = (t*.35 + i/3) % 1
        if k == "ban", let p = (d?["khoi"] as? [Any])?.first {
            let q = GardenData.pt(p)
            let px = x + Double(q.x) * sc, py = cy + Double(q.y) * sc
            let rMax = 0.07 * sc, T = 1 / 0.35
            for i in 0..<3 {
                let l = cham(CGFloat(rMax * u), UIColor.white.cgColor)
                l.position = CGPoint(x: px * u, y: py * u); l.opacity = 0
                let vt = us.map { v in NSValue(cgPoint: CGPoint(x: (px + sin(v * 5 + Double(i)) * 0.04 * sc) * u, y: (py - v * 0.36 * sc) * u)) }
                let co = us.map { v in (0.025 + 0.045 * v) / 0.07 }
                let mo = us.map { v in 0.34 * sin(v * .pi) * a }
                l.add(vongLap(T, Double(i) / 3 * T, [kf("position", vt), kf("transform.scale", co), kf("opacity", mo)]), forKey: "khoi")
                nhom.addSublayer(l)
            }
        }

        // ghế: chữ "z" trắng đậm bay lên lượn nhẹ rồi tan; u = (t*.3) % 1. Toạ độ là chân trái dòng chữ (fillText).
        if k == "ghe", let ng = d?["ngu"], let z = GardenChuZ.anh {
            let n = GardenData.pt(ng)
            let T = 1 / 0.3, cMax = 0.18 * sc * u   // cỡ chữ lớn nhất (điểm)
            let l = CALayer(); l.contents = z.img
            l.bounds = CGRect(x: 0, y: 0, width: CGFloat(cMax) * z.rong, height: CGFloat(cMax) * z.cao)
            l.anchorPoint = CGPoint(x: 0, y: z.dong)
            l.minificationFilter = .trilinear
            l.opacity = 0
            let vt = us.map { v in NSValue(cgPoint: CGPoint(x: (x + (Double(n.x) + 0.06 + 0.10 * sin(v * 4)) * sc) * u, y: (cy + (Double(n.y) - 0.12 - 0.40 * v) * sc) * u)) }
            let co = us.map { v in (0.12 + 0.06 * v) / 0.18 }
            let mo = us.map { v in sin(v * .pi) * 0.9 * a }
            l.position = vt[0].cgPointValue
            l.add(vongLap(T, 0, [kf("position", vt), kf("transform.scale", co), kf("opacity", mo)]), forKey: "z")
            nhom.addSublayer(l)
        }

        // đài phun: 34 giọt hai tầng (tầng trên từ đỉnh xuống giữa, tầng dưới từ giữa xuống bồn), xếp vòng theo góc vàng
        if k == "phun", let nu = d?["nuoc"] as? [String: Any] {
            func so(_ key: String, _ j: Int) -> Double { Double(GardenData.so((nu[key] as? [Any])?[safe: j])) }
            let mau = UIColor(rgb: 0xDDF3FF).cgColor
            for i in 0..<34 {
                let lop = i % 3 != 0
                let T = 1 / (lop ? 0.85 : 1.1), g = Double(i) * 2.399
                let (y0, y1, r0, r1) = lop ? (so("giua", 0), so("duoi", 0) - 0.12, 0.33, 0.50) : (so("dinh", 1), so("giua", 0), 0.02, 0.27)
                let l = cham(CGFloat((0.020 + 0.008 * Double(i % 2)) * sc * u), mau)
                let vt = us.map { v -> NSValue in
                    let r = r0 + (r1 - r0) * v
                    let xx = cos(g) * r
                    let yy = y0 + (y1 - y0) * v * v - (lop ? 0.10 : 0.22) * v * (1 - v) * 2 + sin(g) * r * 0.42 * (lop ? 1 : 0.7) * v
                    return NSValue(cgPoint: CGPoint(x: (x + xx * sc) * u, y: (cy + yy * sc) * u))
                }
                let mo = us.map { v in (0.55 + 0.4 * (1 - v)) * a }
                l.position = vt[0].cgPointValue; l.opacity = 0
                l.add(vongLap(T, Double(i) * 0.381 * T, [kf("position", vt), kf("opacity", mo)]), forKey: "nuoc")
                nhom.addSublayer(l)
            }
        }

        // chậu hoa: một bướm vàng; cổng hoa: bướm vàng và bướm xanh
        if k == "chau" || k == "cong" {
            let ds: [(Int, Double)] = k == "chau" ? [(0xFFE08A, -0.1)] : [(0xFFE08A, -0.1), (0xBFE3FF, 0.2)]
            let by = y - (k == "chau" ? 1.14 : 1.25) * sc
            for (i, b) in ds.enumerated() { nhom.addSublayer(buom(x + b.1 * sc, by, UIColor(rgb: b.0).cgColor, p0 + Double(i) * 3, a * 0.95)) }
        }
    }

    /** buomVe: bướm lượn quanh (x, y) (ô vườn). Đường bay là tổng ba sóng sin (mỗi sóng một hoạt cảnh cộng dồn, nên lệch nhau
     *  mãi như bản web); cánh vỗ f = .25 + .75|sin(9t + p)|; nghiêng ±.25 rad theo chiều bay ngang. Cỡ bướm tính theo ô, không theo sc. */
    private func buom(_ x: Double, _ y: Double, _ mau: CGColor, _ p: Double, _ a: Double) -> CALayer {
        let u = Double(vu), s = CGFloat(0.3 * u)
        let khung = CGRect(x: -s, y: -s, width: 2 * s, height: 2 * s)   // gốc toạ độ ở giữa lớp
        let b = CALayer(); b.bounds = khung; b.position = CGPoint(x: x * u, y: y * u); b.opacity = Float(a)
        func elip(_ m: CGMutablePath, _ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double, _ goc: Double) {
            let t = CGAffineTransform(translationX: CGFloat(cx * u), y: CGFloat(cy * u)).rotated(by: CGFloat(goc))
            m.addEllipse(in: CGRect(x: -rx * u, y: -ry * u, width: 2 * rx * u, height: 2 * ry * u), transform: t)
        }
        func canh(_ f: Double) -> CGPath {
            let m = CGMutablePath()
            for sg in [-1.0, 1.0] {
                elip(m, sg * 0.055 * f, -0.02, 0.062 * f, 0.062, sg * 0.5)
                elip(m, sg * 0.042 * f, 0.045, 0.044 * f, 0.040, sg * -0.3)
            }
            return m
        }
        let cL = CAShapeLayer(); cL.bounds = khung; cL.position = .zero; cL.fillColor = mau; cL.path = canh(1)
        let vo = kf("path", (0...12).map { j in canh(0.25 + 0.75 * abs(sin(Double(j) / 12 * .pi))) })
        vo.duration = .pi / 9; vo.repeatCount = .infinity; vo.isRemovedOnCompletion = false; vo.timeOffset = du(p, .pi) / 9
        cL.add(vo, forKey: "vo")
        b.addSublayer(cL)
        let than = CAShapeLayer(); than.bounds = khung; than.position = .zero; than.fillColor = UIColor(rgb: 0x2B2140).cgColor
        let tm = CGMutablePath(); elip(tm, 0, 0.01, 0.012, 0.055, 0); than.path = tm
        b.addSublayer(than)
        // X = x + .42 sin(.7t + p) + .10 sin(1.9t + 2p); Y = y + .16 sin(1.1t + 1.7p)
        func song(_ khoa: String, _ path: String, _ bien: Double, _ w: Double, _ pha: Double) {
            let an = kf(path, (0...48).map { j in sin(Double(j) / 48 * 2 * .pi) * bien * u })
            an.isAdditive = true; an.duration = 2 * .pi / w; an.repeatCount = .infinity; an.isRemovedOnCompletion = false
            an.timeOffset = du(pha, 2 * .pi) / w
            b.add(an, forKey: khoa)
        }
        song("x1", "position.x", 0.42, 0.7, p)
        song("x2", "position.x", 0.10, 1.9, 2 * p)
        song("y1", "position.y", 0.16, 1.1, 1.7 * p)
        // h = cos(.7t + p) > 0 ? 1 : -1 → nghiêng .25h
        let ng = kf("transform.rotation.z", [0.25, -0.25, 0.25])
        ng.calculationMode = .discrete; ng.keyTimes = [0, 0.25, 0.75, 1]
        ng.duration = 2 * .pi / 0.7; ng.repeatCount = .infinity; ng.isRemovedOnCompletion = false; ng.timeOffset = du(p, 2 * .pi) / 0.7
        b.add(ng, forKey: "nghieng")
        return b
    }

    /** Món vừa đặt nảy lên từ chân (sau tre giây). */
    func nay(sau tre: Double) {
        CATransaction.begin(); CATransaction.setDisableActions(true)
        monL.opacity = tre > 0 ? 0 : 1
        CATransaction.commit()
        let f = { [weak self] in
            guard let self = self else { return }
            CATransaction.begin(); CATransaction.setDisableActions(true); self.monL.opacity = 1; CATransaction.commit()
            let a = CAKeyframeAnimation(keyPath: "transform.scale")
            a.values = stride(from: 0.0, through: 1.0, by: 0.04).map { u -> Double in max(0.01, 1 + pow(2, -9 * u) * sin((u * 9 - 0.75) * 2.09)) }
            a.duration = 0.55
            self.monL.add(a, forKey: "nay")
        }
        if tre > 0 { after(tre, f) } else { f() }
    }
}

/** Dấu ô đất lúc trang trí (cỡ theo dp, không theo ô vườn): 1 ô trống (dấu cộng), 2 ô đang chọn, 3 ô còn khoá. */
final class GardenDauO: UIView {
    var kieu = 0 { didSet { if kieu != oldValue { setNeedsDisplay(); isHidden = kieu == 0 } } }
    override init(frame: CGRect) { super.init(frame: frame); isOpaque = false; backgroundColor = .clear; contentMode = .redraw; isUserInteractionEnabled = false; isHidden = true }
    required init?(coder: NSCoder) { fatalError() }
    override func draw(_ rect: CGRect) {
        guard let c = UIGraphicsGetCurrentContext(), kieu > 0 else { return }
        let X = bounds.midX, Y = bounds.midY
        if kieu == 3 {
            Ui.kit?.img("ikhoa")?.draw(in: CGRect(x: X - dp(15), y: Y - dp(23.5), width: dp(30), height: dp(34)), blendMode: .normal, alpha: 0.72)
            return
        }
        let chon = kieu == 2
        if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor(255, 206, 120, 110).cgColor, UIColor(255, 206, 120, 0).cgColor] as CFArray, locations: [0, 1]) {
            c.drawRadialGradient(g, startCenter: CGPoint(x: X, y: Y), startRadius: 0, endCenter: CGPoint(x: X, y: Y), endRadius: dp(30), options: [])
        }
        let o = UIBezierPath(arcCenter: CGPoint(x: X, y: Y), radius: dp(19), startAngle: 0, endAngle: 2 * .pi, clockwise: true)
        (chon ? UIColor(rgb: 0xF4B547) : UIColor(14, 21, 48, 199)).setFill(); o.fill()
        let v = UIBezierPath(arcCenter: CGPoint(x: X, y: Y), radius: dp(20), startAngle: 0, endAngle: 2 * .pi, clockwise: true)
        v.lineWidth = dp(2); UIColor(255, 220, 138, 191).setStroke(); v.stroke()
        let h = dp(7)
        let pl = UIBezierPath()
        pl.move(to: CGPoint(x: X - h, y: Y)); pl.addLine(to: CGPoint(x: X + h, y: Y))
        pl.move(to: CGPoint(x: X, y: Y - h)); pl.addLine(to: CGPoint(x: X, y: Y + h))
        pl.lineWidth = dp(3); pl.lineCapStyle = .round
        (chon ? UIColor(rgb: 0x2B2140) : UIColor(rgb: 0xFFDC8A)).setStroke(); pl.stroke()
    }
}

/** Bánh răng ngọc trai của nút Cài đặt (glyph "settings" mới của HUD 21/12, gearIconPath của web): 8 răng bo, r 22 → 30, tâm (32, 31),
    lỗ giữa r 10; khung -2 -2 68 68. Ba lớp: bóng dời (0, 2,4) #8a9bcb viền #65361f 3,6; mặt ngọc trai viền #6d402a 2,5; nét sáng trắng 2,5. */
final class GardenBanhRang: UIView {
    override init(frame: CGRect) { super.init(frame: frame); isOpaque = false; backgroundColor = .clear; contentMode = .redraw; isUserInteractionEnabled = false }
    required init?(coder: NSCoder) { fatalError() }
    private static let hinh: CGPath = {
        func P(_ d: CGFloat, _ r: CGFloat) -> CGPoint { let a = d * .pi / 180; return CGPoint(x: 32 + r * cos(a), y: 31 + r * sin(a)) }
        let p = CGMutablePath()
        p.move(to: P(-15, 22))
        for k in 0..<8 {
            let d = CGFloat(k) * 45
            p.addLine(to: P(d - 11, 27)); p.addQuadCurve(to: P(d - 6, 30), control: P(d - 10, 30))
            p.addLine(to: P(d + 6, 30)); p.addQuadCurve(to: P(d + 11, 27), control: P(d + 10, 30))
            p.addLine(to: P(d + 15, 22))
            p.addArc(center: CGPoint(x: 32, y: 31), radius: 22, startAngle: (d + 15) * .pi / 180, endAngle: (d + 30) * .pi / 180, clockwise: false)
        }
        p.closeSubpath()
        p.addEllipse(in: CGRect(x: 22, y: 21, width: 20, height: 20))
        return p
    }()
    /** Ảnh bánh răng có lề như ảnh biểu tượng của kit (118 × 122), dùng cho phím Cài đặt cạnh nút "?". */
    static let anhPhim: UIImage = {
        let f = UIGraphicsImageRendererFormat(); f.scale = 3; f.opaque = false; f.preferredRange = .standard
        return UIGraphicsImageRenderer(size: CGSize(width: 59, height: 61), format: f).image { c in
            c.cgContext.translateBy(x: 6.5, y: 7.5)
            ve(c.cgContext, CGSize(width: 46, height: 46))
        }
    }()
    override func draw(_ rect: CGRect) { if let c = UIGraphicsGetCurrentContext() { GardenBanhRang.ve(c, bounds.size) } }
    private static func ve(_ c: CGContext, _ co: CGSize) {
        let k = min(co.width, co.height) / 68
        c.translateBy(x: (co.width - 68 * k) / 2 + 2 * k, y: (co.height - 68 * k) / 2 + 2 * k); c.scaleBy(x: k, y: k)
        let h = GardenBanhRang.hinh
        c.setLineJoin(.round); c.setLineCap(.round)
        c.saveGState(); c.translateBy(x: 0, y: 2.4)
        c.addPath(h); c.setStrokeColor(UIColor(hex: "#65361f").cgColor); c.setLineWidth(3.6); c.strokePath()
        c.addPath(h); c.setFillColor(UIColor(hex: "#8a9bcb").cgColor); c.fillPath(using: .evenOdd)
        c.restoreGState()
        c.addPath(h); c.setStrokeColor(UIColor(hex: "#6d402a").cgColor); c.setLineWidth(2.5); c.strokePath()
        c.saveGState(); c.addPath(h); c.clip(using: .evenOdd)
        if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: ["#ffffff", "#f7fcff", "#d7eaff", "#b5c9ee"].map { UIColor(hex: $0).cgColor } as CFArray, locations: [0, 0.53, 0.9, 1]) {
            c.drawLinearGradient(g, start: CGPoint(x: 0, y: 1), end: CGPoint(x: 0, y: 61), options: [])
        }
        c.restoreGState()
        c.addPath(CaiDat.duong("M25 16Q32 13 39 16")); c.setStrokeColor(UIColor.white.cgColor); c.setLineWidth(2.5); c.strokePath()
    }
}

/** Chữ "z" trắng đậm bo tròn (ghế ngủ), vẽ sẵn một lần ở cỡ 64. rong / cao: tỉ lệ so với cỡ chữ; dong: vị trí dòng chân chữ (0..1 từ trên). */
private enum GardenChuZ {
    static let anh: (img: CGImage, rong: CGFloat, cao: CGFloat, dong: CGFloat)? = {
        let c: CGFloat = 64
        var f = UIFont.systemFont(ofSize: c, weight: .black)
        if let d = f.fontDescriptor.withDesign(.rounded) { f = UIFont(descriptor: d, size: c) }
        let at: [NSAttributedString.Key: Any] = [.font: f, .foregroundColor: UIColor.white]
        let w = ceil(("z" as NSString).size(withAttributes: at).width)
        let h = ceil(f.lineHeight)
        let fm = UIGraphicsImageRendererFormat(); fm.scale = 1; fm.opaque = false
        let im = UIGraphicsImageRenderer(size: CGSize(width: w, height: h), format: fm).image { _ in ("z" as NSString).draw(at: .zero, withAttributes: at) }
        guard let cg = im.cgImage else { return nil }
        return (cg, w / c, h / c, f.ascender / h)
    }()
}

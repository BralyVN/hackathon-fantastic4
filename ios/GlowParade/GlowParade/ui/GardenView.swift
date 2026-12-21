// Phần vẽ của khu vườn lớn (chuyển từ ui/GardenView.kt: veNen, veNha, veDen, veTrangTri, veMon, veNut), viết lại bằng UIKit / CALayer.
// Mỗi khu (20 màn) là một GardenKhu nằm trong dải cuộn 100 màn (khu 1 dưới cùng). Toạ độ vườn tính bằng ô: rộng 10, cao 28,5;
// vu điểm một ô. Không vẽ lại cả màn hình mỗi khung: ảnh lớn là CALayer tĩnh, chỉ những gì đang chuyển động mới đổi.
// Ánh sáng: vườn đêm, rồi vườn ngày lộ ra qua mặt nạ tròn mờ ở mỗi chỗ có đèn (giống "vườn đêm + vườn ngày" của bản web);
// lớp nền này được đệm thành ảnh (shouldRasterize) nên cuộn không phải ghép lại.
import UIKit

/** Một khu vườn trong dải cuộn: nền đêm/ngày, nhà, món trang trí, đèn và ô số của 20 màn. */
final class GardenKhu: UIView {
    unowned let s: GardenScreen
    let p: Int
    private var art: GardenArt { s.art }
    private var V: GardenData { s.art.V }

    private let nenL = CALayer()
    private let demL = CALayer()
    private let ngayL = CALayer()
    private let matNaL = CALayer()
    private let mauL = CALayer()
    private let moL = CAGradientLayer()
    /** Mọi thứ vẽ theo ô vườn nằm trong veV: toạ độ trong khung = ô × vu. */
    let veV = UIView()
    private let nhaV = UIView()
    private let doV = UIView()
    private let denV = UIView()
    /** Đàn lượn quanh các đèn đã thắng: trên đèn, dưới ô số (veDanVuon của web; ô số của web là phần tử trang, nằm trên canvas). */
    private let danV = UIView()
    /** Ô số và hàng sao của mọi đèn. */
    private let soVV = UIView()
    /** Hạt sáng (tia) của khu này. */
    let tiaL = CALayer()
    private(set) var dens = [Int: GardenDen]()
    private(set) var oV = [GardenO]()
    private var sangDen = [Int: (CALayer, CALayer?)]()
    private var sangGoc = [CALayer]()
    private var nhaSangL: CALayer?

    init(_ s: GardenScreen, _ p: Int) {
        self.s = s; self.p = p
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        layer.addSublayer(nenL)
        nenL.addSublayer(demL); nenL.addSublayer(ngayL); nenL.addSublayer(mauL)
        ngayL.mask = matNaL
        // lớp nền đứng yên phần lớn thời gian: đệm thành ảnh để lúc cuộn chỉ việc dời đi
        nenL.shouldRasterize = true
        nenL.rasterizationScale = 2
        nenL.backgroundColor = UIColor(11, 20, 32).cgColor
        if p > 0 {
            // đáy khu này mờ dần 72 dp để lộ trời của khu bên dưới (mask-image của bản web)
            moL.colors = [UIColor.black.cgColor, UIColor.black.cgColor, UIColor.clear.cgColor]
            nenL.mask = moL
        }
        for v in [veV, nhaV, doV, denV, danV, soVV] { v.isUserInteractionEnabled = false; v.backgroundColor = .clear }
        addSubview(veV)
        veV.addSubview(nhaV); veV.addSubview(doV); veV.addSubview(denV); veV.addSubview(danV); veV.addSubview(soVV)
        veV.layer.addSublayer(tiaL)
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

    /** Dựng lại toàn bộ khu theo cỡ màn hình hiện tại. */
    func xep() {
        let vu = s.vu
        let W = V.w * vu, H = V.h * vu
        frame = CGRect(x: 0, y: s.tren(p), width: s.bounds.width, height: H)
        let r = CGRect(x: s.vox, y: 0, width: W, height: H)
        CATransaction.begin(); CATransaction.setDisableActions(true)
        nenL.frame = r
        for l in [demL, ngayL, mauL] { l.frame = nenL.bounds }
        matNaL.frame = ngayL.bounds
        if p > 0 {
            moL.frame = nenL.bounds
            let mo = dp(72)
            moL.locations = [0, NSNumber(value: Double(max(0, (H - mo) / H))), 1]
        }
        veV.frame = r
        for v in [nhaV, doV, denV, danV, soVV] { v.frame = veV.bounds }
        tiaL.frame = veV.bounds
        CATransaction.commit()
        napNen()
        dungO()
        dungDen()
        veNha()
        veSang()
    }

    private func napNen() {
        if let d = art.nenDem(p) { demL.contents = d.cgImage }
        if let n = art.nenNgay(p) { ngayL.contents = n.cgImage; return }
        art.nap(p) { [weak self] d, n in
            guard let self = self else { return }
            CATransaction.begin(); CATransaction.setDisableActions(true)
            self.demL.contents = d?.cgImage
            self.ngayL.contents = n?.cgImage
            CATransaction.commit()
        }
    }

    // ---------- ánh sáng ----------
    /** Một chỗ sáng: vườn ngày lộ qua mặt nạ tròn (x, y, bán kính R, dẹt dọc ky), độ sáng a, ánh màu col. */
    @discardableResult
    private func sang(_ x: CGFloat, _ y: CGFloat, _ R: CGFloat, _ a: CGFloat, ky: CGFloat = 1, col: UIColor? = nil) -> (CALayer, CALayer?) {
        let m = CALayer()
        tron(m, art.matNa, x, y, R, ky: ky)
        m.opacity = Float(min(1, max(0, a)))
        matNaL.addSublayer(m)
        var c: CALayer? = nil
        if let col = col {
            let l = CALayer()
            tron(l, art.warmMau(col), x, y, R * 0.9, ky: ky)
            l.opacity = Float(min(1, max(0, a)) * 0.32)
            mauL.addSublayer(l)
            c = l
        }
        return (m, c)
    }

    /** Dựng lại mọi chỗ sáng của khu (đổi khi có đèn mới, món mới, góc sáng trọn). */
    func veSang() {
        CATransaction.begin(); CATransaction.setDisableActions(true)
        matNaL.sublayers?.forEach { $0.removeFromSuperlayer() }
        mauL.sublayers?.forEach { $0.removeFromSuperlayer() }
        sangDen.removeAll(); sangGoc.removeAll()
        let pr = s.pr
        let NX = V.nha.x, NY = V.nha.y + 0.30
        sang(NX, NY - 0.2, 2.5, 0.6, col: UIColor(255, 190, 110))
        for i in s.manV(p) where pr.stars(i) > 0 {
            let c = s.choDen(i)
            let e = s.denMo(i)?.s ?? 1
            let col = GardenArt.mix(GardenArt.GLIT[art.mauDen(i)], UIColor(255, 214, 150), 0.55)
            sangDen[i] = sang(c.x, c.y - 0.35, 0.6 + 1.75 * e, 0.80 * min(1, e * 1.6), col: col)
        }
        for k in 0..<4 {
            let so = s.trongGoc(p * 4 + k)
            sangGoc.append(sang(5, V.choJ(k * 5).y - 1.75, 5.8, 0.56 * so, ky: 0.46).0)
        }
        for j in 0..<12 {
            let o = p * 12 + j
            guard let k = pr.monO(o), (s.vNo[o] ?? 0) >= 0 else { continue }
            let q = V.oDat[j]
            sang(q.x, q.y - 0.35, 1.5 * (GardenKhu.SANG_TO.contains(k) ? 1.25 : 1), 0.62, ky: 0.86)
        }
        if s.soXongV(p) == s.VM {
            // cả khu sáng trọn: vườn ngày phủ khắp (62%)
            let l = CALayer(); l.backgroundColor = UIColor.white.cgColor; l.frame = matNaL.bounds; l.opacity = 0.62
            matNaL.addSublayer(l)
        }
        nhaSangL?.opacity = Float(0.40 + 0.6 * CGFloat(s.soXongV(p)) / CGFloat(s.VM))
        CATransaction.commit()
    }

    /** Món có đèn: sáng rộng hơn. */
    static let SANG_TO: Set<String> = ["denda", "leu", "cay", "coi", "b7", "b13", "b15", "k7", "n3", "n7", "n15", "d2", "d6"]

    /** Cập nhật chỗ sáng của đèn màn i đang diễn cảnh sáng lên (e: 0..1). */
    func capNhatSangDen(_ i: Int, _ e: CGFloat) {
        CATransaction.begin(); CATransaction.setDisableActions(true)
        if sangDen[i] == nil, s.pr.stars(i) > 0 {
            let col = GardenArt.mix(GardenArt.GLIT[art.mauDen(i)], UIColor(255, 214, 150), 0.55)
            let c = s.choDen(i)
            sangDen[i] = sang(c.x, c.y - 0.35, 0.6, 0, col: col)
        }
        if let (m, col) = sangDen[i] {
            let c = s.choDen(i)
            let R = 0.6 + 1.75 * e, a = 0.80 * min(1, e * 1.6)
            tron(m, art.matNa, c.x, c.y - 0.35, R)
            m.opacity = Float(a)
            if let col = col { col.frame = khung(c.x - R * 0.9, c.y - 0.35 - R * 0.9, c.x + R * 0.9, c.y - 0.35 + R * 0.9); col.opacity = Float(a * 0.32) }
        }
        CATransaction.commit()
    }
    /** Cập nhật độ sáng góc k (0..3 trong khu) lúc vừa sáng trọn. */
    func capNhatSangGoc(_ k: Int, _ so: CGFloat) {
        guard k >= 0, k < sangGoc.count else { return }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        sangGoc[k].opacity = Float(0.56 * so)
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
        dungDan(lai: true)
    }
    func capNhatDen() { for d in dens.values { d.capNhat() }; dungDan() }

    // ---------- đàn quanh đèn (veDanVuon của web) ----------
    /** Một con trong đàn quanh đèn: k = 0 là đầu đàn (quầng + thân), còn lại là chấm sáng có lõi trắng. */
    private final class Con {
        let s: Int, k: Int, c: Int, p: CGFloat, v: CGFloat
        let L = CALayer()
        let Q: CALayer?
        init(_ s: Int, _ k: Int, _ c: Int, _ p: CGFloat, _ v: CGFloat, dau: Bool) {
            self.s = s; self.k = k; self.c = c; self.p = p; self.v = v; Q = dau ? CALayer() : nil
        }
    }
    private var dan = [Int: [Con]]()
    /** Dựng đàn cho các đèn đã thắng (thêm đèn mới thắng, bỏ đèn không còn sao). */
    private func dungDan(lai: Bool = false) {
        if lai { danV.layer.sublayers?.forEach { $0.removeFromSuperlayer() }; dan.removeAll() }
        let vu = s.vu
        for i in s.manV(p) {
            let co = s.pr.stars(i) > 0
            if !co { if let ds = dan.removeValue(forKey: i) { for d in ds { d.L.removeFromSuperlayer(); d.Q?.removeFromSuperlayer() } }; continue }
            if dan[i] != nil { continue }
            var ds = [Con]()
            CATransaction.begin(); CATransaction.setDisableActions(true)
            for (si, c) in art.mauMan(i).enumerated() {
                for k in 0..<3 {
                    let p = CGFloat(i) * 1.7 + CGFloat(si) * 2.1 + CGFloat(k) * 2.094
                    let v = (0.55 + 0.16 * CGFloat((k * 7 + si * 3 + i) % 5) / 2) * (si % 2 == 1 ? -1 : 1)
                    let d = Con(si, k, c, p, v, dau: k == 0)
                    if let q = d.Q {
                        q.contents = art.dot[c % art.dot.count]; q.compositingFilter = "plusL"
                        q.bounds = CGRect(x: 0, y: 0, width: 0.68 * vu, height: 0.68 * vu)
                        d.L.contents = art.dau(c)
                        // dd*: 210 × 204 điểm ảnh, vẽ với tỉ lệ 1,92; veDau cỡ 0,40 → 0,0109·0,40 ô mỗi đơn vị
                        d.L.bounds = CGRect(x: 0, y: 0, width: 210 / 1.92 * 0.00436 * vu, height: 204 / 1.92 * 0.00436 * vu)
                        danV.layer.addSublayer(q)
                    } else {
                        d.L.contents = art.cham(c % art.dot.count); d.L.compositingFilter = "plusL"
                        d.L.bounds = CGRect(x: 0, y: 0, width: 0.38 * vu, height: 0.38 * vu)
                    }
                    d.L.isHidden = true; d.Q?.isHidden = true
                    danV.layer.addSublayer(d.L)
                    ds.append(d)
                }
            }
            CATransaction.commit()
            dan[i] = ds
        }
    }
    /** Mỗi khung: đàn lượn quanh đèn; đèn vừa thắng thì đàn bay từ cửa nhà tới theo đường cong, toé tia. Chỉ tính đèn trong khoảng y0…y1 (ô) đang thấy. */
    func buocDan(_ t: CGFloat, _ y0: CGFloat, _ y1: CGFloat) {
        if dan.isEmpty { return }
        let vu = s.vu, hx = V.nha.x, hy = V.nha.y + 0.30 - 0.6
        CATransaction.begin(); CATransaction.setDisableActions(true)
        for (i, ds) in dan {
            let q = s.choDen(i), x = q.x, cy = q.y - 0.5
            let an = s.denMo(i).flatMap { $0.moi ? $0 : nil }
            if an == nil && (cy < y0 - 1.6 || cy > y1 + 1.6) { continue }
            for d in ds {
                let w = calm ? d.p : t * d.v + d.p
                var X = x + cos(w) * (0.78 + 0.10 * sin(t * 0.9 + d.p)), Y = cy + sin(w) * 0.70 + 0.05 * sin(t * 2.3 + d.p * 3)
                if let an = an {
                    let u = ((an.t - CGFloat(d.s * 3 + d.k) * 0.035) / 0.95).clamped(0, 1)
                    if u <= 0 { d.L.isHidden = true; d.Q?.isHidden = true; continue }
                    let e = u * u * (3 - 2 * u), n = 1 - e
                    let gx = (hx + x) / 2 + (x < hx ? -1 : 1) * (0.9 + 0.2 * CGFloat(d.k)), gy = (hy + q.y) / 2 - 0.4
                    X = n * n * hx + 2 * n * e * gx + e * e * X + cos(t * 9 + d.p) * 0.12 * n
                    Y = n * n * hy + 2 * n * e * gy + e * e * Y + sin(t * 8 + d.p) * 0.12 * n
                    if u < 1 && CGFloat.random(in: 0...1) < 0.35 { s.tiaMot(p, X, Y, d.c) }
                }
                let b = 0.75 + 0.25 * sin(t * 3 + d.p * 2)
                d.L.isHidden = false
                d.L.position = CGPoint(x: X * vu, y: Y * vu)
                if let g = d.Q {
                    g.isHidden = false; g.position = CGPoint(x: X * vu, y: (Y + 0.05) * vu); g.opacity = Float(0.6 * b)
                } else { d.L.opacity = Float(b) }
            }
        }
        CATransaction.commit()
    }

    /** Toạ độ (trong veV) của ô số màn i. */
    func diemSo(_ i: Int) -> CGPoint { let c = V.choJ(i % s.VM); return CGPoint(x: c.x * s.vu, y: (c.y + 0.02) * s.vu) }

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

/** Đèn của một màn: huy hiệu tròn, đèn lồng (tắt / sáng), quầng, vòng nhấp nháy khi tới lượt, ô số và hàng sao. */
final class GardenDen: UIView {
    unowned let s: GardenScreen
    let i: Int
    let c: Int
    let huyV = UIView()
    private let bongL = CAShapeLayer()
    private let vongV = GardenVong()
    private let nhayL = CALayer()
    private let tatV = UIImageView()
    private let sangV = UIImageView()
    private let haloL = CALayer()
    private let loiL = CALayer()
    private let quangL = CALayer()
    let soV = GardenSo()
    private var sv: CGFloat = -1
    private var dangToi = false
    private var daVe = false

    init(_ s: GardenScreen, _ i: Int) {
        self.s = s; self.i = i; self.c = s.art.mauDen(i)
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        for v in [huyV, tatV, sangV, soV] as [UIView] { v.isUserInteractionEnabled = false }
        addSubview(huyV)
        huyV.layer.addSublayer(bongL)
        huyV.addSubview(vongV)
        huyV.layer.addSublayer(nhayL)
        addSubview(tatV); addSubview(sangV)
        // quầng và lõi đèn chập chờn chung một nhịp: .94 + .06·sin(2,1t + 1,7i)
        quangL.addSublayer(haloL); quangL.addSublayer(loiL); layer.addSublayer(quangL)
        if !UIAccessibility.isReduceMotionEnabled {
            let an = CABasicAnimation(keyPath: "opacity"); an.fromValue = 0.88; an.toValue = 1; an.duration = .pi / 2.1
            an.autoreverses = true; an.repeatCount = .infinity; an.isRemovedOnCompletion = false
            an.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut); an.timeOffset = Double(i) * 1.7 / 2.1
            quangL.add(an, forKey: "chapchon")
        }
        // hoa nằm trên huy hiệu, dưới đèn; ô số do khu giữ (soVV) để nằm trên đàn
        layer.insertSublayer(hoaL, above: huyV.layer)
        tatV.contentMode = .scaleToFill; sangV.contentMode = .scaleToFill
    }
    required init?(coder: NSCoder) { fatalError() }

    private var dinh: Bool { s.app.levels[i].dinh }

    // ---------- 4 bông hoa quanh đèn 3 sao (HV của web: dx, dy, cỡ) ----------
    private static let HVZ: [(CGFloat, CGFloat, CGFloat)] = [(-0.60, -0.16, 0.36), (-0.30, 0.14, 0.36), (0.06, 0.20, 0.32), (-0.74, -0.50, 0.28)]
    private let hoaL = CALayer()
    private var hoaB = [CALayer]()
    private func dungHoa() {
        hoaB.forEach { $0.removeFromSuperlayer() }; hoaB.removeAll()
        guard s.pr.stars(i) >= 3 else { return }
        let vu = s.vu, q = s.choDen(i), mau = s.art.mauMan(i)
        let calm = UIAccessibility.isReduceMotionEnabled
        CATransaction.begin(); CATransaction.setDisableActions(true)
        for (k, h) in GardenDen.HVZ.enumerated() {
            let l = CALayer(); l.contents = s.art.hoa(mau[k % mau.count])
            l.position = CGPoint(x: (q.x + h.0) * vu, y: (q.y + h.1) * vu); l.bounds = .zero
            if !calm {   // đung đưa: sin(1,1t + k + i)·0,05 rad
                let T = 2 * Double.pi / 1.1, n = 24
                let a = CAKeyframeAnimation(keyPath: "transform.rotation.z")
                a.values = (0...n).map { 0.05 * sin(2 * .pi * Double($0) / Double(n)) }
                a.duration = T; a.repeatCount = .infinity; a.isRemovedOnCompletion = false
                a.timeOffset = (Double(k + i) / 1.1).truncatingRemainder(dividingBy: T)
                l.add(a, forKey: "dua")
            }
            hoaL.addSublayer(l); hoaB.append(l)
        }
        CATransaction.commit()
    }
    /** Cỡ hoa: đang diễn cảnh lên đèn có hoa thì nở lần lượt từ giây 1,15, mỗi bông chậm 0,12 s, nở trong 0,45 s. */
    func capNhatHoa() {
        if (s.pr.stars(i) >= 3) != !hoaB.isEmpty { dungHoa() }
        if hoaB.isEmpty { return }
        let vu = s.vu, an = s.denMo(i)
        CATransaction.begin(); CATransaction.setDisableActions(true)
        for (k, l) in hoaB.enumerated() {
            let o: CGFloat = (an?.hoa ?? false) ? ((an!.t - 1.15 - CGFloat(k) * 0.12) / 0.45).clamped(0, 1) : 1
            let q = GardenDen.HVZ[k].2 * (0.2 + 0.8 * GardenArt.ease(o)) * vu
            l.isHidden = o <= 0
            l.bounds = CGRect(x: 0, y: 0, width: q, height: q)
        }
        CATransaction.commit()
    }

    func xep() {
        guard let sup = superview else { return }
        frame = sup.bounds
        huyV.frame = bounds
        hoaL.frame = bounds
        quangL.frame = bounds
        let vu = s.vu
        let cp = s.art.V.choJ(i % s.VM)
        let x = cp.x, y = cp.y - 0.6
        let to: CGFloat = dinh ? 1.16 : 1
        let hr = 0.56 * to, hy = y - 0.5
        CATransaction.begin(); CATransaction.setDisableActions(true)
        let rb = hr * 1.04
        bongL.path = UIBezierPath(ovalIn: CGRect(x: (x - rb) * vu, y: (hy + 0.08 - rb) * vu, width: 2 * rb * vu, height: 2 * rb * vu)).cgPath
        bongL.fillColor = UIColor(6, 10, 24).cgColor
        bongL.opacity = 0.35
        vongV.frame = CGRect(x: (x - hr) * vu - 2, y: (hy - hr) * vu - 2, width: 2 * hr * vu + 4, height: 2 * hr * vu + 4)
        vongV.vu = vu
        nhayL.frame = CGRect(x: x * vu, y: hy * vu, width: 0, height: 0)
        let k = "den\(COL[c % COL.count])0"
        let ratio = s.art.kit.ratio(k), ax = s.art.kit.anchorX(k)
        let H = 0.9 * to, fy = hy + 0.44 * to, w = H * ratio
        let r = CGRect(x: (x - w * ax) * vu, y: (fy - H) * vu, width: w * vu, height: H * vu)
        tatV.frame = r; sangV.frame = r
        let ly = fy - H * 0.5
        haloL.contents = s.art.halo[c]
        haloL.frame = CGRect(x: (x - 0.62 * to) * vu, y: (ly - 0.62 * to) * vu, width: 1.24 * to * vu, height: 1.24 * to * vu)
        loiL.contents = s.art.loi
        loiL.frame = CGRect(x: (x - 0.17 * to) * vu, y: (ly - 0.17 * to) * vu, width: 0.34 * to * vu, height: 0.34 * to * vu)
        CATransaction.commit()
        soV.frame = CGRect(x: x * vu - dp(45), y: (cp.y + 0.02) * vu - dp(20), width: dp(90), height: dp(52))
        soV.so = i + 1
        soV.dinh = dinh
        sv = -1; daVe = false
        dungHoa()
        capNhat()
    }

    /** Đọc lại trạng thái (sao, màn tới lượt, độ sáng đang diễn) và vẽ lại phần đổi. */
    func capNhat() {
        let st = s.pr.stars(i)
        let an = s.denMo(i)
        let svN: CGFloat = st > 0 ? (an?.s ?? 1) : 0
        let toi = s.laToi(i)
        if !daVe || abs(svN - sv) > 0.004 || toi != dangToi {
            tatV.image = s.art.den(c, sang: false, vua: st > 0 || toi)
            if sangV.image == nil { sangV.image = s.art.den(c, sang: true) }
            sangV.alpha = min(1, svN * 1.3)
            sangV.isHidden = svN <= 0
            CATransaction.begin(); CATransaction.setDisableActions(true)
            haloL.opacity = Float(0.55 * svN / 0.94)
            loiL.opacity = Float(0.35 * svN / 0.94)
            CATransaction.commit()
            vongV.dat(sv: svN, toi: toi, dinh: dinh)
            sv = svN
        }
        if toi != dangToi || !daVe { dangToi = toi; nhay(toi) }
        soV.dat(st: s.saoHien(i), la: s.laSo(i))
        capNhatHoa()
        daVe = true
    }

    /** Màn tới lượt: quầng vàng thở và hai vòng sáng lan ra quanh huy hiệu (CAAnimation, không vẽ lại từng khung). */
    private func nhay(_ bat: Bool) {
        nhayL.sublayers?.forEach { $0.removeFromSuperlayer() }
        guard bat else { return }
        let vu = s.vu
        let hr = 0.56 * (dinh ? 1.16 : 1)
        let g = CALayer(); g.contents = s.art.dot[GardenArt.GOLD]
        g.frame = CGRect(x: -1.15 * vu, y: -1.15 * vu, width: 2.3 * vu, height: 2.3 * vu); g.opacity = 0.25
        let a = CABasicAnimation(keyPath: "opacity"); a.fromValue = 0.12; a.toValue = 0.32; a.duration = 1.05; a.autoreverses = true; a.repeatCount = .infinity; a.isRemovedOnCompletion = false
        g.add(a, forKey: "tho"); nhayL.addSublayer(g)
        let r0 = (hr + 0.05) * vu, r1 = (hr + 0.35) * vu
        for k in 0..<2 {
            let v = CAShapeLayer()
            v.path = UIBezierPath(ovalIn: CGRect(x: -r0, y: -r0, width: 2 * r0, height: 2 * r0)).cgPath
            v.fillColor = UIColor.clear.cgColor
            v.strokeColor = UIColor(255, 226, 160).cgColor
            v.lineWidth = 0.04 * vu
            v.opacity = 0
            let sc = CABasicAnimation(keyPath: "transform.scale"); sc.fromValue = 1; sc.toValue = r1 / r0
            let op = CABasicAnimation(keyPath: "opacity"); op.fromValue = 0.75; op.toValue = 0
            let gr = CAAnimationGroup(); gr.animations = [sc, op]; gr.duration = 1 / 0.7; gr.repeatCount = .infinity; gr.isRemovedOnCompletion = false
            gr.timeOffset = Double(k) * 0.5 / 0.7
            if UIAccessibility.isReduceMotionEnabled {
                // calm của web: hai vòng đứng yên ở pha .5 và 0, quầng vàng không thở
                let q = CGFloat(k == 0 ? 0.5 : 0); let z = 1 + (r1 / r0 - 1) * q
                v.setAffineTransform(CGAffineTransform(scaleX: z, y: z)); v.opacity = Float(0.75 * (1 - q))
                g.removeAllAnimations(); g.opacity = 0.22
            } else { v.add(gr, forKey: "lan") }
            nhayL.addSublayer(v)
        }
    }

    /** Lắc ô số (chạm màn chưa tới lượt). */
    func lac() {
        let a = CAKeyframeAnimation(keyPath: "transform.translation.x")
        a.values = stride(from: 0.0, through: 0.34, by: 0.02).map { u -> CGFloat in CGFloat(sin(u * 40)) * dp(6) * CGFloat(1 - u / 0.34) }
        a.duration = 0.34
        soV.layer.add(a, forKey: "lac")
    }
}

/** Nền tròn tối của huy hiệu đèn và vòng viền. */
final class GardenVong: UIView {
    var vu: CGFloat = 40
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
        let q = bounds.insetBy(dx: 2, dy: 2)
        let hr = q.width / 2
        let tam = CGPoint(x: q.midX, y: q.midY)
        c.saveGState()
        c.addEllipse(in: q); c.clip()
        let c0 = sv > 0 ? UIColor(44, 60, 108, 235) : UIColor(26, 34, 70, 235)
        if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [c0.cgColor, UIColor(10, 14, 34, 235).cgColor] as CFArray, locations: [0.1, 1]) {
            let o = CGPoint(x: tam.x, y: tam.y - hr * 0.25)
            c.drawRadialGradient(g, startCenter: o, startRadius: 0, endCenter: o, endRadius: hr, options: [.drawsAfterEndLocation])
        }
        c.restoreGState()
        let mau: UIColor
        if toi { mau = UIColor(255, 211, 110) }
        else if sv > 0 { mau = GardenArt.mix(UIColor(70, 82, 134), UIColor(252, 240, 214), min(1, sv)) }
        else if dinh { mau = UIColor(181, 113, 76) }
        else { mau = UIColor(70, 82, 127) }
        let lw = 0.065 * vu
        let p = UIBezierPath(ovalIn: q.insetBy(dx: lw / 2 - 0.5, dy: lw / 2 - 0.5)); p.lineWidth = lw
        mau.setStroke(); p.stroke()
    }
}

/** Ô số màn (28×22 dp) trên đế xám, và hàng 3 sao bên dưới (giống thanh sao trong màn chơi). Tâm ô số ở (giữa, 20 dp). */
final class GardenSo: UIView {
    var so = 1 { didSet { if so != oldValue { setNeedsDisplay() } } }
    var dinh = false { didSet { if dinh != oldValue { setNeedsDisplay() } } }
    private var st = -1
    private var la = false
    override init(frame: CGRect) { super.init(frame: frame); isOpaque = false; backgroundColor = .clear; contentMode = .redraw; isUserInteractionEnabled = false }
    required init?(coder: NSCoder) { fatalError() }
    func dat(st: Int, la: Bool) {
        if st == self.st && la == self.la { return }
        self.st = st; self.la = la
        setNeedsDisplay()
    }
    private static let sao = Ui.kit?.img("isao")
    private static let sao0 = Ui.kit?.img("isao0")

    override func draw(_ rect: CGRect) {
        guard let c = UIGraphicsGetCurrentContext() else { return }
        let X = bounds.midX, Y = dp(20)
        let chu = "\(so)"
        let font = UIFont.systemFont(ofSize: dp(13.5), weight: .black)
        let tw = (chu as NSString).size(withAttributes: [.font: font]).width
        let w = max(dp(28), tw + dp(12))
        // đế: rộng hơn ô số 6 dp mỗi bên, lộ dưới đáy ô số
        let de = CGRect(x: X - w / 2 - dp(6), y: Y - dp(4), width: w + dp(12), height: dp(18))
        UIColor(70, 80, 110, 150).setFill(); UIBezierPath(ovalIn: de).fill()
        let dv = UIBezierPath(ovalIn: de); dv.lineWidth = dp(1); UIColor(46, 54, 78, 170).setStroke(); dv.stroke()
        // ánh trắng mờ ở mép dưới đế
        let hl = UIBezierPath()
        let rx = de.width / 2 - dp(1.2), ry = de.height / 2 - dp(1.2)
        for k in 0...20 {
            let g = (25 + 130 * CGFloat(k) / 20) * .pi / 180
            let pt = CGPoint(x: de.midX + cos(g) * rx, y: de.midY + sin(g) * ry)
            if k == 0 { hl.move(to: pt) } else { hl.addLine(to: pt) }
        }
        hl.lineWidth = dp(1); UIColor(255, 255, 255, 80).setStroke(); hl.stroke()
        let sang = st > 0 || la
        if la, let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor(255, 206, 120, 150).cgColor, UIColor(255, 206, 120, 0).cgColor] as CFArray, locations: [0, 1]) {
            c.drawRadialGradient(g, startCenter: CGPoint(x: X, y: Y), startRadius: 0, endCenter: CGPoint(x: X, y: Y), endRadius: dp(22), options: [])
        }
        let r = CGRect(x: X - w / 2, y: Y - dp(11), width: w, height: dp(22))
        let pill = UIBezierPath(roundedRect: r, cornerRadius: dp(11))
        c.saveGState(); pill.addClip()
        if la || st > 0 {
            let cols = la ? [UIColor(255, 223, 131), UIColor(255, 185, 76)] : [UIColor(hex: "#F0221A33"), UIColor(hex: "#F23C2431")]
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: cols.map { $0.cgColor } as CFArray, locations: [0, 1]) {
                c.drawLinearGradient(g, start: CGPoint(x: 0, y: r.minY), end: CGPoint(x: 0, y: r.maxY), options: [])
            }
        } else { UIColor(14, 21, 48, 242).setFill(); c.fill(r) }
        c.restoreGState()
        if sang {
            // ánh trong mép trên
            let q = r.insetBy(dx: dp(2.2), dy: dp(2.2))
            let h = UIBezierPath()
            h.addArc(withCenter: CGPoint(x: q.minX + q.height / 2, y: q.midY), radius: q.height / 2, startAngle: 200 * .pi / 180, endAngle: 270 * .pi / 180, clockwise: true)
            h.addLine(to: CGPoint(x: q.maxX - q.height / 2, y: q.minY))
            h.lineWidth = dp(1); UIColor(255, 255, 255, la ? 150 : 46).setStroke(); h.stroke()
        }
        if sang {
            c.saveGState()
            c.addPath(pill.cgPath); c.setLineWidth(dp(1.6)); c.replacePathWithStrokedPath(); c.clip()
            let cols = ["#ffefb5", "#d88a36", "#854222", "#eda84d"].map { UIColor(hex: $0).cgColor }
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: cols as CFArray, locations: [0, 0.38, 0.74, 1]) {
                c.drawLinearGradient(g, start: CGPoint(x: 0, y: r.minY), end: CGPoint(x: 0, y: r.maxY), options: [])
            }
            c.restoreGState()
        } else {
            pill.lineWidth = dp(1.6); UIColor(226, 168, 74, 115).setStroke(); pill.stroke()
        }
        if dinh {
            let o = UIBezierPath(roundedRect: r.insetBy(dx: -dp(2.5), dy: -dp(2.5)), cornerRadius: dp(13.5))
            o.lineWidth = dp(2); UIColor(rgb: 0xFF9A62).setStroke(); o.stroke()
        }
        let mau: UIColor, bong: UIColor?, dy: CGFloat
        if la { mau = UIColor(rgb: 0x512A0B); bong = UIColor(hex: "#FFE39F"); dy = dp(1) }
        else if st > 0 { mau = UIColor(rgb: 0xFFEDC0); bong = UIColor(rgb: 0x863917); dy = dp(1.2) }
        else { mau = UIColor(rgb: 0x8E9AD0); bong = nil; dy = 0 }
        let ts = (chu as NSString).size(withAttributes: [.font: font])
        let o = CGPoint(x: X - ts.width / 2, y: Y - ts.height / 2)
        if let b = bong { (chu as NSString).draw(at: CGPoint(x: o.x, y: o.y + dy), withAttributes: [.font: font, .foregroundColor: b]) }
        (chu as NSString).draw(at: o, withAttributes: [.font: font, .foregroundColor: mau])
        // hàng 3 sao: sao giữa to và cao hơn, sao chưa đạt là ô sao tối
        if st > 0 {
            for k in [0, 2, 1] {
                let sz = k == 1 ? dp(15) : dp(12.5)
                let cx = X + CGFloat(k - 1) * dp(12.5), cy = Y + dp(19.5) - (k == 1 ? dp(1.5) : 0)
                let img = k < st ? GardenSo.sao : GardenSo.sao0
                let e = sz * 0.62
                img?.draw(in: CGRect(x: cx - e, y: cy - e * 0.93, width: 2 * e, height: 2 * e * 0.93))
            }
        }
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
        if let k = k { veMon(k, q.x, q.y, L, xem ? 0.92 : 1, xem: xem) }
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

    private func veMon(_ k: String, _ x: CGFloat, _ y: CGFloat, _ L: CGFloat, _ a: CGFloat, xem: Bool) {
        let sc: CGFloat = 1.14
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
            let v = CAShapeLayer()
            v.path = UIBezierPath(ovalIn: R(x - 0.84, y - 0.56, x + 0.84, y + 0.56)).cgPath
            v.fillColor = UIColor.clear.cgColor; v.strokeColor = UIColor(255, 226, 160, 230).cgColor
            v.lineWidth = 0.045 * vu; v.lineDashPattern = [NSNumber(value: Double(0.14 * vu)), NSNumber(value: Double(0.10 * vu))]
            let an = CABasicAnimation(keyPath: "lineDashPhase"); an.fromValue = 0; an.toValue = -0.24 * vu; an.duration = 0.96; an.repeatCount = .infinity; an.isRemovedOnCompletion = false
            v.add(an, forKey: "chay")
            monL.insertSublayer(v, at: 0)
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

/** Bánh răng của nút Cài đặt (BanhRang của bản Android). */
final class GardenBanhRang: UIView {
    override init(frame: CGRect) { super.init(frame: frame); isOpaque = false; backgroundColor = .clear; contentMode = .redraw; isUserInteractionEnabled = false }
    required init?(coder: NSCoder) { fatalError() }
    private static let hinh: UIBezierPath = {
        let p = UIBezierPath()
        let n = 8, R: CGFloat = 11.2, r: CGFloat = 8.4
        func diem(_ goc: CGFloat, _ rr: CGFloat) -> CGPoint {
            let a = (goc - 90) * .pi / 180
            return CGPoint(x: 12 + rr * cos(a), y: 12 + rr * sin(a))
        }
        for i in 0..<n {
            let g = CGFloat(i) * 360 / CGFloat(n)
            let a = diem(g - 14, r)
            if i == 0 { p.move(to: a) } else { p.addLine(to: a) }
            p.addLine(to: diem(g - 8.5, R)); p.addLine(to: diem(g + 8.5, R)); p.addLine(to: diem(g + 14, r))
            p.addQuadCurve(to: diem(g + 31, r), controlPoint: diem(g + 22.5, r * 1.04))
        }
        p.close()
        p.append(UIBezierPath(arcCenter: CGPoint(x: 12, y: 12), radius: 3.7, startAngle: 0, endAngle: 2 * .pi, clockwise: true))
        p.usesEvenOddFillRule = true
        return p
    }()
    override func draw(_ rect: CGRect) {
        guard let c = UIGraphicsGetCurrentContext() else { return }
        let k = min(bounds.width, bounds.height) / 24
        c.translateBy(x: (bounds.width - 24 * k) / 2, y: (bounds.height - 24 * k) / 2); c.scaleBy(x: k, y: k)
        let h = GardenBanhRang.hinh
        c.saveGState(); c.translateBy(x: 0, y: 1.3); UIColor(hex: "#7A4318").setFill(); h.fill(); c.restoreGState()
        c.saveGState(); h.addClip()
        if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: ["#FFFBEE", "#FBEAC4", "#EBC07A"].map { UIColor(hex: $0).cgColor } as CFArray, locations: [0, 0.55, 1]) {
            c.drawLinearGradient(g, start: CGPoint(x: 0, y: 0.8), end: CGPoint(x: 0, y: 23.2), options: [])
        }
        c.restoreGState()
        h.lineWidth = 1.3; UIColor(hex: "#B07432").setStroke(); h.stroke()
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

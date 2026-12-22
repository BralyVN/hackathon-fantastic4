import UIKit

/**
 Lớp hướng dẫn của 5 màn dạy (các lớp #soi, #net, #lop của web, day.js):
 - soi: phủ tối cả bàn rgba(6,9,30,.64), khoét lỗ mờ quanh đàn, đèn, hoa, cửa nhà và dọc đường bay;
 - vệt hạt chạy dọc đường bay mẫu (lessonTrail8, nhịp trailFlow8);
 - dấu tim ở cửa, ✓ xanh, ✗ đỏ mọc lên (lessonMark8, markRise8, heartBeat8);
 - hạt pha màu nhấp nháy từ đàn tới hoa (guideMix8, mixPulse8).
 Mọi hình là ảnh vẽ sẵn một lần, chuyển động giao cho Core Animation nên không tốn CPU mỗi khung hình.
 Toạ độ theo điểm của view chứa lớp này.
 */
final class LopDay {
    let goc = CALayer()
    private let soiL = CALayer(), netL = CALayer(), lopL = CALayer()
    private var soiHien = false

    /** Một lỗ khoét trên lớp tối: hình tròn (tâm, bán kính) hoặc nét dày theo đường gấp khúc. */
    enum Lo { case tron(CGPoint, CGFloat), net([CGPoint], CGFloat) }

    init() {
        goc.zPosition = 3
        for l in [soiL, netL, lopL] { l.actions = ["contents": NSNull(), "position": NSNull(), "bounds": NSNull()]; goc.addSublayer(l) }
        soiL.opacity = 0
        goc.actions = ["position": NSNull(), "bounds": NSNull()]
    }

    func khung(_ r: CGRect) {
        CATransaction.begin(); CATransaction.setDisableActions(true)
        goc.frame = r
        for l in [soiL, netL, lopL] { l.frame = CGRect(origin: .zero, size: r.size) }
        CATransaction.commit()
    }

    /** Bỏ hết vệt hạt và dấu (xoaLop của web). */
    func xoa() {
        CATransaction.begin(); CATransaction.setDisableActions(true)
        netL.sublayers?.forEach { $0.removeFromSuperlayer() }
        lopL.sublayers?.forEach { $0.removeFromSuperlayer() }
        CATransaction.commit()
    }

    /** Phủ tối khoét lỗ. lo = nil: mờ dần đi trong 0,3 s. mo: độ nhoè mép lỗ (stdDeviation của web, điểm). */
    func soi(_ lo: [Lo]?, mo: CGFloat, nhat: Bool = false) {
        guard let lo = lo else { mo_(0); soiHien = false; return }
        let sz = goc.bounds.size
        guard sz.width > 1, sz.height > 1 else { return }
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = false
        let R = UIGraphicsImageRenderer(size: sz, format: f)
        // lỗ vẽ bằng bóng đổ của hình nằm ngoài khung: bóng nhoè đúng mép như feGaussianBlur
        let hole = R.image { c in
            let g = c.cgContext, d = sz.width + 400
            g.setShadow(offset: CGSize(width: d, height: 0), blur: mo * 2, color: UIColor.black.cgColor)
            g.translateBy(x: -d, y: 0)
            g.setFillColor(UIColor.black.cgColor); g.setStrokeColor(UIColor.black.cgColor)
            g.setLineCap(.round); g.setLineJoin(.round)
            // vẽ thẳng từng hình (không gom vào transparency layer: lớp đó bị cắt theo khung nên mất bóng)
            for o in lo {
                switch o {
                case let .tron(p, r): g.fillEllipse(in: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r))
                case let .net(p, w):
                    guard p.count > 1 else { continue }
                    g.setLineWidth(w); g.beginPath(); g.addLines(between: p); g.strokePath()
                }
            }
        }
        let anh = R.image { c in
            let g = c.cgContext
            g.setFillColor(UIColor(red: 6 / 255, green: 9 / 255, blue: 30 / 255, alpha: 0.64).cgColor)
            g.fill(CGRect(origin: .zero, size: sz))
            hole.draw(at: .zero, blendMode: .destinationOut, alpha: 1)
        }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        soiL.contents = anh.cgImage; soiL.contentsScale = 1
        CATransaction.commit()
        mo_(nhat ? 0.72 : 1); soiHien = true
    }
    private func mo_(_ a: Float) {
        let tu = soiL.presentation()?.opacity ?? soiL.opacity
        if tu == a { soiL.opacity = a; return }
        let x = CABasicAnimation(keyPath: "opacity"); x.fromValue = tu; x.toValue = a; x.duration = 0.3
        soiL.opacity = a; soiL.add(x, forKey: "mo")
    }

    // ---------- vệt hạt ----------
    private var anhHat: [String: CGImage] = [:]
    /** Ảnh một hạt: quầng tròn bán kính 7 (sao: 9) đơn vị, lõi kem; vẽ ở cỡ lớn nhất rồi để lớp tự thu nhỏ. */
    private func hat(_ mau: UIColor, sao: Bool) -> CGImage? {
        let key = "\(mau.description)|\(sao)"
        if let a = anhHat[key] { return a }
        let spot: CGFloat = sao ? 9 : 7, k: CGFloat = 1.2 * 3   // 1 đơn vị ở cỡ lớn nhất 1,17, nhân 3 cho màn retina
        let s = spot * 2 * k
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = false
        let a = UIGraphicsImageRenderer(size: CGSize(width: s, height: s), format: f).image { c in
            let g = c.cgContext
            g.translateBy(x: s / 2, y: s / 2); g.scaleBy(x: k, y: k)
            var r: CGFloat = 0, gg: CGFloat = 0, b: CGFloat = 0, al: CGFloat = 0
            mau.getRed(&r, green: &gg, blue: &b, alpha: &al)
            let cols = [UIColor(hex: "#fff7d7").cgColor, UIColor(red: r, green: gg, blue: b, alpha: 1).cgColor,
                        UIColor(red: r, green: gg, blue: b, alpha: 0.44).cgColor, UIColor(red: r, green: gg, blue: b, alpha: 0).cgColor] as CFArray
            if let gr = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: cols, locations: [0, 0.19, 0.47, 1]) {
                g.drawRadialGradient(gr, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: spot, options: [])
            }
            if sao {
                g.addPath(CaiDat.duong("M0 -5Q.55 -.55 3.8 0Q.6 .55 0 5Q-.55 .55 -3.8 0Q-.6 -.55 0 -5"))
                g.setFillColor(UIColor(hex: "#fffae0").cgColor); g.fillPath()
            } else {
                g.setFillColor(UIColor(hex: "#fff9d9").cgColor); g.fillEllipse(in: CGRect(x: -1.5, y: -1.5, width: 3, height: 3))
            }
        }.cgImage
        anhHat[key] = a
        return a
    }

    /**
     Một vệt hạt dọc các điểm p (đã lấy mẫu đều trên đường cong). co: cỡ hạt (cs/54 kẹp .84…1.17).
     Hạt thứ n chớp theo trailFlow8 (0,91 s, lặp mãi), trễ tre + t·ms mili giây; hạt thứ 6 là sao.
     */
    func vet(_ p: [CGPoint], mau: UIColor, tre: Double, ms: Double, co: CGFloat, calm: Bool) {
        let n = p.count
        guard n > 0 else { return }
        let now = goc.convertTime(CACurrentMediaTime(), from: nil)
        CATransaction.begin(); CATransaction.setDisableActions(true)
        for (i, q) in p.enumerated() {
            let t = (Double(i) + 0.5) / Double(n)
            let size = co * (0.9 + 0.12 * cos(CGFloat(i) * 2.4)), sao = i % 6 == 3, spot: CGFloat = sao ? 9 : 7
            let l = CALayer()
            l.contents = hat(mau, sao: sao)
            l.bounds = CGRect(x: 0, y: 0, width: spot * 2 * size, height: spot * 2 * size)
            l.position = q
            if calm { l.opacity = 0.88 }
            else {
                l.opacity = 0
                let tr = floor(tre + t * ms) / 1000
                let o = CAKeyframeAnimation(keyPath: "opacity"); o.values = [0, 1, 0.85, 0.62, 0.1]
                let s = CAKeyframeAnimation(keyPath: "transform.scale"); s.values = [0.65, 1.24, 0.88, 0.81, 0.68]
                let g = CAAnimationGroup(); g.animations = [o, s]
                for a in [o, s] { a.keyTimes = [0, 0.14, 0.44, 0.9, 1]; a.timingFunctions = Array(repeating: CAMediaTimingFunction(name: .easeInEaseOut), count: 4); a.duration = 0.91 }
                g.duration = 0.91; g.repeatCount = .infinity; g.beginTime = now + tr; g.fillMode = .backwards
                l.add(g, forKey: "chay")
            }
            netL.addSublayer(l)
        }
        CATransaction.commit()
    }

    // ---------- hạt pha màu ----------
    private func hatPha(_ mau: UIColor, sao: Bool) -> CGImage? {
        let key = "pha|\(mau.description)|\(sao)"
        if let a = anhHat[key] { return a }
        let k: CGFloat = 3 * 2.5, s = 3.3 * 2 * k   // bán kính lõi 1 đơn vị = 2,5 điểm ở cỡ lớn nhất
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = false
        let a = UIGraphicsImageRenderer(size: CGSize(width: s, height: s), format: f).image { c in
            let g = c.cgContext
            g.translateBy(x: s / 2, y: s / 2); g.scaleBy(x: k, y: k)
            for (r, al) in [(CGFloat(3.3), CGFloat(0.09)), (1.82, 0.26), (1, 1)] {
                g.setFillColor(mau.withAlphaComponent(al).cgColor); g.fillEllipse(in: CGRect(x: -r, y: -r, width: 2 * r, height: 2 * r))
            }
            if sao {
                g.addPath(CaiDat.duong("M0 -2.1Q.18 -.18 1.6 0Q.18 .18 0 2.1Q-.18 .18 -1.6 0Q-.18 -.18 0 -2.1"))
                g.setFillColor(UIColor(hex: "#fff6ca").cgColor); g.fillPath()
            } else {
                g.setFillColor(UIColor(hex: "#fffee1").cgColor); g.fillEllipse(in: CGRect(x: -0.48, y: -0.48, width: 0.96, height: 0.96))
            }
        }.cgImage
        anhHat[key] = a
        return a
    }
    /** Hạt chỉ đường pha màu: mỗi hạt (chỗ, bán kính lõi, có sao không, độ trễ giây) nhịp mixPulse8 0,85 s. */
    func pha(_ hat: [(p: CGPoint, r: CGFloat, sao: Bool, tre: Double)], mau: UIColor, calm: Bool) {
        let now = goc.convertTime(CACurrentMediaTime(), from: nil)
        CATransaction.begin(); CATransaction.setDisableActions(true)
        for h in hat {
            let l = CALayer()
            l.contents = hatPha(mau, sao: h.sao)
            l.bounds = CGRect(x: 0, y: 0, width: 6.6 * h.r, height: 6.6 * h.r)
            l.position = h.p
            if calm { l.opacity = 0.9 }
            else {
                let o = CAKeyframeAnimation(keyPath: "opacity"); o.values = [0.48, 1, 0.48]
                let s = CAKeyframeAnimation(keyPath: "transform.scale"); s.values = [0.81, 1.18, 0.81]
                let g = CAAnimationGroup(); g.animations = [o, s]
                for a in [o, s] { a.keyTimes = [0, 0.4, 1]; a.timingFunctions = [CAMediaTimingFunction(name: .easeInEaseOut), CAMediaTimingFunction(name: .easeInEaseOut)]; a.duration = 0.85 }
                g.duration = 0.85; g.repeatCount = .infinity; g.beginTime = now + h.tre
                l.opacity = 0.48; l.add(g, forKey: "nhip")
            }
            netL.addSublayer(l)
        }
        CATransaction.commit()
    }

    // ---------- dấu tim / ✓ / ✗ ----------
    enum Dau: Int { case tim = 0, dung, sai }
    private var anhDau: [Int: CGImage] = [:]
    /** Viên ngọc 48×48 của web: bóng nâu lệch xuống 1,7, thân tô dải màu dọc viền kem, nét sáng; tim có hai tia lấp lánh. Bóng đổ nâu và quầng màu nướng sẵn vào ảnh. */
    private func anh(_ d: Dau) -> CGImage? {
        if let a = anhDau[d.rawValue] { return a }
        let fill: [String] = d == .tim ? ["#ffb2a5", "#ff6476", "#e33559"] : d == .dung ? ["#dbffa7", "#82d953", "#319549"] : ["#ffb191", "#ff6450", "#d83b31"]
        let shape = d == .tim ? "M24 42C20 40 4 29 4 16C4 5 17 1 24 11C31 1 44 5 44 16C44 29 28 40 24 42Z"
            : d == .dung ? "M6 24Q3 20 7 16Q11 13 15 17L20 22L34 8Q38 4 42 8Q46 12 42 16L24 36Q20 40 16 36Z"
            : "M24 16L32 8C38 2 46 10 40 16L32 24L40 32C46 38 38 46 32 40L24 32L16 40C10 46 2 38 8 32L16 24L8 16C2 10 10 2 16 8Z"
        let shine = d == .tim ? "M9 17Q10 9 17 11" : d == .dung ? "M32 15L37 10" : "M10 13Q10 9 14 11M32 14L35 11"
        // vẽ ở 40 điểm (cỡ lớn nhất) × 3, chừa lề 16 đơn vị cho bóng và tia
        let k: CGFloat = 40.0 / 48 * 3, pad: CGFloat = 16, s = (48 + pad * 2) * k
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = false
        let a = UIGraphicsImageRenderer(size: CGSize(width: s, height: s), format: f).image { c in
            let g = c.cgContext
            g.translateBy(x: pad * k, y: pad * k); g.scaleBy(x: k, y: k)
            // drop-shadow(0 0 5px màu giữa), rồi drop-shadow(0 2px 2px #190b254d) bên trong
            g.setShadow(offset: .zero, blur: 5 * k, color: UIColor(hex: fill[1]).cgColor)
            g.beginTransparencyLayer(auxiliaryInfo: nil)
            g.setShadow(offset: CGSize(width: 0, height: 2 * k), blur: 2 * k, color: UIColor(red: 25 / 255, green: 11 / 255, blue: 37 / 255, alpha: 0.3).cgColor)
            g.beginTransparencyLayer(auxiliaryInfo: nil)
            let p = CaiDat.duong(shape)
            g.setLineJoin(.round)
            g.saveGState(); g.translateBy(x: 0, y: 1.7)
            g.addPath(p); g.setFillColor(UIColor(hex: "#793526").cgColor); g.setStrokeColor(UIColor(hex: "#642f26").cgColor); g.setLineWidth(5); g.drawPath(using: .fillStroke)
            g.restoreGState()
            g.saveGState(); g.addPath(p); g.clip()
            let cols = fill.map { UIColor(hex: $0).cgColor } as CFArray
            if let gr = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: cols, locations: [0, 0.5, 1]) {
                let bb = p.boundingBox
                g.drawLinearGradient(gr, start: CGPoint(x: 0, y: bb.minY), end: CGPoint(x: 0, y: bb.maxY), options: [])
            }
            g.restoreGState()
            g.addPath(p); g.setStrokeColor(UIColor(hex: "#ffe39a").cgColor); g.setLineWidth(3); g.strokePath()
            g.addPath(CaiDat.duong(shine)); g.setStrokeColor(UIColor(hex: "#fff5d2").cgColor); g.setLineWidth(2.7); g.setLineCap(.round); g.strokePath()
            if d == .tim {
                g.addPath(CaiDat.duong("M45 -3Q46 3 50 4Q46 5 45 11Q44 5 40 4Q44 3 45 -3M1 22Q2 26 5 27Q2 28 1 32Q0 28 -3 27Q0 26 1 22"))
                g.setFillColor(UIColor(hex: "#ffedaa").cgColor); g.fillPath()
            }
            g.endTransparencyLayer()
            g.endTransparencyLayer()
        }.cgImage
        anhDau[d.rawValue] = a
        return a
    }
    /** Dấu ở p, cỡ s điểm (cạnh viên 48 đơn vị); mọc lên sau tre giây: từ thấp 18% cỡ và nhỏ .73 lên chỗ trong 0,24 s; tim đập 1,24 s. */
    func dau(_ d: Dau, _ p: CGPoint, s: CGFloat, tre: Double, calm: Bool) {
        let now = goc.convertTime(CACurrentMediaTime(), from: nil)
        let w = goc.bounds.width, x = max(s * 0.6, min(w - s * 0.6, p.x))
        CATransaction.begin(); CATransaction.setDisableActions(true)
        let vo = CALayer(), ruot = CALayer()
        let full = s * 80 / 48
        vo.bounds = CGRect(x: 0, y: 0, width: s, height: s); vo.position = CGPoint(x: x, y: p.y)
        ruot.bounds = CGRect(x: 0, y: 0, width: full, height: full); ruot.position = CGPoint(x: s / 2, y: s / 2)
        ruot.contents = anh(d)
        vo.addSublayer(ruot)
        if !calm {
            let moc = CABasicAnimation(keyPath: "transform")
            moc.fromValue = NSValue(caTransform3D: CATransform3DScale(CATransform3DMakeTranslation(0, s * 0.18, 0), 0.73, 0.73, 1))
            moc.toValue = NSValue(caTransform3D: CATransform3DIdentity)
            let mo = CABasicAnimation(keyPath: "opacity"); mo.fromValue = 0; mo.toValue = 1
            let g = CAAnimationGroup(); g.animations = [moc, mo]; g.duration = 0.24
            g.timingFunction = CAMediaTimingFunction(controlPoints: 0.21, 0.78, 0.36, 1)
            g.beginTime = now + tre; g.fillMode = .backwards
            vo.add(g, forKey: "moc")
            if d == .tim {
                let b = CAKeyframeAnimation(keyPath: "transform")
                b.values = [CATransform3DMakeScale(0.95, 0.95, 1), CATransform3DScale(CATransform3DMakeTranslation(0, -2, 0), 1.06, 1.06, 1), CATransform3DMakeScale(0.95, 0.95, 1)].map { NSValue(caTransform3D: $0) }
                b.keyTimes = [0, 0.38, 1]; b.timingFunctions = [CAMediaTimingFunction(name: .easeInEaseOut), CAMediaTimingFunction(name: .easeInEaseOut)]
                b.duration = 1.24; b.repeatCount = .infinity; b.beginTime = now + tre
                ruot.transform = CATransform3DMakeScale(0.95, 0.95, 1)
                ruot.add(b, forKey: "dap")
            }
        }
        lopL.addSublayer(vo)
        CATransaction.commit()
    }
}

import UIKit

/**
 Cổng xoáy trong khung cửa nhà nấm (paintPortal của bản web): lòng cửa, hai lớp xoáy quay ngược nhau,
 3 vòng hút vào, lõi trắng, cửa sẫm khi nhà chưa sáng hẳn. Gốc toạ độ là gốc nhà của web (chân nhà, giữa);
 f là một đơn vị nhà (bề ngang nhà = 2,45 f). Dùng ở trang giới thiệu và cảnh thắng.
 */
final class CongXoay: CALayer {
    private var xoay: [(CALayer, CGFloat, CGFloat)] = []
    private var vong: [CAShapeLayer] = []
    private var loi: CALayer?
    private var f: CGFloat = 1
    private let calm: Bool

    private static let trang = GameView.radial(.white, 64).cgImage

    /** Vẽ sẵn các ảnh dùng chung (gọi ở luồng phụ). */
    static func hamNong() { _ = (trang, GameView.LONGCUA, GameView.XOAYC) }

    init(f: CGFloat, sang: CGFloat, calm: Bool) {
        self.calm = calm
        super.init()
        self.f = f
        let cr: CGFloat = 0.328, c0: CGFloat = 0.31, c1: CGFloat = 0.63, c2: CGFloat = 0.95, my = -(c0 + c2) / 2, r: CGFloat = 0.52
        bounds = CGRect(x: -0.6 * f, y: -1.2 * f, width: 1.2 * f, height: 1.25 * f)
        position = .zero
        anchorPoint = CGPoint(x: 0.5, y: 0.96)   // điểm (0, 0) của bounds
        let pth = CGMutablePath()
        pth.move(to: CGPoint(x: -cr * f, y: -c0 * f)); pth.addLine(to: CGPoint(x: -cr * f, y: -c1 * f))
        for i in 1...24 { let a = .pi + .pi * CGFloat(i) / 24; pth.addLine(to: CGPoint(x: cr * cos(a) * f, y: (-c1 + (c2 - c1) * sin(a)) * f)) }
        pth.addLine(to: CGPoint(x: cr * f, y: -c0 * f)); pth.closeSubpath()
        let mk = CAShapeLayer(); mk.path = pth; mk.frame = bounds; mk.bounds = bounds
        mask = mk
        let lc = CALayer(); lc.contents = GameView.LONGCUA.cgImage
        lc.frame = CGRect(x: -r * f, y: (my - r * 1.05) * f, width: 2 * r * f, height: 2.1 * r * f)
        addSublayer(lc)
        for (z, v, a) in [(CGFloat(1.12), CGFloat(1), CGFloat(0.8)), (0.78, 1.7, 0.5)] {
            let l = CALayer(); l.contents = GameView.XOAYC.cgImage; l.compositingFilter = "plusL"
            l.bounds = CGRect(x: 0, y: 0, width: 2 * r * z * f, height: 2 * r * z * f); l.position = CGPoint(x: 0, y: my * f)
            if calm { l.setAffineTransform(CGAffineTransform(rotationAngle: 0.6)) }
            addSublayer(l); xoay.append((l, v, a))
        }
        if !calm {
            for _ in 0..<3 {
                let l = CAShapeLayer(); l.fillColor = nil; l.strokeColor = UIColor(hex: "#FFF3CF").cgColor; l.compositingFilter = "plusL"
                l.path = CGPath(ellipseIn: CGRect(x: -r * 0.74 * f, y: -r * 0.8 * f, width: 2 * r * 0.74 * f, height: 2 * r * 0.8 * f), transform: nil)
                l.position = CGPoint(x: 0, y: my * f)
                addSublayer(l); vong.append(l)
            }
        }
        let lo = CALayer(); lo.contents = CongXoay.trang; lo.compositingFilter = "plusL"
        lo.bounds = CGRect(x: 0, y: 0, width: 0.3 * f, height: 0.3 * f); lo.position = CGPoint(x: 0, y: my * f)
        addSublayer(lo); loi = lo
        if sang < 1 {
            let d = CALayer(); d.backgroundColor = UIColor(hex: "#925D5A").cgColor; d.compositingFilter = "multiplyBlendMode"
            d.opacity = Float((1 - sang) * 0.65)
            d.frame = CGRect(x: -r * f, y: (my - r * 1.2) * f, width: 2 * r * f, height: 2.4 * r * f)
            addSublayer(d)
        }
    }
    override init(layer: Any) { calm = (layer as? CongXoay)?.calm ?? false; super.init(layer: layer) }
    required init?(coder: NSCoder) { fatalError() }

    /** Mỗi khung: hutP là pha hút (giây × tốc độ), hut 0..1 lực hút, nhip 0..1 nhịp thở. */
    func ve(hutP: CGFloat, hut: CGFloat, nhip: CGFloat) {
        for (l, v, a) in xoay {
            if !calm { l.setAffineTransform(CGAffineTransform(rotationAngle: -hutP * 5.2 * v)) }
            l.opacity = Float(a * (0.62 + 0.38 * hut))
        }
        for (i, l) in vong.enumerated() {
            let u = (hutP * 1.15 + CGFloat(i) / 3).truncatingRemainder(dividingBy: 1), s = max(0.02, pow(1 - u, 1.25))
            l.setAffineTransform(CGAffineTransform(scaleX: s, y: s))
            l.lineWidth = (0.008 + 0.024 * s) * f / s
            l.opacity = Float(min(1, u * 4) * (1 - u * 0.4) * (0.4 + 0.4 * hut))
        }
        if let lo = loi {
            let k0 = 1 + 0.35 * hut
            lo.setAffineTransform(CGAffineTransform(scaleX: k0, y: k0)); lo.opacity = Float(0.6 + 0.25 * nhip)
        }
    }

    /** Chỗ đặt cổng của nhà các thế giới khác (portalAnchors của web): điểm ảnh tâm cửa/bậc thấp nhất và hai cửa sổ. */
    static let NEO: [Int: [CGFloat]] = [2: [320, 608, 147, 165], 4: [309, 608, 152, 155], 6: [317, 611, 146, 167], 8: [304, 611, 160, 157]]
}

// Lớp phủ ấm lúc chuyển từ bàn chơi sang thẻ thắng (drawBloom64 + bloomExit64 của bản web).
// Ánh sáng từ cửa nhà loang kín màn hình trong 0,28 giây (tâm trượt dần từ cửa ra giữa màn), thẻ thắng hiện ra dưới lớp sáng,
// rồi lớp sáng mở dần từ giữa ra trong 0,52 giây. 36 hạt sáng xoáy ra ngoài suốt quãng đó. Màu trời theo thế giới.
// Dựng bằng lớp GPU (CAGradientLayer, mặt nạ, lớp hạt) thay vì vẽ lại cả màn hình mỗi khung: XS vẽ CG mất ~50 ms một khung.
import UIKit

final class ToaNang: UIView {
    private let cua: CGPoint
    private let fanL = CAGradientLayer(), matL = CAGradientLayer()
    private var hat: [(quang: CALayer, nhan: CALayer, glint: Bool)] = []
    private var link: CADisplayLink?
    private static let VAO: CGFloat = 0.28, RA: CGFloat = 0.52   // bản 21/12: WIN_LIGHT_OUT 520 ms
    /** Gradient của web phủ hết khung theo màu cuối; ở đây kéo bán kính ra 1,3 lần cho chắc phủ tới góc màn hình. */
    private static let KEO: CGFloat = 1.3

    /** cua: cửa nhà theo toạ độ của view cha; gioi: số thế giới của màn (0, 2, 4, 6, 8 như web). */
    init(frame: CGRect, cua: CGPoint, gioi: Int) {
        self.cua = cua
        let bang: [Int: [String]] = [
            0: ["#161e54", "#101632", "#7776bd", "#b2ffcf"],
            2: ["#103159", "#0c1739", "#4796be", "#90f5ff"],
            4: ["#46245e", "#200f37", "#ce729c", "#ffbdde"],
            6: ["#302b67", "#131634", "#887cd4", "#c2d1ff"],
            8: ["#482243", "#1b122e", "#d17663", "#ffe5a2"]]
        let m = bang[gioi] ?? bang[0]!
        super.init(frame: frame)
        isOpaque = false; backgroundColor = .clear; isUserInteractionEnabled = false
        autoresizingMask = [.flexibleWidth, .flexibleHeight]
        let k = ToaNang.KEO
        fanL.type = .radial
        fanL.colors = ["#ffdf98", "#eda976", m[2], m[0], m[1], m[1]].map { DuongTG.hx($0) }
        fanL.locations = [0, 0.095, 0.29, 0.68, 1, k].map { NSNumber(value: Double($0 / k)) }
        fanL.frame = bounds; fanL.opacity = 0
        layer.addSublayer(fanL)
        matL.type = .radial; matL.frame = bounds
        for j in 0..<36 {
            let q = CALayer()
            q.contents = CanhThang.quang(j % 3 != 0 ? "#ffae4c" : m[3], 48)
            q.compositingFilter = "plusL"; q.opacity = 0
            let n: CALayer
            if j % 3 == 0 {
                let s = CAShapeLayer(); s.path = CanhThang.GLINT; s.fillColor = DuongTG.hx("#fff5cc"); s.bounds = .zero; n = s
            } else { n = CALayer(); n.backgroundColor = DuongTG.hx("#ffecae") }
            n.compositingFilter = "plusL"; n.opacity = 0
            layer.addSublayer(q); layer.addSublayer(n)
            hat.append((q, n, j % 3 == 0))
        }
    }
    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin(); CATransaction.setDisableActions(true)
        fanL.frame = bounds; matL.frame = fanL.bounds
        CATransaction.commit()
    }

    /** Đã đi được bao lâu (giây). Cộng dồn theo từng khung, mỗi khung tối đa 1/30 giây: máy khựng thì lớp sáng đứng chờ chứ không nhảy cóc. */
    private var t: CGFloat = 0
    private var truoc: CFTimeInterval = 0
    private var kin: (() -> Void)?
    /** Bước: 0 đang loang kín · 1 vừa kín, chờ khung kín lên màn hình rồi gọi kin · 2 giữ kín tới khi cảnh mới vẽ mượt · 3 đang mở ra. */
    private var buocN = 0, muot = 0, giuTu: CFTimeInterval = 0
    /** Cảnh mới đã sẵn sàng chưa (nền của nó vẽ ở luồng phụ). Chưa thì cứ giữ kín, hạt sáng vẫn bay. */
    var choCanh: () -> Bool = { true }
    /** Thời gian đã giữ kín: chỉ làm hạt sáng bay tiếp, để lớp sáng không đứng hình. */
    private var giu: CGFloat = 0

    /** kin: gọi đúng lúc lớp sáng đã che kín màn hình; dựng cảnh mới (có thể nặng) trong đó. Lớp sáng giữ kín tới khi cảnh mới lên hình rồi mới mở,
     *  nên người chơi không bao giờ thấy lại cảnh cũ. */
    func chay(kin: (() -> Void)? = nil) {
        self.kin = kin
        capNhat(0)
        let l = CADisplayLink(target: self, selector: #selector(buoc(_:)))
        l.add(to: .main, forMode: .common); link = l
    }

    @objc private func buoc(_ l: CADisplayLink) {
        if superview == nil { link?.invalidate(); link = nil; return }
        let d = truoc == 0 ? 0 : l.timestamp - truoc
        truoc = l.timestamp
        switch buocN {
        case 0:
            t += CGFloat(min(d, 1 / 30.0))
            if t >= ToaNang.VAO { t = ToaNang.VAO; buocN = 1 }
            capNhat(t)
        case 1:
            let k = kin; kin = nil
            #if DEBUG
            let dau = CACurrentMediaTime()
            #endif
            #if DEBUG
            DoKhuc.viec("dựng cảnh") { k?() }; DoKhuc.dungThe()
            #else
            k?()
            #endif
            buocN = k == nil ? 3 : 2; giuTu = CACurrentMediaTime(); truoc = 0
            #if DEBUG
            if k != nil { NSLog("GlowParade ToaNang: dựng cảnh %.0f ms", (giuTu - dau) * 1000) }
            #endif
        case 2:
            let co = choCanh()
            muot = co && d > 0 && d < 0.034 ? muot + 1 : 0
            giu += CGFloat(min(d, 1 / 30.0)); capNhat(t)
            if muot >= 2 || CACurrentMediaTime() - giuTu > (co ? 0.5 : 1.5) {
                buocN = 3
                #if DEBUG
                NSLog("GlowParade ToaNang: giữ kín %.0f ms", (CACurrentMediaTime() - giuTu) * 1000)
                #endif
            }
        default:
            t += CGFloat(min(d, 1 / 30.0))
            if t >= ToaNang.VAO + ToaNang.RA { link?.invalidate(); link = nil; removeFromSuperview(); return }
            capNhat(t)
        }
    }

    private func sm(_ p: CGFloat) -> CGFloat { let q = min(1, max(0, p)); return q * q * (3 - 2 * q) }

    private func capNhat(_ t: CGFloat) {
        let vao = t < ToaNang.VAO
        let phase = vao ? t / ToaNang.VAO - 1 : (t - ToaNang.VAO) / ToaNang.RA
        let clock = vao ? phase * 0.28 : t - ToaNang.VAO + giu
        let w = max(1, bounds.width), h = max(1, bounds.height), r = min(w / 390, h / 740)
        let focus = sm(1 + phase)
        var x = w * 0.5, y = h * 0.39
        x += (cua.x - x) * (1 - focus); y += (cua.y - y) * (1 - focus)
        let span = hypot(w * 0.53, h * 0.65), R = span * ToaNang.KEO
        let cover = vao ? sm(1 + phase) : 1 - sm(phase / 0.68)
        CATransaction.begin(); CATransaction.setDisableActions(true)
        let tam = CGPoint(x: x / w, y: y / h), bien = CGPoint(x: (x + R) / w, y: (y + R) / h)
        fanL.opacity = Float(cover); fanL.startPoint = tam; fanL.endPoint = bien
        if !vao && phase < 0.68 {
            // chỉ khoét lớp sáng (destination-out của web): mặt nạ = 1 − độ khoét
            let op = phase / 0.68, k = ToaNang.KEO
            matL.colors = [1 - sm(op * 3), 1 - sm(op * 1.7), 1, 1].map { UIColor(white: 0, alpha: $0).cgColor }
            matL.locations = [0, max(0.002, op * 0.82), min(1, 0.33 + op), k].map { NSNumber(value: Double($0 / k)) }
            matL.startPoint = tam; matL.endPoint = bien
            if fanL.mask == nil { fanL.mask = matL }
        } else if fanL.mask != nil { fanL.mask = nil }
        let fade = vao ? sm((phase + 1) * 1.4) : 1 - sm(phase)
        let f = min(1, max(0, (clock + 0.28) / 0.85))
        for (j, l) in hat.enumerated() {
            let seed = CGFloat((j * 37) % 59) / 59
            let a = CGFloat(j) * 2.39996 + 0.33 * f
            let rad = r * (0.24 + seed * 0.86) * (12 + 332 * (1 - (1 - f) * (1 - f)))
            let px = x + cos(a) * rad, py = y + sin(a) * rad * 1.27 - 23 * r * f
            let sh = 0.65 + 0.35 * cos(CGFloat(j) * 3.5 + f * 9)
            let sz = r * (1.3 + 2.2 * seed) * sh
            let al = Float(min(1, fade * (0.6 + 0.4 * sh)))
            let q = sz * 4.6
            l.quang.frame = CGRect(x: px - q, y: py - q, width: 2 * q, height: 2 * q); l.quang.opacity = al * 0.55
            if l.glint {
                l.nhan.position = CGPoint(x: px, y: py); l.nhan.setAffineTransform(CGAffineTransform(scaleX: sz * 1.42, y: sz * 1.42))
            } else {
                let d = sz * 0.45
                l.nhan.frame = CGRect(x: px - d, y: py - d, width: 2 * d, height: 2 * d); l.nhan.cornerRadius = d
            }
            l.nhan.opacity = al
        }
        CATransaction.commit()
    }
}

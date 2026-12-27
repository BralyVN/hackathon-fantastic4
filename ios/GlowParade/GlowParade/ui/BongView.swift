import UIKit

extension NSAttributedString.Key {
    /** Chữ tên màu trong câu dạy: in đậm hơn chữ thường. */
    static let daMau = NSAttributedString.Key("glowparade.daMau")
}

/**
 Bong bóng chữ ở màn dạy và màn gặp cơ chế mới (veBong của GameView.kt bản Android, base 6.1 F16):
 khung tím than viền vàng bo 15, mũi nhọn chỉ vào thứ đang được nói tới, chữ 16 (máy hẹp 14,5) căn giữa, hiện/ẩn dần 0,22 s.
 */
final class BongView: UIView {
    private let nen = CAShapeLayer(), muiNen = CAShapeLayer(), muiVien = CAShapeLayer()
    private let chu = UILabel()
    private var cauCu = ""
    private var a: CGFloat = 0
    private var vi = 2, tx: CGFloat = 0
    private var khung = CGRect.zero
    /** Lời giới thiệu Gợi ý (vi 5); nhớ lại để lúc ẩn dần chữ không đổi chỗ xuống dòng. */
    private var laGoiY = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false; backgroundColor = .clear; alpha = 0
        // lampPromptBox8 của bản 21/12: nền #211d43, viền #ffda89, bóng đổ #110928a8 lệch 2 nhoè 5
        nen.fillColor = UIColor(hex: "#211d43").cgColor; nen.strokeColor = UIColor(hex: "#ffda89").cgColor
        nen.lineWidth = dp(2); nen.lineJoin = .round
        layer.shadowColor = UIColor(0x11, 0x09, 0x28).cgColor; layer.shadowOpacity = Float(0xa8) / 255
        layer.shadowOffset = CGSize(width: 0, height: 2); layer.shadowRadius = 2.5
        muiNen.fillColor = nen.fillColor; muiNen.strokeColor = nen.fillColor; muiNen.lineWidth = dp(3)
        muiVien.fillColor = nil; muiVien.strokeColor = nen.strokeColor; muiVien.lineWidth = dp(2); muiVien.lineJoin = .round
        for l in [nen, muiNen, muiVien] { layer.addSublayer(l) }
        chu.numberOfLines = 0; chu.textAlignment = .center
        addSubview(chu)
    }
    required init?(coder: NSCoder) { fatalError() }

    /** b: câu và điểm neo (nil = ẩn dần); neo: điểm neo ra điểm của bàn; tren/duoi: mép trên/dưới vùng chơi. */
    func cap(_ b: GameView.BongD?, neo: CGPoint, tren: CGFloat, duoi: CGFloat, cs: CGFloat, dt: Double) {
        guard let sv = superview else { return }
        let W = sv.bounds.width, hep = W < 360
        let moi = b?.text.string ?? ""
        if !moi.isEmpty && moi != cauCu, let b = b {
            // câu mới: dựng lại khung chữ, hiện dần lên
            let co = dp(hep ? 14.5 : 16)
            let s = NSMutableAttributedString(attributedString: b.text)
            let para = NSMutableParagraphStyle(); para.alignment = .center; para.lineHeightMultiple = 1.1
            s.addAttribute(.paragraphStyle, value: para, range: NSRange(location: 0, length: s.length))
            s.enumerateAttribute(.daMau, in: NSRange(location: 0, length: s.length)) { v, r, _ in
                s.addAttribute(.font, value: UIFont.systemFont(ofSize: co, weight: v != nil ? .black : .heavy), range: r)
            }
            chu.attributedText = s
            cauCu = moi; a = 0; laGoiY = b.vi == 5
        }
        let step = CGFloat(dt / 0.22)
        a = !moi.isEmpty ? min(1, a + step) : max(0, a - step)
        if a <= 0 { alpha = 0; if moi.isEmpty { cauCu = "" }; return }
        let pad = dp(hep ? 11 : 14), padY = dp(hep ? 7 : 9), G = dp(13)
        let maxW = max(40, min(laGoiY ? W : dp(290), W - dp(16)) - 2 * pad)   // lời giới thiệu Gợi ý: rộng hết màn để nằm gọn một dòng khi được
        let sz = chu.sizeThatFits(CGSize(width: maxW, height: .greatestFiniteMagnitude))
        var tw = min(maxW, ceil(sz.width) + 1)
        if laGoiY, sz.height > dp(30) {   // phải xuống dòng thì chia hai dòng đều nhau, không để rớt một chữ
            while tw > dp(120), chu.sizeThatFits(CGSize(width: tw - 4, height: .greatestFiniteMagnitude)).height <= sz.height + 0.5 { tw -= 4 }
        }
        let th = ceil(chu.sizeThatFits(CGSize(width: tw, height: .greatestFiniteMagnitude)).height)
        let w = tw + 2 * pad, h = th + 2 * padY
        if let b = b, !moi.isEmpty {
            var v = b.vi, ax = neo.x, ay = neo.y
            if v == 3 || v == 5 { ay = min(sv.bounds.height - dp(6), neo.y - dp(4)); v = 0 }
            else if v == 2 { ax = W / 2; ay = dp(10) }
            if v == 4 { ax = W / 2 }
            var duoiNeo = v == 1
            var top: CGFloat = 0
            if v == 2 { top = tren + dp(10) }
            else if v == 4 { top = duoi - h - dp(6); v = 2 }
            else if !duoiNeo { top = ay - h - G; if top < tren + dp(6) { duoiNeo = true } }
            if duoiNeo && v != 2 { top = ay + G + (b.tay ? cs * 1.75 : 0) }
            if v != 2 { top = min(max(top, tren + dp(6)), max(tren + dp(6), duoi - h - dp(6))) }
            let left = min(max(ax - w * (b.lech ? 0.22 : 0.5), dp(8)), max(dp(8), W - w - dp(8)))
            khung = CGRect(x: left, y: top, width: w, height: h)
            tx = min(max(ax - left, dp(16)), w - dp(16))
            vi = v == 2 ? 2 : duoiNeo ? 1 : 0
        }
        // khung bo góc; mũi nhọn tô nền đè lên viền ở chân mũi rồi mới vẽ hai cạnh mũi (như bản Android)
        let p = UIBezierPath(roundedRect: CGRect(x: 0, y: 0, width: khung.width, height: khung.height), cornerRadius: dp(15))
        let mn = CGMutablePath(), mv = CGMutablePath()
        if vi != 2 {
            let s7 = dp(7), yb: CGFloat = vi == 0 ? khung.height : 0, dir: CGFloat = vi == 0 ? 1 : -1
            let a0 = CGPoint(x: tx - s7 * 1.15, y: yb), a1 = CGPoint(x: tx, y: yb + dir * s7 * 1.25), a2 = CGPoint(x: tx + s7 * 1.15, y: yb)
            mn.addLines(between: [a0, a1, a2]); mn.closeSubpath()
            mn.move(to: CGPoint(x: a0.x + dp(1), y: yb)); mn.addLine(to: CGPoint(x: a2.x - dp(1), y: yb))
            mv.addLines(between: [a0, a1, a2])
        }
        transform = .identity
        frame = khung
        CATransaction.begin(); CATransaction.setDisableActions(true)
        for l in [nen, muiNen, muiVien] { l.frame = bounds }
        nen.path = p.cgPath; muiNen.path = mn; muiVien.path = mv
        CATransaction.commit()
        chu.frame = CGRect(x: pad, y: padY, width: tw, height: th)
        alpha = a
        let sc = 0.92 + 0.08 * a
        let ay: CGFloat = vi == 1 ? 0 : khung.height
        transform = CGAffineTransform(translationX: tx - khung.width / 2, y: ay - khung.height / 2).scaledBy(x: sc, y: sc).translatedBy(x: -(tx - khung.width / 2), y: -(ay - khung.height / 2))
    }
}

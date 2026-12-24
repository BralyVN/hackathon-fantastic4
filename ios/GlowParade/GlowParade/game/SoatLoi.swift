import UIKit

#if DEBUG
/**
 Bộ soát lỗi khi chơi (chỉ bản Debug, cờ -soat 1): mỗi khung hình đối chiếu luật với cái đang hiện, thấy sai thì ghi Documents/soat-loi.txt.
 Đi cùng -choiDai 3 (máy chơi như người: đoán bừa, chạm lúc đàn đang bay, lùi, xem gợi ý) và -tocDo n (mỗi khung chạy n nhịp).
 Phần đọc trạng thái bàn chơi nằm ở cuối GameView.swift; phần soát giao diện nằm ở đây.
 */
final class SoatLoi {
    static let bat = UserDefaults.standard.bool(forKey: "soat")
    static let tocDo = max(1, UserDefaults.standard.integer(forKey: "tocDo"))
    static let shared = SoatLoi()
    var dem = [String: Int](), man = 0, soMan = 0
    // trạng thái khung trước
    var id = -1, tr: [(st: Int, q: Int, j: Int, dang: Bool)] = [], taps = 0, daoNguoc = 0
    var tNghi = 0.0, tBay = 0.0, tXong = 0.0, saoTruoc = 3, daGhi = Set<String>()
    var soatUI = 0.0
    var choi: [String] = []
    private var file: URL? { FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?.appendingPathComponent("soat-loi.txt") }
    private init() { if SoatLoi.bat, let f = file { try? "bắt đầu \(Date())\n".write(to: f, atomically: true, encoding: .utf8) } }

    /** Ghi một lỗi: mỗi loại ở mỗi lượt chơi chỉ ghi một lần. */
    func loi(_ loai: String, _ chiTiet: String) {
        dem[loai, default: 0] += 1
        guard daGhi.insert(loai).inserted else { return }
        ghi("LỖI | màn \(man + 1) | \(loai) | \(chiTiet) | nước: \(choi.suffix(24).joined(separator: " "))")
    }
    func ghi(_ s: String) {
        print("soat", s); fflush(stdout)
        guard let f = file, let d = (s + "\n").data(using: .utf8), let h = try? FileHandle(forWritingTo: f) else { return }
        h.seekToEndOfFile(); h.write(d); h.closeFile()
    }

    /** Chữ bị cắt, chữ hoặc nút lòi ra ngoài màn hình, hai nút đè nhau. */
    private var daThayUI = Set<String>()
    func giaoDien(_ goc: UIView) {
        guard let w = goc.window else { return }
        var nut: [(UIView, CGRect)] = []
        func di(_ v: UIView, _ cuon: Bool) {
            if v.isHidden || v.alpha < 0.05 { return }
            let r = v.convert(v.bounds, to: w), ten = "\(type(of: v))"
            if let l = v as? UILabel, let t = l.text, !t.isEmpty, l.bounds.width > 1 {
                let can = l.sizeThatFits(CGSize(width: l.numberOfLines == 1 ? 10000 : l.bounds.width, height: 10000))
                if l.numberOfLines == 1 && !l.adjustsFontSizeToFitWidth && can.width > l.bounds.width + 1.5 { bao("chữ bị cắt ngang", "\"\(t.prefix(50))\" cần \(Int(can.width)) có \(Int(l.bounds.width))") }
                if l.numberOfLines != 1 && can.height > l.bounds.height + 3 { bao("chữ bị cắt dọc", "\"\(t.prefix(50))\" cần \(Int(can.height)) có \(Int(l.bounds.height))") }
                if !cuon && (r.minX < -1 || r.maxX > w.bounds.width + 1 || r.minY < -1 || r.maxY > w.bounds.height + 1) && r.intersects(w.bounds) { bao("chữ lòi ra ngoài", "\"\(t.prefix(50))\" \(r.integral)") }
            }
            if v is UIControl, v.isUserInteractionEnabled, r.width > 8 { nut.append((v, r)); if !cuon && !w.bounds.insetBy(dx: -1, dy: -1).contains(r) && r.intersects(w.bounds) { bao("nút lòi ra ngoài", "\(ten) \(v.accessibilityLabel ?? "") \(r.integral)") } }
            for c in v.subviews { di(c, cuon || v is UIScrollView) }
        }
        di(goc, false)
        for a in nut.indices { for b in nut.indices where b > a && nut[a].0.superview === nut[b].0.superview {
            let g = nut[a].1.insetBy(dx: 2, dy: 2).intersection(nut[b].1.insetBy(dx: 2, dy: 2))
            if !g.isNull && g.width > 4 && g.height > 4 { bao("hai nút đè nhau", "\(nut[a].0.accessibilityLabel ?? "?") / \(nut[b].0.accessibilityLabel ?? "?") \(g.integral)") }
        } }
    }
    private func bao(_ loai: String, _ ct: String) { if daThayUI.insert(loai + ct).inserted { dem[loai, default: 0] += 1; ghi("GIAO DIỆN | màn \(man + 1) | \(loai) | \(ct)") } }
}
#endif

// Bảng Cài đặt mở từ nút bánh răng ở khu vườn (chuyển từ ui/CaiDat.kt của app Android, viết lại bằng UIKit):
// khung vàng hai viền như mọi bảng chung, đom đóm vàng nghiêng ở góc trái, nút đóng vuông vàng,
// nhóm "Âm thanh" (nhạc nền, hiệu ứng, rung), "Chung" (thông báo, ngôn ngữ, chính sách, điều khoản, hỗ trợ)
// và "Chơi thử" (mở khoá tất cả màn, xoá hết chơi lại từ đầu); cuối bảng là số phiên bản.
// Biểu tượng vẽ lại từ path SVG của artifact (bộ đọc path SVG nhỏ ở cuối tệp, Cards.swift cũng dùng).
import UIKit

enum CaiDat {
    static func mo(_ app: AppHost) { app.showCard(BangCaiDat(app: app)) }

    static let VANG = UIColor(hex: "#FFDC87")
    static let KEM = UIColor(hex: "#FFF0C8")
    static let XANH = UIColor(hex: "#E1E8FF")
    static let NAU_BONG = UIColor(hex: "#75401C")

    /** Chữ theo độ đậm (CaiDat.dam của bản Android), cỡ theo dp. */
    static func dam(_ size: CGFloat, _ w: UIFont.Weight) -> UIFont { UIFont.systemFont(ofSize: dp(size), weight: w) }

    /** Màu ngọc trai của biểu tượng (#pearl: trắng → #f7fcff → #d7eaff → #b5c9ee, xiên x 0→.18, y 0→1 theo khung từng hình). */
    static func ngoc(_ c: CGContext, _ r: CGRect) {
        let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                           colors: [UIColor.white, UIColor(hex: "#F7FCFF"), UIColor(hex: "#D7EAFF"), UIColor(hex: "#B5C9EE")].map { $0.cgColor } as CFArray,
                           locations: [0, 0.53, 0.9, 1])!
        c.drawLinearGradient(g, start: CGPoint(x: r.minX, y: r.minY), end: CGPoint(x: r.minX + r.width * 0.18, y: r.maxY),
                             options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }

    /** Kích thước màn hình (điểm) lúc dựng bảng: lấy từ GameController nếu có, không thì màn hình chính. */
    static func manHinh(_ app: AppHost) -> CGSize {
        if let vc = app as? UIViewController, vc.isViewLoaded, vc.view.bounds.width > 0 { return vc.view.bounds.size }
        let s = UIApplication.shared.connectedScenes.compactMap { ($0 as? UIWindowScene)?.screen.bounds.size }.first
        return s ?? CGSize(width: 390, height: 844)
    }

    /** Màn hẹp (artifact: khung ≤ 355): tính theo đơn vị thiết kế vì mọi số đo đã nhân dp(). */
    static func hep(_ app: AppHost) -> Bool { manHinh(app).width / max(Dp.k, 0.01) <= 355 }

    /** Tiêu đề bảng phụ (h1 / h2): kem #fff1c6 rất đậm, bóng nâu 0 2px. */
    static func tieuDe(_ t: String, _ size: CGFloat) -> UILabel {
        let l = Ui.text(size, bold: true, color: UIColor(hex: "#FFF1C6"), center: true, t)
        Ui.shadow(l, NAU_BONG, dy: dp(2))
        l.accessibilityTraits = .header
        return l
    }

    /** Đặt nút vào giữa, rộng hết chỗ nhưng không quá maxW (nút vàng của bảng phụ rộng tối đa 280). */
    static func nutGiua(_ n: UIView, maxW: CGFloat = 280) -> UIView {
        let w = Ui.center(n)
        n.widthAnchor.constraint(lessThanOrEqualToConstant: dp(maxW)).isActive = true
        let k = n.widthAnchor.constraint(equalTo: w.widthAnchor); k.priority = .defaultHigh; k.isActive = true
        return w
    }

    /** Khung danh sách: nền #090f2e8c, viền 1 #f3c97038, bo 16; vạch ngăn 1dp #c2ceff24 cách lề trong `lech` hai bên. */
    static func khungDs(_ hangs: [UIView], lech: CGFloat) -> UIView {
        let box = UIView()
        box.backgroundColor = UIColor(hex: "#8C090F2E"); box.layer.cornerRadius = dp(16)
        box.layer.borderWidth = max(1, dp(1)); box.layer.borderColor = UIColor(hex: "#38F3C970").cgColor
        let s = UIStackView(); s.axis = .vertical; s.alignment = .fill
        for (i, h) in hangs.enumerated() {
            if i > 0 {
                let v = UIView(); v.isUserInteractionEnabled = false
                let line = UIView(); line.backgroundColor = UIColor(hex: "#24C2CEFF")
                v.addSubview(line); line.translatesAutoresizingMaskIntoConstraints = false
                NSLayoutConstraint.activate([line.leadingAnchor.constraint(equalTo: v.leadingAnchor, constant: dp(lech)),
                                             line.trailingAnchor.constraint(equalTo: v.trailingAnchor, constant: -dp(lech)),
                                             line.topAnchor.constraint(equalTo: v.topAnchor), line.bottomAnchor.constraint(equalTo: v.bottomAnchor),
                                             v.heightAnchor.constraint(equalToConstant: max(1, dp(1)))])
                s.addArrangedSubview(v)
            }
            s.addArrangedSubview(h)
        }
        box.addSubview(s); ghim(s, box)
        return box
    }

    /** Gắn v kín bốn cạnh của cha p (có lề). */
    static func ghim(_ v: UIView, _ p: UIView, _ l: CGFloat = 0, _ t: CGFloat = 0, _ r: CGFloat = 0, _ b: CGFloat = 0) {
        v.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([v.leadingAnchor.constraint(equalTo: p.leadingAnchor, constant: l), v.topAnchor.constraint(equalTo: p.topAnchor, constant: t),
                                     v.trailingAnchor.constraint(equalTo: p.trailingAnchor, constant: -r), v.bottomAnchor.constraint(equalTo: p.bottomAnchor, constant: -b)])
    }

    /** Đặt cỡ cố định cho view. */
    static func co(_ v: UIView, _ w: CGFloat, _ h: CGFloat) {
        v.translatesAutoresizingMaskIntoConstraints = false
        v.widthAnchor.constraint(equalToConstant: w).isActive = true
        v.heightAnchor.constraint(equalToConstant: h).isActive = true
    }

    // path SVG của artifact (viewBox 24×24)
    // anh Khải 19/12: ổ khoá mở (Mở khoá tất cả màn) và mũi tên vòng (Reset), vẽ cùng kiểu ngọc trai
    static let KHOA_THAN = "M5.5 10.5h13a2.2 2.2 0 0 1 2.2 2.2v7.1a2.2 2.2 0 0 1-2.2 2.2h-13a2.2 2.2 0 0 1-2.2-2.2v-7.1a2.2 2.2 0 0 1 2.2-2.2Z"
    static let KHOA_MOC = "M7.5 10.5V7a4.5 4.5 0 0 1 8.8-1.4"
    static let KHOA_LO = "M12 14.6v3"
    static let XOAY = "M20 12.5a8 8 0 1 1-2.6-6.4"
    static let XOAY_MUI = "M18.6 2.6v4.4h-4.4"
    static let NOT_NHAC = "M8 5q0-1.5 1.6-1.9L20 1q2-.35 2 1.7v13.5c0 4.6-8.1 5.6-8.1 1.1 0-2.8 3.4-4.1 5.6-3.5V7L10.6 9v9.6c0 4.8-8.6 5.9-8.6 1 0-2.7 3.6-4.2 6-3.5Z"
    static let LOA = "M2.5 9.5q0-1.5 1.5-1.5h3l5-4.2q1.5-1.2 1.5.7v15q0 1.9-1.5.7l-5-4.2H4q-1.5 0-1.5-1.5Z"
    static let SONG = "M16 8.5q2.5 3.5 0 7m3-10.5q4.5 6.5 0 14"
    static let TAT = "M16 9l6 6m0-6-6 6"
    static let MAY = "M9.5 2.2h5a3 3 0 0 1 3 3v13.6a3 3 0 0 1-3 3h-5a3 3 0 0 1-3-3V5.2a3 3 0 0 1 3-3Z"
    static let MAY_KHAC = "M11 19h2"
    static let MAY_SONG = "M3.1 6.5q-2 5.5 0 11m17.8-11q2 5.5 0 11"
    static let CHUONG = "M12 2.2q1.3 0 1.3 1.3v.7c3.2.7 5 3.3 5 6.5v3.5l2 2.8q.6 1.1-.7 1.1H4.4q-1.3 0-.7-1.1l2-2.8v-3.5c0-3.2 1.8-5.8 5-6.5v-.7q0-1.3 1.3-1.3Z"
    static let CHUONG_DUOI = "M9.5 19.5h5a2.5 2.5 0 0 1-5 0Z"
    static let DIA_CAU = "M12 1.8a10.2 10.2 0 1 1 0 20.4a10.2 10.2 0 1 1 0-20.4Z"
    static let DIA_CAU_KHAC = "M2 12h20M12 2C5.8 7 5.8 17 12 22C18.2 17 18.2 7 12 2Z"
    /** Xem lại phần giới thiệu: vòng tròn ngọc trai, nút phát khắc chìm. */
    static let XEM_LAI = "M12 1.8a10.2 10.2 0 1 1 0 20.4a10.2 10.2 0 1 1 0-20.4Z"
    static let XEM_LAI_KHAC = "M9.6 7.4v9.2l7.3-4.6Z"
    static let KHIEN = "M11 1.4q1-.5 2 0l7.6 3q1.1.4 1 1.9C21.4 14 19 19 13 22.4q-1 .5-2 0C5 19 2.6 14 2.4 6.3q-.1-1.5 1-1.9Z"
    static let KHIEN_TICH = "m8 11 3 3 5-6"
    static let GIAY = "M4 4.5Q4 2 6.5 2H14l6 6v11.5q0 2.5-2.5 2.5h-11Q4 22 4 19.5Z"
    static let GIAY_KHAC = "M14 2v6h6M8 12h8m-8 4h6"
    static let TAI_NGHE_QUAI = "M3 14v-3a9 9 0 1 1 18 0v4q0 6-7 6"
    static let TAI_TRAI = "M3.5 10h1.5a2.5 2.5 0 0 1 2.5 2.5v4a2.5 2.5 0 0 1-2.5 2.5h-1.5a2.5 2.5 0 0 1-2.5-2.5v-4a2.5 2.5 0 0 1 2.5-2.5Z"
    static let TAI_PHAI = "M19 10h1.5a2.5 2.5 0 0 1 2.5 2.5v4a2.5 2.5 0 0 1-2.5 2.5h-1.5a2.5 2.5 0 0 1-2.5-2.5v-4a2.5 2.5 0 0 1 2.5-2.5Z"
    static let TAI_MIC = "M11.5 19h2a2 2 0 0 1 0 4h-2a2 2 0 0 1 0-4Z"
}

// MARK: - Biểu tượng, công tắc, vạch trang trí

extension CaiDat {
    /** Biểu tượng 24×24 vẽ từ path SVG của artifact: kiểu 0 tô ngọc trai, 1 nét ngọc trai 2,4, 2 nét khắc #243255 1,9. */
    final class BieuTuong: UIView {
        private struct Phan { let p: CGPath; let kieu: Int; var hien = true }
        private var ds: [Phan]
        private let xoay: CGFloat
        init(_ phan: [(String, Int)], xoay: CGFloat = 0) {
            ds = phan.map { Phan(p: CaiDat.duong($0.0), kieu: $0.1) }
            self.xoay = xoay
            super.init(frame: .zero)
            isOpaque = false; backgroundColor = .clear; contentMode = .redraw; isUserInteractionEnabled = false
        }
        required init?(coder: NSCoder) { fatalError() }
        func hien(_ i: Int, _ b: Bool) { guard i < ds.count else { return }; ds[i].hien = b; setNeedsDisplay() }

        override func draw(_ rect: CGRect) {
            guard let c = UIGraphicsGetCurrentContext() else { return }
            let k = min(bounds.width, bounds.height) / 24
            c.saveGState()
            c.translateBy(x: (bounds.width - 24 * k) / 2, y: (bounds.height - 24 * k) / 2); c.scaleBy(x: k, y: k)
            if xoay != 0 { c.translateBy(x: 12, y: 12); c.rotate(by: xoay * .pi / 180); c.translateBy(x: -12, y: -12) }
            c.setLineCap(.round); c.setLineJoin(.round)
            // drop-shadow(0 2px 1px #060922b0): vẽ bóng lệch xuống rồi vẽ hình
            for bong in [true, false] {
                for f in ds where f.hien {
                    if bong && f.kieu == 2 { continue }
                    c.saveGState()
                    if bong { c.translateBy(x: 0, y: 1.6) }
                    let mauBong = UIColor(hex: "#B0060922").cgColor
                    c.addPath(f.p)
                    switch f.kieu {
                    case 0:
                        if bong { c.setFillColor(mauBong); c.fillPath() }
                        else { c.clip(); CaiDat.ngoc(c, f.p.boundingBoxOfPath) }
                    case 1:
                        c.setLineWidth(2.4)
                        if bong { c.setStrokeColor(mauBong); c.strokePath() }
                        else { c.replacePathWithStrokedPath(); c.clip(); CaiDat.ngoc(c, f.p.boundingBoxOfPath) }
                    default:
                        c.setLineWidth(1.9); c.setStrokeColor(UIColor(hex: "#243255").cgColor); c.strokePath()
                    }
                    c.restoreGState()
                }
            }
            c.restoreGState()
        }
    }

    /** Công tắc 50×27 của artifact: tắt nền xanh xám, núm trắng bên trái và vạch ngang; bật nền xanh lá, núm kem bên phải và dấu tích. */
    final class CongTac: UIView {
        var bat = false { didSet { setNeedsDisplay() } }
        override init(frame: CGRect) {
            super.init(frame: frame)
            isOpaque = false; backgroundColor = .clear; contentMode = .redraw; isUserInteractionEnabled = false
        }
        required init?(coder: NSCoder) { fatalError() }
        override func draw(_ rect: CGRect) {
            guard let c = UIGraphicsGetCurrentContext() else { return }
            let d = dp(1)
            let w = 50 * d, h = 27 * d, x0 = (bounds.width - w) / 2, y0 = (bounds.height - h) / 2
            let R = min(16 * d, h / 2)
            // bản 21/12: rãnh có bóng 0 1px 2px #070c22 và bóng trong mép trên inset 0 2px 3px #08132b45
            let r = CGRect(x: x0, y: y0, width: w, height: h)
            c.saveGState(); c.setShadow(offset: CGSize(width: 0, height: d), blur: 2 * d, color: UIColor(hex: "#070C22").cgColor)
            UIColor(hex: "#070C22").setFill(); UIBezierPath(roundedRect: r, cornerRadius: R).fill(); c.restoreGState()
            c.saveGState(); UIBezierPath(roundedRect: r, cornerRadius: R).addClip()
            let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                               colors: [UIColor(hex: bat ? "#168453" : "#273652").cgColor, UIColor(hex: bat ? "#4ED587" : "#506285").cgColor] as CFArray, locations: [0, 1])!
            c.drawLinearGradient(g, start: CGPoint(x: 0, y: y0), end: CGPoint(x: 0, y: y0 + h), options: [])
            let tr = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor(hex: "#4508132B").cgColor, UIColor(hex: "#0008132B").cgColor] as CFArray, locations: [0, 1])!
            c.drawLinearGradient(tr, start: CGPoint(x: 0, y: y0), end: CGPoint(x: 0, y: y0 + 4 * d), options: [])
            c.restoreGState()
            let vien = UIBezierPath(roundedRect: r.insetBy(dx: d / 2, dy: d / 2), cornerRadius: R - d / 2)
            vien.lineWidth = d; UIColor(hex: bat ? "#8EE9A4" : "#7487B3").setStroke(); vien.stroke()
            let cy = y0 + h / 2, kr = 10.5 * d
            if bat {
                // dấu tích: chữ L dày 3 xoay -45°, màu #f5ffdb
                let cx = x0 + 13 * d
                let t = UIBezierPath()
                t.move(to: CGPoint(x: cx - 4.5 * d, y: cy - 1.2 * d)); t.addLine(to: CGPoint(x: cx - 1.3 * d, y: cy + 2 * d)); t.addLine(to: CGPoint(x: cx + 5 * d, y: cy - 4.3 * d))
                t.lineWidth = 3 * d; t.lineCapStyle = .square; UIColor(hex: "#F5FFDB").setStroke(); t.stroke()
            } else {
                UIColor(hex: "#CBD6F2").setFill()
                UIBezierPath(roundedRect: CGRect(x: x0 + w - 17 * d, y: y0 + 11 * d, width: 11 * d, height: 3 * d), cornerRadius: 1.5 * d).fill()
            }
            let kx = bat ? x0 + w - d - kr - d : x0 + d + kr + d
            // núm (bản 21/12): bóng 0 1px 2px #0c103544, ánh trong trên #ffffff70, tối trong dưới #30144b26
            c.saveGState(); c.setShadow(offset: CGSize(width: 0, height: d), blur: 2 * d, color: UIColor(hex: "#440C1035").cgColor)
            UIColor(hex: "#CBD6F2").setFill(); UIBezierPath(ovalIn: CGRect(x: kx - kr, y: cy - kr, width: 2 * kr, height: 2 * kr)).fill(); c.restoreGState()
            c.saveGState()
            UIBezierPath(ovalIn: CGRect(x: kx - kr, y: cy - kr, width: 2 * kr, height: 2 * kr)).addClip()
            if bat {
                let rg = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                    colors: [UIColor.white.cgColor, UIColor(hex: "#FFF8DF").cgColor, UIColor(hex: "#F5CC84").cgColor] as CFArray, locations: [0, 0.47, 1])!
                let o = CGPoint(x: kx - kr * 0.28, y: cy - kr * 0.6)
                c.drawRadialGradient(rg, startCenter: o, startRadius: 0, endCenter: o, endRadius: kr * 1.7, options: .drawsAfterEndLocation)
            } else {
                let lg = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor.white.cgColor, UIColor(hex: "#C3D1EC").cgColor] as CFArray, locations: [0, 1])!
                c.drawLinearGradient(lg, start: CGPoint(x: 0, y: cy - kr), end: CGPoint(x: 0, y: cy + kr), options: [])
            }
            let nk = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor(hex: "#70FFFFFF").cgColor, UIColor(hex: "#00FFFFFF").cgColor, UIColor(hex: "#0030144B").cgColor, UIColor(hex: "#2630144B").cgColor] as CFArray, locations: [0, 0.2, 0.8, 1])!
            c.drawLinearGradient(nk, start: CGPoint(x: 0, y: cy - kr), end: CGPoint(x: 0, y: cy + kr), options: [])
            c.restoreGState()
            let vong = UIBezierPath(ovalIn: CGRect(x: kx - kr + d / 2, y: cy - kr + d / 2, width: 2 * kr - d, height: 2 * kr - d))
            vong.lineWidth = d; UIColor(hex: bat ? "#FFF7D9" : "#DAE7FF").setStroke(); vong.stroke()
        }
    }

    /** Vạch trang trí hai bên tên nhóm: thanh mảnh trong suốt → vàng, đầu nhọn hướng vào chữ. */
    final class VachNhom: UIView {
        private let lat: Bool
        init(lat: Bool) { self.lat = lat; super.init(frame: .zero); isOpaque = false; backgroundColor = .clear; contentMode = .redraw; isUserInteractionEnabled = false }
        required init?(coder: NSCoder) { fatalError() }
        override func draw(_ rect: CGRect) {
            guard let c = UIGraphicsGetCurrentContext() else { return }
            let w = bounds.width, h = bounds.height, d = dp(1)
            guard w > 8 * d else { return }
            if lat { c.translateBy(x: w, y: 0); c.scaleBy(x: -1, y: 1) }
            let p = UIBezierPath()
            p.move(to: CGPoint(x: 0, y: h * 0.42)); p.addLine(to: CGPoint(x: w - 7 * d, y: h * 0.42)); p.addLine(to: CGPoint(x: w - 4 * d, y: 0))
            p.addLine(to: CGPoint(x: w, y: h * 0.5)); p.addLine(to: CGPoint(x: w - 4 * d, y: h)); p.addLine(to: CGPoint(x: w - 7 * d, y: h * 0.58))
            p.addLine(to: CGPoint(x: 0, y: h * 0.58)); p.close(); p.addClip()
            let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                               colors: [UIColor.clear.cgColor, UIColor(hex: "#B3E8AF56").cgColor, UIColor(hex: "#FFDB82").cgColor] as CFArray, locations: [0, 0.81, 1])!
            c.drawLinearGradient(g, start: .zero, end: CGPoint(x: w, y: 0), options: [])
        }
    }

    /** Sao bốn cánh #ffe79b lấp lánh ở đầu bảng. */
    final class SaoNho: UIView {
        override init(frame: CGRect) { super.init(frame: frame); isOpaque = false; backgroundColor = .clear; contentMode = .redraw; isUserInteractionEnabled = false }
        required init?(coder: NSCoder) { fatalError() }
        override func draw(_ rect: CGRect) {
            let w = bounds.width, h = bounds.height
            let p = UIBezierPath()
            p.move(to: CGPoint(x: w * 0.5, y: 0)); p.addLine(to: CGPoint(x: w * 0.61, y: h * 0.39)); p.addLine(to: CGPoint(x: w, y: h * 0.5))
            p.addLine(to: CGPoint(x: w * 0.61, y: h * 0.6)); p.addLine(to: CGPoint(x: w * 0.5, y: h)); p.addLine(to: CGPoint(x: w * 0.39, y: h * 0.6))
            p.addLine(to: CGPoint(x: 0, y: h * 0.5)); p.addLine(to: CGPoint(x: w * 0.39, y: h * 0.39)); p.close()
            UIColor(hex: "#FFE79B").setFill(); p.fill()
        }
    }

    /** Lớp phủ tối của bảng phụ (chi tiết, ngôn ngữ): nằm trên bảng Cài đặt, chạm ra ngoài thì đóng. */
    final class LopPhu: UIView, UIGestureRecognizerDelegate {
        private let khiDong: () -> Void
        init(khiDong: @escaping () -> Void) {
            self.khiDong = khiDong
            super.init(frame: .zero)
            backgroundColor = UIColor(hex: "#B8060922")
            let tap = UITapGestureRecognizer(target: self, action: #selector(cham)); tap.delegate = self
            addGestureRecognizer(tap)
            accessibilityViewIsModal = true
        }
        required init?(coder: NSCoder) { fatalError() }
        @objc private func cham() { dong() }
        func dong() { removeFromSuperview(); khiDong() }
        /** Chỉ đóng khi chạm vào phần nền tối, không phải bảng con. */
        func gestureRecognizer(_ g: UIGestureRecognizer, shouldReceive t: UITouch) -> Bool { t.view === self }
        override func accessibilityPerformEscape() -> Bool { dong(); return true }
    }

    /** Một hàng của bảng: biểu tượng, chữ, phần phụ bên phải; chạm thì nền sáng lên (#7284b32e, bo 14). */
    final class Hang: UIControl {
        let h = UIStackView()
        let ten: UILabel
        var on: (() -> Void)?
        init(icon: UIView, ten t: String, lech: CGFloat, hep: Bool) {
            ten = UILabel()
            ten.font = CaiDat.dam(hep ? 15 : 16, .heavy); ten.textColor = CaiDat.XANH; ten.numberOfLines = 0
            ten.text = t
            super.init(frame: .zero)
            layer.cornerRadius = dp(14)
            h.axis = .horizontal; h.alignment = .center; h.isUserInteractionEnabled = false
            h.isLayoutMarginsRelativeArrangement = true
            h.directionalLayoutMargins = NSDirectionalEdgeInsets(top: dp(6), leading: dp(lech), bottom: dp(6), trailing: dp(lech))
            CaiDat.co(icon, px(25), px(25))
            h.addArrangedSubview(icon); h.setCustomSpacing(11, after: icon); self.icon = icon
            h.addArrangedSubview(ten)
            ten.setContentHuggingPriority(.defaultLow, for: .horizontal)
            ten.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            addSubview(h); CaiDat.ghim(h, self)
            heightAnchor.constraint(greaterThanOrEqualToConstant: dp(44)).isActive = true
            addTarget(self, action: #selector(bam), for: .touchUpInside)
            isAccessibilityElement = true; accessibilityLabel = t; accessibilityTraits = .button
        }
        required init?(coder: NSCoder) { fatalError() }
        @objc private func bam() { on?() }
        private weak var icon: UIView?
        override var isHighlighted: Bool {
            didSet {
                backgroundColor = isHighlighted ? UIColor(hex: "#2E7284B3") : .clear
                icon?.transform = isHighlighted ? CGAffineTransform(scaleX: 0.94, y: 0.94) : .identity
            }
        }
    }
}

// MARK: - Bảng Cài đặt

final class BangCaiDat: UIView {
    private let app: AppHost
    /** Màn hẹp (artifact: khung ≤ 355): chữ, đom đóm và lề nhỏ lại. */
    private let hep: Bool
    private let lech: CGFloat
    private let phienBan = (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? ""
    private var congTac = [String: CaiDat.CongTac]()
    private var hangCT = [String: CaiDat.Hang]()
    private var sao = [UIView]()
    private var giaTriNgu: UILabel?
    private let cuon = UIScrollView()
    private let noi = UIStackView()
    private var caoToiDa: NSLayoutConstraint!
    private weak var lop: CaiDat.LopPhu?
    private var daLapLanh = false

    init(app: AppHost) {
        self.app = app
        hep = CaiDat.hep(app)
        lech = hep ? 9 : 12
        super.init(frame: .zero)
        accessibilityIdentifier = "caidat"
        clipsToBounds = false
        // khung vàng hai viền của bảng chung
        let nen = Card(); nen.isUserInteractionEnabled = false
        addSubview(nen); CaiDat.ghim(nen, self)

        let dau = dauBang()
        addSubview(dau)
        dau.translatesAutoresizingMaskIntoConstraints = false
        // bảng cao tối đa bằng chỗ trống trừ 18 trên, 18 dưới (artifact: calc(100% - 36px)); phần dưới tiêu đề cuộn
        let sz = CaiDat.manHinh(app)
        caoToiDa = heightAnchor.constraint(lessThanOrEqualToConstant: max(dp(240), sz.height - dp(36) - dp(80)))
        caoToiDa.isActive = true

        cuon.showsVerticalScrollIndicator = true; cuon.showsHorizontalScrollIndicator = false
        cuon.alwaysBounceVertical = false; cuon.indicatorStyle = .white
        let g = dp(hep ? 11 : 14)
        cuon.contentInset = .zero
        addSubview(cuon); cuon.translatesAutoresizingMaskIntoConstraints = false
        noi.axis = .vertical; noi.alignment = .fill
        cuon.addSubview(noi); noi.translatesAutoresizingMaskIntoConstraints = false
        let caoCuon = cuon.heightAnchor.constraint(equalTo: noi.heightAnchor); caoCuon.priority = UILayoutPriority(740)
        NSLayoutConstraint.activate([
            dau.topAnchor.constraint(equalTo: topAnchor, constant: dp(7)), dau.leadingAnchor.constraint(equalTo: leadingAnchor),
            dau.trailingAnchor.constraint(equalTo: trailingAnchor), dau.heightAnchor.constraint(equalToConstant: dp(58)),
            cuon.topAnchor.constraint(equalTo: dau.bottomAnchor), cuon.leadingAnchor.constraint(equalTo: leadingAnchor),
            cuon.trailingAnchor.constraint(equalTo: trailingAnchor), cuon.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -dp(9)),
            noi.topAnchor.constraint(equalTo: cuon.contentLayoutGuide.topAnchor), noi.bottomAnchor.constraint(equalTo: cuon.contentLayoutGuide.bottomAnchor),
            noi.leadingAnchor.constraint(equalTo: cuon.contentLayoutGuide.leadingAnchor, constant: g),
            noi.trailingAnchor.constraint(equalTo: cuon.contentLayoutGuide.trailingAnchor, constant: -g),
            noi.widthAnchor.constraint(equalTo: cuon.frameLayoutGuide.widthAnchor, constant: -2 * g),
            caoCuon,
        ])
        let caoMin = cuon.heightAnchor.constraint(greaterThanOrEqualToConstant: dp(120)); caoMin.isActive = true

        // bản 21/12 (§4.1): biểu tượng hàng là hình vẽ ngọc trai mới (dialog_gp-*), hiệu ứng âm thanh / reset dùng hình loa / mũi tên vòng của phím HUD
        noi.addArrangedSubview(nhom(Chu.T("cd_am"), [
            hang("nhac", Chu.T("cd_nhac"), anh("dialog_gp-nhac")),
            hang("hieu", Chu.T("cd_hieu"), anhKit("xamon_t")),
            hang("rung", Chu.T("cd_rung"), anh("dialog_gp-rung"))]))
        noi.addArrangedSubview(nhom(Chu.T("cd_chung"), [
            hang("tb", Chu.T("cd_tb"), anh("dialog_gp-tb")),
            // trang chọn ngôn ngữ có cảnh và phần giới thiệu mở toàn màn hình như openLights(-1) / openLights(1) của web
            muc(anh("dialog_gp-cdNgu"), Chu.T("ngonngu"), coGiaTri: true) { [weak self] in self?.app.moGioiThieu(-1) },
            muc(CaiDat.BieuTuong([(CaiDat.XEM_LAI, 0), (CaiDat.XEM_LAI_KHAC, 2)]), Chu.T("xemlai"), coGiaTri: false) { [weak self] in self?.app.moGioiThieu(1) },
            muc(anh("dialog_gp-cdBm"), Chu.T("cd_bm"), coGiaTri: false) { [weak self] in self?.moChiTiet(Chu.T("cd_bm"), Chu.T("cd_bm2")) },
            muc(anh("dialog_gp-cdDk"), Chu.T("cd_dk"), coGiaTri: false) { [weak self] in self?.moChiTiet(Chu.T("cd_dk"), Chu.T("cd_dk2")) },
            muc(anh("dialog_gp-cdHt"), Chu.T("cd_ht"), coGiaTri: false) { [weak self] in
                guard let s = self else { return }
                s.moChiTiet(Chu.T("cd_ht"), Chu.T("cd_ht2", ["v": s.phienBan]))
            }]))
        // anh Khải 19/12: nhóm "Chơi thử": công tắc mở khoá tất cả màn và nút Reset (xoá hết, chơi lại như người mới)
        var thu = [hang("mohet", Chu.T("cd_mohet"), anh("dialog_gp-cdMo")), nutXoa()]
        #if DEBUG
        thu.insert(nutTrinhDo(), at: 1)
        #endif
        noi.addArrangedSubview(nhom(Chu.T("cd_thu"), thu))
        let pb = Ui.text(13, color: UIColor(hex: "#B3C1E3"), center: true, Chu.T("cd_pb", ["v": phienBan]))
        pb.font = CaiDat.dam(13, .bold)
        let pbW = UIView(); pbW.addSubview(pb); CaiDat.ghim(pb, pbW, 0, dp(9), 0, dp(4))
        noi.addArrangedSubview(pbW)
        docLai()

        // quay lại từ hộp thoại quyền thông báo hoặc Cài đặt hệ thống: đọc lại trạng thái công tắc
        NotificationCenter.default.addObserver(self, selector: #selector(veApp), name: UIApplication.didBecomeActiveNotification, object: nil)
    }
    required init?(coder: NSCoder) { fatalError() }

    @objc private func veApp() { docLai(); after(0.4) { [weak self] in self?.docLai() } }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard let w = window else { lop?.removeFromSuperview(); return }
        // chiều cao tối đa theo đúng vùng an toàn của cửa sổ
        let sa = w.rootViewController?.view.safeAreaInsets ?? w.safeAreaInsets
        let cho = w.bounds.height - sa.top - sa.bottom
        caoToiDa.constant = max(dp(240), cho - dp(36))
        if !daLapLanh { daLapLanh = true; lapLanh() }
        docLai()
    }

    /** Nút Back / vuốt lùi: đang mở bảng phụ thì đóng bảng phụ (true); không thì để bộ điều khiển đóng bảng Cài đặt (false). */
    func onBack() -> Bool {
        if let l = lop { l.dong(); return true }
        return false
    }

    /** Đọc lại trạng thái các công tắc và ngôn ngữ đang chọn. */
    func docLai() {
        for (k, v) in congTac {
            let b = k == "mohet" ? app.progress.moHet : app.caiDat(k)
            v.bat = b
            hangCT[k]?.accessibilityValue = b ? "1" : "0"
            if let h = hangCT[k] { h.accessibilityTraits = b ? [.button, .selected] : .button }
        }
        giaTriNgu?.text = Chu.ngus.first { $0.0 == Chu.ngu }?.1 ?? Chu.ngu
    }

    // ---------- đầu bảng ----------
    private func dauBang() -> UIView {
        let v = UIView(); v.clipsToBounds = false
        // quầng sáng sau tiêu đề: elip closest-side #7084c044 → trong suốt
        let quang = QuangElip(); v.addSubview(quang); CaiDat.ghim(quang, v)
        let dom = dp(hep ? 88 : 106)
        let iv = UIImageView(image: app.kit.img("ddcaidat")); iv.contentMode = .scaleAspectFit; iv.isAccessibilityElement = false
        v.addSubview(iv); CaiDat.co(iv, dom, dom)
        NSLayoutConstraint.activate([iv.leadingAnchor.constraint(equalTo: v.leadingAnchor, constant: dp(hep ? -1 : -4)),
                                     iv.topAnchor.constraint(equalTo: v.topAnchor, constant: dp(hep ? -17 : -24))])
        iv.transform = CGAffineTransform(rotationAngle: 13 * .pi / 180)
        func saoO(_ w: CGFloat, _ h: CGFloat, trai: CGFloat?, phai: CGFloat?, tren: CGFloat) {
            let s = CaiDat.SaoNho(); sao.append(s); v.addSubview(s); CaiDat.co(s, dp(w), dp(h))
            s.topAnchor.constraint(equalTo: v.topAnchor, constant: dp(tren)).isActive = true
            if let t = trai { s.leadingAnchor.constraint(equalTo: v.leadingAnchor, constant: dp(t)).isActive = true }
            else if let p = phai { s.trailingAnchor.constraint(equalTo: v.trailingAnchor, constant: -dp(p)).isActive = true }
        }
        saoO(11, 13, trai: 16, phai: nil, tren: 18)
        if hep { saoO(8, 9, trai: 58, phai: nil, tren: 44) } else { saoO(8, 9, trai: 72, phai: nil, tren: 49) }
        saoO(7, 8, trai: nil, phai: 79, tren: 11)

        // tiêu đề 29 (25 khi hẹp), hai vạch sáng 28×12 (20×12) cách 9 (6); tên dài thì thu chữ để không đè lên đom đóm và nút đóng
        let size: CGFloat = hep ? 25 : 29
        let chu = Ui.text(size, bold: true, color: UIColor(hex: "#FFF1C6"), center: true, Chu.T("cd"))
        chu.numberOfLines = 1; chu.adjustsFontSizeToFitWidth = true; chu.minimumScaleFactor = 18 / size
        chu.lineBreakMode = .byTruncatingTail; chu.accessibilityTraits = .header
        chu.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        Ui.shadow(chu, CaiDat.NAU_BONG, dy: dp(2))
        let vw = dp(hep ? 20 : 28), gap = dp(hep ? 6 : 9)
        let v1 = Vach(lat: false), v2 = Vach(lat: true)
        let tde = UIStackView(arrangedSubviews: [v1, chu, v2]); tde.axis = .horizontal; tde.alignment = .center; tde.spacing = gap
        for x in [v1, v2] { x.widthAnchor.constraint(equalToConstant: vw).isActive = true; x.heightAnchor.constraint(equalToConstant: dp(12)).isActive = true }
        v.addSubview(tde); tde.translatesAutoresizingMaskIntoConstraints = false
        let le = dp(hep ? 60 : 70)
        NSLayoutConstraint.activate([tde.centerXAnchor.constraint(equalTo: v.centerXAnchor), tde.centerYAnchor.constraint(equalTo: v.centerYAnchor),
                                     tde.leadingAnchor.constraint(greaterThanOrEqualTo: v.leadingAnchor, constant: le),
                                     tde.trailingAnchor.constraint(lessThanOrEqualTo: v.trailingAnchor, constant: -le)])

        // nút đóng (bản 21/12 .dong8): ô 44×44 xanh chàm, hình gp-close 24×24, cách trên 9 phải 10
        let dong = NutDong { [weak self] in
            guard let s = self else { return }
            s.app.sfx.play("go", pan: 0, rate: 1, vol: 0.5); s.app.showCard(nil)
        }
        dong.accessibilityLabel = Chu.T("a_dongcd")
        v.addSubview(dong); CaiDat.co(dong, px(44), px(44))
        NSLayoutConstraint.activate([dong.trailingAnchor.constraint(equalTo: v.trailingAnchor, constant: -px(10)),
                                     dong.topAnchor.constraint(equalTo: v.topAnchor, constant: px(9) - dp(7))])
        return v
    }

    /** Lấp lánh lúc mở bảng: ba sao bật từ nhỏ lên to rồi về cỡ thật (.85 giây, lệch 0 / .16 / .3 giây). */
    private func lapLanh() {
        if UIAccessibility.isReduceMotionEnabled { return }
        for (i, s) in sao.enumerated() {
            s.alpha = 0; s.transform = CGAffineTransform(translationX: 0, y: dp(6)).scaledBy(x: 0.3, y: 0.3)
            let dl = [0, 0.16, 0.3][min(i, 2)]
            UIView.animate(withDuration: 0.39, delay: dl, options: [.curveEaseOut, .allowUserInteraction], animations: {
                s.alpha = 1; s.transform = CGAffineTransform(scaleX: 1.42, y: 1.42)
            }, completion: { _ in
                UIView.animate(withDuration: 0.46, delay: 0, options: [.curveEaseOut, .allowUserInteraction], animations: { s.transform = .identity })
            })
        }
    }

    // ---------- nhóm và hàng ----------
    private func nhom(_ ten: String, _ hangs: [UIView]) -> UIView {
        let s = UIStackView(); s.axis = .vertical; s.alignment = .fill
        let dau = UIView()
        let l = UILabel(); l.text = ten; l.font = Ui.font(18); l.textColor = CaiDat.VANG; l.textAlignment = .center
        l.numberOfLines = 0; l.accessibilityTraits = .header
        l.layer.shadowColor = UIColor(hex: "#080E25").cgColor; l.layer.shadowOpacity = 1; l.layer.shadowRadius = dp(2); l.layer.shadowOffset = CGSize(width: 0, height: dp(2))
        let a = CaiDat.VachNhom(lat: false), b = CaiDat.VachNhom(lat: true)
        for x in [l, a, b] as [UIView] { dau.addSubview(x); x.translatesAutoresizingMaskIntoConstraints = false }
        NSLayoutConstraint.activate([
            dau.heightAnchor.constraint(greaterThanOrEqualToConstant: dp(34)),
            l.centerXAnchor.constraint(equalTo: dau.centerXAnchor), l.centerYAnchor.constraint(equalTo: dau.centerYAnchor),
            l.topAnchor.constraint(greaterThanOrEqualTo: dau.topAnchor, constant: dp(4)), l.bottomAnchor.constraint(lessThanOrEqualTo: dau.bottomAnchor, constant: -dp(4)),
            a.leadingAnchor.constraint(equalTo: dau.leadingAnchor), a.trailingAnchor.constraint(equalTo: l.leadingAnchor, constant: -dp(10)),
            b.leadingAnchor.constraint(equalTo: l.trailingAnchor, constant: dp(10)), b.trailingAnchor.constraint(equalTo: dau.trailingAnchor),
            a.heightAnchor.constraint(equalToConstant: dp(8)), b.heightAnchor.constraint(equalToConstant: dp(8)),
            a.centerYAnchor.constraint(equalTo: l.centerYAnchor), b.centerYAnchor.constraint(equalTo: l.centerYAnchor),
            l.leadingAnchor.constraint(greaterThanOrEqualTo: dau.leadingAnchor, constant: dp(22)),
            l.trailingAnchor.constraint(lessThanOrEqualTo: dau.trailingAnchor, constant: -dp(22)),
        ])
        s.addArrangedSubview(dau)
        s.addArrangedSubview(CaiDat.khungDs(hangs, lech: lech))
        return s
    }

    /** Hàng có công tắc (âm thanh, rung, thông báo, mở khoá tất cả màn). */
    /** Biểu tượng hàng từ asset (vẽ trên khung 32×32). */
    private func anh(_ ten: String) -> UIView {
        let iv = UIImageView(image: UIImage(named: ten)); iv.contentMode = .scaleAspectFit; iv.isUserInteractionEnabled = false
        iv.layer.shadowColor = UIColor(hex: "#110a28").cgColor; iv.layer.shadowOpacity = 0.36; iv.layer.shadowRadius = 0.5; iv.layer.shadowOffset = CGSize(width: 0, height: 1)
        return iv
    }
    /** Biểu tượng hàng từ ảnh kit cắt sát (hình phím HUD: loa, mũi tên vòng). */
    private func anhKit(_ k: String) -> UIView {
        let iv = UIImageView(image: CaiDat.anhSat(app.kit, k)); iv.contentMode = .scaleAspectFit; iv.isUserInteractionEnabled = false
        return iv
    }

    private func hang(_ k: String, _ ten: String, _ bt: UIView) -> UIView {
        let ct = CaiDat.CongTac(); congTac[k] = ct
        let h = CaiDat.Hang(icon: bt, ten: ten, lech: lech, hep: hep)
        CaiDat.co(ct, dp(50), dp(44))
        h.h.setCustomSpacing(dp(8), after: h.ten)
        h.h.addArrangedSubview(ct)
        hangCT[k] = h
        h.on = { [weak self, weak ct, weak h] in
            guard let s = self, let ct = ct, let h = h else { return }
            let b = !ct.bat; ct.bat = b
            if k == "mohet" {
                // anh Khải 19/12: công tắc "Mở khoá tất cả màn" trong Cài đặt
                s.app.progress.moHet = b; s.app.refreshTexts()
            } else {
                // thông báo: bộ điều khiển hỏi quyền iOS; quay về app thì veApp đọc lại công tắc
                s.app.doiCaiDat(k, b)
            }
            if b && k == "hieu" { s.app.sfx.play("go", pan: 0, rate: 1, vol: 0.6) }
            if b && k == "rung" { s.app.haptic("medium") }
            h.accessibilityValue = b ? "1" : "0"; h.accessibilityTraits = b ? [.button, .selected] : .button
        }
        return h
    }

    #if DEBUG
    /** Hàng "Trình độ" (chỉ bản Debug): bấm để ép nhóm lần lượt Tự chấm → Đang học → Phổ thông → Giỏi; lượt chơi kế tiếp mới theo nhóm mới. */
    private func nutTrinhDo() -> UIView {
        let td = app.progress.td
        let h = CaiDat.Hang(icon: anhKit("xamon_t"), ten: "Trình độ: " + td.nhan, lech: lech, hep: hep)
        h.on = { [weak self, weak h] in
            td.doiEp(); h?.ten.text = "Trình độ: " + td.nhan; h?.accessibilityLabel = h?.ten.text
            self?.app.haptic("light")
        }
        return h
    }
    #endif

    /** Hàng Reset: bấm lần đầu đổi chữ thành "Bấm lần nữa để xoá hết" (chữ đỏ), bấm lần nữa thì xoá hết và chơi lại từ đầu. */
    private func nutXoa() -> UIView {
        let h = CaiDat.Hang(icon: anhKit("xreset_t"), ten: Chu.T("cd_xoa"), lech: lech, hep: hep)
        var chac = false
        h.on = { [weak self, weak h] in
            guard let s = self, let h = h else { return }
            if !chac {
                chac = true; h.ten.text = Chu.T("xoa2"); h.ten.textColor = UIColor(hex: "#FF8A80"); h.accessibilityLabel = Chu.T("xoa2")
                s.app.haptic("medium")
                UIAccessibility.post(notification: .announcement, argument: Chu.T("xoa2"))
            } else {
                s.tuDau()
            }
        }
        return h
    }

    /** Xoá hết tiến độ rồi chơi lại như người chơi mới từ màn 1 (Intro.tuDau của bản Android). */
    private func tuDau() {
        let app = self.app
        lop?.removeFromSuperview()
        app.showCard(nil)
        app.progress.xoaHet()
        app.refreshTexts()
        app.playLevel(0)
    }

    /** Hàng mở bảng phụ: chữ, giá trị vàng (nếu có) và mũi tên. */
    private func muc(_ icon: UIView, _ ten: String, coGiaTri: Bool, on: @escaping () -> Void) -> UIView {
        let h = CaiDat.Hang(icon: icon, ten: ten, lech: lech, hep: hep)
        if coGiaTri {
            let g = UILabel(); g.font = CaiDat.dam(hep ? 13 : 14, .heavy); g.textColor = CaiDat.VANG; g.numberOfLines = 1
            g.setContentCompressionResistancePriority(.required, for: .horizontal); g.setContentHuggingPriority(.required, for: .horizontal)
            h.h.setCustomSpacing(dp(8), after: h.ten)
            h.h.addArrangedSubview(g); giaTriNgu = g
        }
        // mũi tên: hình gp-chevron vàng 16×16 (bản 21/12)
        let mt = UIImageView(image: UIImage(named: "dialog_gp-chevron")); mt.contentMode = .scaleAspectFit; mt.isUserInteractionEnabled = false
        CaiDat.co(mt, px(16), px(16))
        if let last = h.h.arrangedSubviews.last { h.h.setCustomSpacing(dp(coGiaTri ? 1 : 8), after: last) }
        h.h.addArrangedSubview(mt)
        // lề phải trừ 4 như bản Android
        h.h.directionalLayoutMargins.trailing = max(0, dp(lech) - dp(4))
        h.on = { [weak self] in self?.app.sfx.play("go", pan: 0, rate: 1.1, vol: 0.5); on() }
        return h
    }

    // ---------- bảng phụ ----------
    private func phu(_ the: UIView) {
        guard let host = window ?? superview else { return }
        lop?.removeFromSuperview()
        let l = CaiDat.LopPhu { [weak self] in
            if let s = self { UIAccessibility.post(notification: .screenChanged, argument: s) }
        }
        host.addSubview(l); CaiDat.ghim(l, host)
        l.addSubview(the); the.translatesAutoresizingMaskIntoConstraints = false
        let rong = bounds.width > 0 ? bounds.width : min(dp(346), host.bounds.width - dp(28))
        NSLayoutConstraint.activate([the.centerXAnchor.constraint(equalTo: l.centerXAnchor), the.centerYAnchor.constraint(equalTo: l.centerYAnchor),
                                     the.widthAnchor.constraint(equalToConstant: rong),
                                     the.heightAnchor.constraint(lessThanOrEqualTo: l.safeAreaLayoutGuide.heightAnchor, constant: -dp(32))])
        lop = l
        l.alpha = 0
        UIView.animate(withDuration: 0.18) { l.alpha = 1 }
        UIAccessibility.post(notification: .screenChanged, argument: the)
    }

    private func moChiTiet(_ ten: String, _ noiDung: String) {
        let t = CaiDat.tieuDe(ten, 23)
        let body = UILabel(); body.numberOfLines = 0
        let ps = NSMutableParagraphStyle(); ps.alignment = .center; ps.lineHeightMultiple = 1.18
        body.attributedText = NSAttributedString(string: noiDung, attributes: [.font: CaiDat.dam(15, .semibold), .foregroundColor: CaiDat.XANH, .paragraphStyle: ps])
        let nut = Ui.nut(Chu.T("hieu"), chinh: true) { [weak self] in self?.lop?.dong() }
        let c = Ui.card(nil, [t, body, CaiDat.nutGiua(nut)])
        c.stack.setCustomSpacing(dp(12), after: t); c.stack.setCustomSpacing(dp(20), after: body)
        phu(c)
    }
}

// MARK: - Phần nhỏ chỉ bảng Cài đặt dùng

/** Quầng sáng elip sau tiêu đề (#7084c044 → trong suốt). */
private final class QuangElip: UIView {
    override init(frame: CGRect) { super.init(frame: frame); isOpaque = false; backgroundColor = .clear; contentMode = .redraw; isUserInteractionEnabled = false }
    required init?(coder: NSCoder) { fatalError() }
    override func draw(_ rect: CGRect) {
        guard let c = UIGraphicsGetCurrentContext(), bounds.width > 0, bounds.height > 0 else { return }
        let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor(hex: "#447084C0").cgColor, UIColor.clear.cgColor] as CFArray, locations: [0, 1])!
        c.translateBy(x: bounds.midX, y: bounds.midY); c.scaleBy(x: bounds.width / 2, y: bounds.height / 2)
        c.drawRadialGradient(g, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 1, options: [])
    }
}

/** Nút đóng bảng Cài đặt (.dong8 bản 21/12): 44×44 bo 14, nền xanh chàm #525589 → #2e3567 (165°), ánh trong mép trên,
 *  gờ đáy 0 3 1 #171c42 + bóng 0 4 5 #06092555, hình gp-close 24×24; nhấn thì lún 2 và gờ còn 1. */
final class NutDong: UIControl {
    private let on: () -> Void
    private let iv = UIImageView(image: UIImage(named: "dialog_gp-close"))
    init(on: @escaping () -> Void) {
        self.on = on
        super.init(frame: .zero)
        isOpaque = false; backgroundColor = .clear; contentMode = .redraw; clipsToBounds = false
        iv.contentMode = .scaleAspectFit; iv.isUserInteractionEnabled = false
        addSubview(iv)
        addTarget(self, action: #selector(bam), for: .touchUpInside)
        isAccessibilityElement = true; accessibilityTraits = .button
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func bam() { on() }
    override var isHighlighted: Bool { didSet { if isHighlighted != oldValue { setNeedsDisplay(); setNeedsLayout() } } }
    override func layoutSubviews() {
        super.layoutSubviews()
        let k: CGFloat = isHighlighted ? px(2) : 0, s = min(px(24), bounds.width * 0.55)
        iv.frame = CGRect(x: (bounds.width - s) / 2, y: (bounds.height - s) / 2 + k, width: s, height: s)
    }
    override func draw(_ rect: CGRect) {
        guard let c = UIGraphicsGetCurrentContext() else { return }
        let nhan = isHighlighted, r: CGFloat = px(14)
        let q = CGRect(x: 0, y: nhan ? 2 : 0, width: bounds.width, height: bounds.height - px(4))
        if !nhan {
            c.saveGState(); c.setShadow(offset: CGSize(width: 0, height: 4), blur: 5, color: UIColor(hex: "#55060925").cgColor)
            UIColor(hex: "#171c42").setFill(); UIBezierPath(roundedRect: q.offsetBy(dx: 0, dy: px(3)), cornerRadius: r).fill(); c.restoreGState()
        } else {
            UIColor(hex: "#171c42").setFill(); UIBezierPath(roundedRect: q.offsetBy(dx: 0, dy: 1), cornerRadius: r).fill()
        }
        c.saveGState(); UIBezierPath(roundedRect: q, cornerRadius: r).addClip()
        let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor(hex: "#525589").cgColor, UIColor(hex: "#2e3567").cgColor] as CFArray, locations: [0, 0.84])!
        // 165°: gần như từ trên xuống, lệch nhẹ sang phải
        c.drawLinearGradient(g, start: CGPoint(x: q.minX + q.width * 0.37, y: q.minY), end: CGPoint(x: q.minX + q.width * 0.63, y: q.maxY), options: [.drawsAfterEndLocation])
        let a = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor(hex: nhan ? "#55191530" : "#24ffffff").cgColor, UIColor(hex: "#00ffffff").cgColor] as CFArray, locations: [0, 1])!
        c.drawLinearGradient(a, start: CGPoint(x: 0, y: q.minY), end: CGPoint(x: 0, y: q.minY + (nhan ? 4 : 3)), options: [])
        c.restoreGState()
    }
}

// MARK: - Ảnh cắt sát

extension CaiDat {
    private static var cacheSat = [String: UIImage]()

    /** Ảnh kit cắt sát phần trong suốt (biến thể "_t" của bản Android: xreset_t, xhint_t, xnha_t, xchoi_t...). */
    static func anhSat(_ kit: Kit, _ k: String) -> UIImage? {
        if let i = cacheSat[k] { return i }
        let goc = k.hasSuffix("_t") ? String(k.dropLast(2)) : k
        guard let im = kit.img(goc), let cg = im.cgImage else { return nil }
        let w = cg.width, h = cg.height
        var x0 = w, y0 = h, x1 = -1, y1 = -1
        var buf = [UInt8](repeating: 0, count: w * h * 4)
        buf.withUnsafeMutableBytes { raw in
            guard let ctx = CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            let b = raw.bindMemory(to: UInt8.self)
            for y in 0..<h {
                for x in 0..<w where b[(y * w + x) * 4 + 3] > 8 {
                    if x < x0 { x0 = x }; if x > x1 { x1 = x }; if y < y0 { y0 = y }; if y > y1 { y1 = y }
                }
            }
        }
        var out = im
        if x1 >= x0, y1 >= y0, let c = cg.cropping(to: CGRect(x: x0, y: y0, width: x1 - x0 + 1, height: y1 - y0 + 1)) {
            out = UIImage(cgImage: c, scale: im.scale, orientation: .up)
        }
        cacheSat[k] = out
        return out
    }
}

// MARK: - Đọc path SVG (thay PathParser của Android)

extension CaiDat {
    private static var cacheDuong = [String: CGPath]()

    /** Dựng CGPath từ chuỗi path SVG (M L H V C S Q T A Z, hoa / thường). Kết quả được nhớ lại theo chuỗi. */
    static func duong(_ d: String) -> CGPath {
        if let p = cacheDuong[d] { return p }
        var doc = DocDuong(d)
        let p = doc.doc()
        cacheDuong[d] = p
        return p
    }

    /** Hình tròn / elip dạng path SVG (hai cung nửa vòng), như tron() của The614. */
    static func tron(_ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat, _ ry: CGFloat? = nil) -> String {
        let r2 = ry ?? rx
        return "M\(cx - rx) \(cy)A\(rx) \(r2) 0 1 0 \(cx + rx) \(cy)A\(rx) \(r2) 0 1 0 \(cx - rx) \(cy)Z"
    }
}

/** Bộ đọc path SVG. */
private struct DocDuong {
    private let b: [UInt8]
    private var i = 0
    init(_ s: String) { b = Array(s.utf8) }

    private mutating func boQua() { while i < b.count, b[i] == 32 || b[i] == 44 || b[i] == 9 || b[i] == 10 || b[i] == 13 { i += 1 } }
    private func laSo(_ c: UInt8) -> Bool { (c >= 48 && c <= 57) || c == 45 || c == 43 || c == 46 }
    private func laLenh(_ c: UInt8) -> Bool { ((c >= 65 && c <= 90) || (c >= 97 && c <= 122)) && c != 101 && c != 69 }

    private mutating func so() -> CGFloat? {
        boQua()
        guard i < b.count, laSo(b[i]) else { return nil }
        let s = i
        if b[i] == 45 || b[i] == 43 { i += 1 }
        var cham = false
        while i < b.count {
            let c = b[i]
            if c >= 48 && c <= 57 { i += 1 } else if c == 46 && !cham { cham = true; i += 1 } else { break }
        }
        if i < b.count, b[i] == 101 || b[i] == 69 {
            i += 1
            if i < b.count, b[i] == 45 || b[i] == 43 { i += 1 }
            while i < b.count, b[i] >= 48 && b[i] <= 57 { i += 1 }
        }
        return CGFloat(Double(String(decoding: b[s..<i], as: UTF8.self)) ?? 0)
    }
    /** Cờ của lệnh cung (0 / 1, có thể viết liền). */
    private mutating func co() -> Bool? {
        boQua()
        guard i < b.count else { return nil }
        if b[i] == 48 || b[i] == 49 { let v = b[i] == 49; i += 1; return v }
        return nil
    }

    mutating func doc() -> CGPath {
        let p = CGMutablePath()
        var lenh: UInt8 = 0
        var cur = CGPoint.zero, dau = CGPoint.zero
        var c2: CGPoint? = nil   // điểm điều khiển thứ hai của lệnh C/S trước (cho S)
        var q1: CGPoint? = nil   // điểm điều khiển của lệnh Q/T trước (cho T)
        func pt(_ x: CGFloat, _ y: CGFloat, _ rel: Bool) -> CGPoint { rel ? CGPoint(x: cur.x + x, y: cur.y + y) : CGPoint(x: x, y: y) }
        loop: while true {
            boQua()
            if i >= b.count { break }
            let ch = b[i]
            if laLenh(ch) { lenh = ch; i += 1 }
            else if lenh == 0 || !laSo(ch) { break }
            let rel = lenh >= 97
            let k = lenh | 0x20
            var moiC: CGPoint? = nil, moiQ: CGPoint? = nil
            switch k {
            case 109: // m
                guard let x = so(), let y = so() else { break loop }
                cur = pt(x, y, rel); dau = cur; p.move(to: cur)
                lenh = rel ? 108 : 76   // các cặp số sau là lệnh L
            case 108: // l
                guard let x = so(), let y = so() else { break loop }
                cur = pt(x, y, rel); p.addLine(to: cur)
            case 104: // h
                guard let x = so() else { break loop }
                cur = CGPoint(x: rel ? cur.x + x : x, y: cur.y); p.addLine(to: cur)
            case 118: // v
                guard let y = so() else { break loop }
                cur = CGPoint(x: cur.x, y: rel ? cur.y + y : y); p.addLine(to: cur)
            case 99: // c
                guard let x1 = so(), let y1 = so(), let x2 = so(), let y2 = so(), let x = so(), let y = so() else { break loop }
                let a = pt(x1, y1, rel), b2 = pt(x2, y2, rel), e = pt(x, y, rel)
                p.addCurve(to: e, control1: a, control2: b2); cur = e; moiC = b2
            case 115: // s
                guard let x2 = so(), let y2 = so(), let x = so(), let y = so() else { break loop }
                let a = c2.map { CGPoint(x: 2 * cur.x - $0.x, y: 2 * cur.y - $0.y) } ?? cur
                let b2 = pt(x2, y2, rel), e = pt(x, y, rel)
                p.addCurve(to: e, control1: a, control2: b2); cur = e; moiC = b2
            case 113: // q
                guard let x1 = so(), let y1 = so(), let x = so(), let y = so() else { break loop }
                let a = pt(x1, y1, rel), e = pt(x, y, rel)
                p.addQuadCurve(to: e, control: a); cur = e; moiQ = a
            case 116: // t
                guard let x = so(), let y = so() else { break loop }
                let a = q1.map { CGPoint(x: 2 * cur.x - $0.x, y: 2 * cur.y - $0.y) } ?? cur
                let e = pt(x, y, rel)
                p.addQuadCurve(to: e, control: a); cur = e; moiQ = a
            case 97: // a
                guard let rx = so(), let ry = so(), let goc = so(), let lon = co(), let chieu = co(), let x = so(), let y = so() else { break loop }
                let e = pt(x, y, rel)
                DocDuong.cung(p, cur, e, abs(rx), abs(ry), goc * .pi / 180, lon, chieu)
                cur = e
            case 122: // z
                p.closeSubpath(); cur = dau
                lenh = 0
            default:
                break loop
            }
            c2 = moiC; q1 = moiQ
        }
        return p
    }

    /** Cung elip SVG (đổi từ dạng hai đầu mút sang dạng tâm, theo SVG 1.1 phụ lục F.6.5). */
    private static func cung(_ p: CGMutablePath, _ a: CGPoint, _ e: CGPoint, _ rx0: CGFloat, _ ry0: CGFloat, _ phi: CGFloat, _ lon: Bool, _ chieu: Bool) {
        if a == e { return }
        var rx = rx0, ry = ry0
        if rx == 0 || ry == 0 { p.addLine(to: e); return }
        let cs = cos(phi), sn = sin(phi)
        let dx = (a.x - e.x) / 2, dy = (a.y - e.y) / 2
        let x1 = cs * dx + sn * dy, y1 = -sn * dx + cs * dy
        let lam = x1 * x1 / (rx * rx) + y1 * y1 / (ry * ry)
        if lam > 1 { rx *= sqrt(lam); ry *= sqrt(lam) }
        let tu = rx * rx * ry * ry - rx * rx * y1 * y1 - ry * ry * x1 * x1
        let mau = rx * rx * y1 * y1 + ry * ry * x1 * x1
        var hs = mau == 0 ? 0 : sqrt(max(0, tu / mau))
        if lon == chieu { hs = -hs }
        let cx1 = hs * rx * y1 / ry, cy1 = -hs * ry * x1 / rx
        let cx = cs * cx1 - sn * cy1 + (a.x + e.x) / 2
        let cy = sn * cx1 + cs * cy1 + (a.y + e.y) / 2
        let t1 = atan2((y1 - cy1) / ry, (x1 - cx1) / rx)
        var dt = atan2((-y1 - cy1) / ry, (-x1 - cx1) / rx) - t1
        if !chieu && dt > 0 { dt -= 2 * .pi } else if chieu && dt < 0 { dt += 2 * .pi }
        let t = CGAffineTransform(translationX: cx, y: cy).rotated(by: phi).scaledBy(x: rx, y: ry)
        // chiều góc tăng (cờ chieu = 1) ứng với clockwise = false của CGPath
        p.addArc(center: .zero, radius: 1, startAngle: t1, endAngle: t1 + dt, clockwise: dt < 0, transform: t)
    }
}

// Nền của một màn, vẽ sẵn một lần ở luồng phụ, theo gói Design 22/12 (ghepMan, shadeScenery8 của game.html):
// tranh vườn đêm (assets/nen/nen0,2,4,6,8), bầu trời liền màu, đồ trang trí, lối đi, rồi lớp làm dịu để đèn và đàn nổi lên.
import UIKit

struct NenDem {
    let kit: Kit, L: Level, li: Int, cs: CGFloat, ox: CGFloat, oy: CGFloat, size: CGSize
    /** Mép dưới của hàng nút trên và mép trên của hàng nút dưới (điểm). */
    let tren: CGFloat, duoi: CGFloat

    /** Trời: trên, giữa, chân, rìa tối. */
    private static let TROI: [[String]] = [["#19225d", "#232f76", "#28347f", "#03123c"], ["#10285c", "#13356d", "#153b77", "#010f3c"], ["#30184f", "#472064", "#582871", "#1d0730"],
                                           ["#102453", "#153468", "#193e78", "#021038"], ["#291c48", "#442452", "#592d58", "#180a25"]]
    /** nightGrade8: độ tối của trời, bờ, sàn và màu phủ; Khu vườn không cần. */
    private static let TOI: [(troi: CGFloat, bo: CGFloat, san: CGFloat, mau: (Int, Int, Int))?] = [nil, (0.19, 0.72, 0.45, (2, 8, 30)), (0.10, 0.59, 0.34, (14, 5, 30)), (0.08, 0.48, 0.25, (2, 9, 26)), (0.10, 0.55, 0.34, (17, 6, 24))]
    /** Hệ số màu ban đêm của lối đi. */
    private static let DUONG: [[CGFloat]] = [[0.77, 0.74, 0.83], [0.84, 0.755, 0.77], [0.79, 0.68, 0.82], [0.85, 0.86, 0.97], [0.82, 0.75, 0.79]]
    private static let AM: [CGFloat] = [0.87, 0.90, 0.74, 0.78, 0.84]

    static func tranh(_ wt: Int) -> UIImage? { Res.image("nen/nen\(wt).webp") }

    private func ve(_ f: (CGContext) -> Void) -> UIImage {
        let q = UIGraphicsImageRendererFormat(); q.scale = Net.sc; q.opaque = true; q.preferredRange = .standard
        return UIGraphicsImageRenderer(size: size, format: q).image { f($0.cgContext) }
    }
    private func grad(_ c: [CGColor], _ l: [CGFloat]) -> CGGradient { CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: c as CFArray, locations: l)! }

    /** dem: bản hiện trên màn; ngay: bản chưa làm dịu, lộ ra dưới ánh đèn trong lượt ánh sáng. */
    func render() -> (dem: UIImage, ngay: UIImage) {
        let wt = Theme.so(li), z = wt / 2, W = size.width, H = size.height, khung = CGRect(origin: .zero, size: size)
        let canh = ve { canhVuon($0, wt) }
        let v = CGRect(x: -ox / cs, y: -oy / cs, width: W / cs, height: H / cs)
        let tranh = L.lamps.map { BoTri.than($0, li) } + L.swarms.map { CGPoint(x: CGFloat($0.i % L.W) + 0.5, y: CGFloat($0.i / L.W) + 0.5) }
        let d = DuongTG.lop(L: L, li: li, wt: wt, cs: cs, ox: ox, oy: oy, size: size, sc: Net.sc, v: v, avoid: tranh, dem: NenDem.DUONG[z])
        let ngay = ve { _ in canh.draw(in: khung); d.vien?.draw(in: khung); d.mat?.draw(in: khung) }
        let dem = ve { g in
            canh.draw(in: khung)
            if let t = NenDem.TOI[z] { lamDiu(g, t.troi, t.bo, t.san, t.mau) }
            d.vien?.draw(in: khung); d.matDem?.draw(in: khung)
            // tối dần ra mép
            g.saveGState(); g.setBlendMode(.multiply)
            g.drawRadialGradient(grad([UIColor.white.cgColor, UIColor(hex: "#838cb1").cgColor], [0, 1]), startCenter: CGPoint(x: W / 2, y: H * 0.46), startRadius: min(W, H) * 0.46,
                                 endCenter: CGPoint(x: W / 2, y: H * 0.5), endRadius: hypot(W, H) * 0.58, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            g.restoreGState()
            g.drawLinearGradient(grad([UIColor(8, 15, 43, 0x10), UIColor(8, 18, 50, 0x0f), UIColor(5, 13, 44, 0x29)].map { $0.cgColor }, [0, 0.38, 1]), start: .zero, end: CGPoint(x: 0, y: H), options: [])
            ngay.draw(in: khung, blendMode: .screen, alpha: 0.115)
            d.phuToi?.draw(in: khung)
        }
        return (dem, ngay)
    }

    /** Tranh nền, bầu trời, sao, cây cỏ trang trí. */
    private func canhVuon(_ g: CGContext, _ wt: Int) {
        let z = wt / 2, W = size.width, H = size.height, nhaX = CGFloat(L.exit % L.W) + 0.5
        let T = NenDem.TROI[z]
        UIColor(hex: T[3]).setFill(); g.fill(CGRect(origin: .zero, size: size))
        let im = NenDem.tranh(wt)?.cgImage
        // giữ tranh rộng đúng bằng màn; chỉ dải chân trời và dải đất ở giữa co giãn theo chiều cao bàn chơi
        let chan = (oy + cs).rounded(), sky = (W * 208 / 1024).rounded()
        let top = min(chan - sky - 1, max(chan - W * 461 / 1024, tren - 0.10 * W).rounded())
        let foot = min((W * 0.36).rounded(), H - chan - 1), noi = (0.052 * W).rounded()
        if let im = im {
            func dai(_ sy: CGFloat, _ sh: CGFloat, _ y: CGFloat, _ h: CGFloat, nguoc: Bool = false) {
                guard h > 0, let c = im.cropping(to: CGRect(x: 0, y: sy, width: 1024, height: sh)) else { return }
                // UIImage.draw giữ chiều; nới nửa điểm để không hở đường nối
                if nguoc { g.saveGState(); g.translateBy(x: 0, y: y + h); g.scaleBy(x: 1, y: -1); UIImage(cgImage: c).draw(in: CGRect(x: 0, y: 0, width: W, height: h)); g.restoreGState() }
                else { UIImage(cgImage: c).draw(in: CGRect(x: 0, y: y, width: W, height: h + 0.5)) }
            }
            g.saveGState(); g.interpolationQuality = .high
            if nhaX / CGFloat(L.W) > 0.74 { g.translateBy(x: W, y: 0); g.scaleBy(x: -1, y: 1) }
            dai(0, 65, top - noi, noi, nguoc: true)
            dai(0, 208, top, sky)
            dai(208, 253, top + sky, chan - top - sky)
            dai(461, 763, chan, H - chan - foot)
            dai(1224, 312, H - foot, foot)
            g.restoreGState()
        }
        // trời liền một dải từ mép trên, tan vào tranh trước mặt trăng
        let edge = max(0, top - noi) + 1, end = max(edge + 1, top + W * 0.009)
        var cols = [T[0], T[1], T[2], T[3]].map { DuongTG.hx($0) }, loc: [CGFloat] = [0, 0.31, 0.51, 0.86].map { $0 * edge / end }
        for i in 0...12 {
            let t = CGFloat(i) / 12
            cols.append(DuongTG.hx(T[3]).copy(alpha: 1 - t * t * (3 - 2 * t))!); loc.append((edge + t * (end - edge)) / end)
        }
        g.saveGState(); g.clip(to: CGRect(x: 0, y: 0, width: W, height: ceil(end)))
        g.drawLinearGradient(grad(cols, loc), start: .zero, end: CGPoint(x: 0, y: end), options: [])
        g.restoreGState()
        var r = RndW(li + 5)
        for k in 0..<26 {
            let x = r.f() * W, y = r.f() * edge, s = (0.0009 + r.f() * 0.0017) * W
            g.setFillColor(DuongTG.hx("#ecf5ff").copy(alpha: max(0, (0.35 + 0.52 * r.f()) * min(1, (end - y) / (0.08 * W))))!)
            if k % 6 == 0 {
                g.addLines(between: (0..<8).map { i in let a = CGFloat(i) * .pi / 4, q = (i % 2 == 1 ? 0.52 : 2) * s; return CGPoint(x: x + q * cos(a), y: y + q * sin(a)) })
                g.closePath(); g.fillPath()
            } else { g.fillEllipse(in: CGRect(x: x - s, y: y - s, width: 2 * s, height: 2 * s)) }
        }
        trangTri(g, wt, im)
    }

    private func trangTri(_ g: CGContext, _ wt: Int, _ tranh: CGImage?) {
        let tt = TrangTri(L: L, li: li, wt: wt, cs: cs, ox: ox, oy: oy, size: size, dayPt: duoi, tiLe: { kit.ratio($0) })
        let bl = tt.chiem(), lanes = tt.giuaLoi(bl)
        g.saveGState(); g.translateBy(x: ox, y: oy); g.scaleBy(x: cs, y: cs); g.interpolationQuality = .high
        func dan(_ im: UIImage?, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ lat: Bool, _ a: CGFloat, bong: (CGFloat, CGFloat, CGFloat, CGFloat)?) {
            guard let im = im else { return }
            g.saveGState(); g.translateBy(x: x, y: y); if lat { g.scaleBy(x: -1, y: 1) }
            if let b = bong { bongDat(g, b.0, b.1, b.2, b.3) }
            im.veO(g, CGRect(x: -w / 2, y: -h, width: w, height: h), .normal, a)
            g.restoreGState()
        }
        if wt == 2 {
            let ds = tt.bien(lanes, bl)
            if !ds.isEmpty, let at = Res.image("nen/bien.webp")?.cgImage {
                for q in ds { dan(at.cropping(to: TrangTri.CAT_BIEN[q.o]).map { UIImage(cgImage: $0) }, q.x, q.y, q.w, q.h, q.lat, q.o == 1 || q.o == 4 ? 0.65 : q.mep ? 0.79 : 0.86, bong: (-q.h * 0.06, q.w * 0.47, q.h * 0.115, 0.41)) }
            }
        } else {
            let ds = tt.rai(lanes, bl)
            if !ds.isEmpty, let at = Res.image("nen/trangtri.webp")?.cgImage {
                for q in ds {
                    let hang = q.o / 4, o = CGRect(x: 192 * (q.o % 4) + 5, y: 192 * hang + 5, width: 182, height: 182)
                    dan(at.cropping(to: o).map { UIImage(cgImage: $0) }, q.x, q.y, q.w, q.h, q.lat, [0.90, 0.79, 0.89, 0.97][hang] * (q.mep ? 1 : 0.94), bong: (-q.h * 0.085, q.w * 0.42, q.h * 0.105, 0.42))
                }
            }
        }
        for q in wt == 2 ? Array(lanes.prefix(2)) : lanes { dan(Res.image("nen/ink_\(q.id).webp"), q.x, q.y, q.w, q.h, q.lat, 0.89, bong: (-0.03, q.w * 0.46, q.h * 0.11, 0.25)) }
        // bụi cây hai bên nhà: ảnh đã lật sẵn theo hướng bên trái, bên phải thì soi gương
        for q in tt.bo() { dan(Res.image("nen/\(q.anh).webp"), q.x, q.y, q.w, q.h, q.ben < 0, NenDem.AM[wt / 2], bong: nil) }
        g.restoreGState()
    }

    /** groundShade: bóng tiếp đất mềm. */
    private func bongDat(_ g: CGContext, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ a: CGFloat) {
        g.saveGState(); g.translateBy(x: 0, y: y); g.scaleBy(x: rx, y: ry)
        let st: [(CGFloat, CGFloat)] = [(0, 1), (0.28, 0.79), (0.54, 0.38), (0.82, 0.07), (1, 0)]
        g.drawRadialGradient(grad(st.map { UIColor(10, 7, 28).withAlphaComponent($0.1 * a).cgColor }, st.map { $0.0 }), startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 1, options: [])
        g.restoreGState()
    }

    /** shadeScenery8: cảnh tối đi quanh chân trời và phía dưới, thêm một vùng tối tròn sau mỗi đèn. */
    private func lamDiu(_ g: CGContext, _ troi: CGFloat, _ bo: CGFloat, _ san: CGFloat, _ m: (Int, Int, Int)) {
        let W = size.width, chan = oy + cs
        let st: [(CGFloat, CGFloat)] = [(0, 0), (0.37, troi), (0.53, troi * 1.42), (0.63, bo), (0.71, bo * 0.91), (1, san)]
        g.drawLinearGradient(grad(st.map { UIColor(m.0, m.1, m.2).withAlphaComponent($0.1).cgColor }, st.map { $0.0 }), start: CGPoint(x: 0, y: chan - W * 0.54), end: CGPoint(x: 0, y: chan + W * 0.31), options: [.drawsAfterEndLocation])
        let q = grad(["#02071b90", "#02071b00"].map { DuongTG.hx($0) }, [0, 1])
        for l in L.lamps {
            let b = BoTri.than(l, li), p = CGPoint(x: ox + b.x * cs, y: oy + b.y * cs)
            g.drawRadialGradient(q, startCenter: p, startRadius: 0.20 * cs, endCenter: p, endRadius: 0.90 * cs, options: [.drawsBeforeStartLocation])
        }
    }
}

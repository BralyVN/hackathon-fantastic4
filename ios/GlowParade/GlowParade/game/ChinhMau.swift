// Bước chỉnh màu cuối của bàn chơi, theo game/ChinhMau.kt của bản Android (ghepF của web): mỗi chủ đề (10 màn) một bộ g trong bom.json.
import UIKit
import Accelerate

/**
 Android nhân cả cảnh với một ma trận màu: bão hoà sa, tương phản ct quanh 0,28, nhân tm, nâng vùng tối tl·(1−l)·0,5, tối chung toi = 0,90.
 iOS tách làm hai: phần nhân từng kênh (k) nằm trong lớp chinhL phủ cả bàn chơi; phần còn lại (bão hoà, tương phản) nướng vào ảnh nền,
 nên không phải xử lý cả màn hình mỗi khung hình.
 */
struct ChinhMau: Equatable {
    static let TOI: CGFloat = 0.90
    var tm: [CGFloat] = [1, 1, 1], tl: [CGFloat] = [0, 0, 0]
    var sa: CGFloat = 1.06, ct: CGFloat = 1.04, vi: CGFloat = 0.5, vc: [CGFloat] = [0.25, 0.28, 0.5]

    private static let bo: [ChinhMau] = (Res.json("bom.json") as? [[[String: Any]]] ?? []).map { nhom in
        guard let g = nhom.first?["g"] as? [String: Any] else { return ChinhMau() }
        func so(_ k: String, _ d: CGFloat) -> CGFloat { (g[k] as? NSNumber).map { CGFloat($0.doubleValue) } ?? d }
        func v3(_ k: String, _ d: [CGFloat]) -> [CGFloat] { (g[k] as? [NSNumber]).flatMap { $0.count >= 3 ? $0.prefix(3).map { CGFloat($0.doubleValue) } : nil } ?? d }
        return ChinhMau(tm: v3("tm", [1, 1, 1]).map { min(1.28, max(0.84, 1 + ($0 - 1) * 1.9)) }, tl: v3("tl", [0, 0, 0]).map { $0 * 1.7 },
                        sa: so("sa", 1.06), ct: so("ct", 1.04), vi: so("vi", 0.5), vc: v3("vc", [0.25, 0.28, 0.5]))
    }
    static func man(_ li: Int) -> ChinhMau { let w = (li / 10) % 10; return w < bo.count ? bo[w] : ChinhMau() }

    /** Phần nhân của lớp chinhL (không quá 1). */
    var k: [CGFloat] { tm.map { min(1, ChinhMau.TOI * $0) } }

    /** Phần còn lại của ma trận, nướng vào ảnh nền. */
    func nuong(_ im: UIImage) -> UIImage {
        guard let cg = im.cgImage, let sp = CGColorSpace(name: CGColorSpace.sRGB) else { return im }
        let W = cg.width, H = cg.height
        guard let c = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0, space: sp, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue), let d = c.data else { return im }
        c.setBlendMode(.copy); c.draw(cg, in: CGRect(x: 0, y: 0, width: W, height: H))
        let w: [CGFloat] = [0.3, 0.59, 0.11], chia: CGFloat = 1024, kk = k
        var m = [Int16](repeating: 0, count: 16), cong = [Int32](repeating: 0, count: 4)
        for i in 0..<3 {
            let q = ChinhMau.TOI / kk[i]
            for j in 0..<3 {
                let S = (1 - sa) * w[j] + (i == j ? sa : 0)
                m[j * 4 + i] = Int16((q * (tm[i] * ct * S - 0.5 * tl[i] * w[j]) * chia).rounded())
            }
            cong[i] = Int32((q * (tm[i] * 0.28 * (1 - ct) + 0.5 * tl[i]) * 255 * chia).rounded()) + Int32(chia / 2)
        }
        m[15] = Int16(chia)
        var b = vImage_Buffer(data: d, height: vImagePixelCount(H), width: vImagePixelCount(W), rowBytes: c.bytesPerRow)
        guard vImageMatrixMultiply_ARGB8888(&b, &b, m, Int32(chia), nil, cong, vImage_Flags(kvImageNoFlags)) == kvImageNoError, let r = c.makeImage() else { return im }
        return UIImage(cgImage: r, scale: im.scale, orientation: .up)
    }
}

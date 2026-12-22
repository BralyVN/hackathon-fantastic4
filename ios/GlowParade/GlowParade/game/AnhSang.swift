import UIKit
import Metal
import MetalKit

/** Lượt ánh sáng của bản web (lightPass, demos/ban-app-21-12/game.html).
 *  Mỗi khung vẽ một ảnh ánh sáng nhỏ (14 điểm ảnh một ô) bằng CoreGraphics, cộng sáng các nguồn: trăng xuyên lá, vết sáng chân đàn,
 *  quầng đàn, hoa, đèn đang bật, cửa nhà, gợn, vòng nắng lúc thắng. Rồi GPU ghép lên nền đêm hai bước như web:
 *  (1) nhanL nhân nền với (trắng phủ 80% ánh sáng): chỗ được chiếu ngả hẳn sang màu đèn;
 *  (2) ngayL lấy ảnh vườn ban ngày nhân 74% ánh sáng, phủ kiểu "screen": lối đi và cỏ dưới đèn sáng lên đúng màu thật.
 *  Chỉ cộng sáng thôi thì lối đi màu nhạt sẽ bị trắng loá, nên phải đủ hai bước. */
final class AnhSang {
    static let Q: CGFloat = 14
    let nhanL = CAMetalLayer(), ngayL = CAMetalLayer()
    private let dev: MTLDevice, q: MTLCommandQueue
    private var psN: MTLRenderPipelineState?, psD: MTLRenderPipelineState?
    private var lb: [MTLTexture] = [], vi = 0
    private var ngay: MTLTexture?
    private let cho = DispatchSemaphore(value: 3)
    private var g: CGContext?
    private var w = 0, h = 0
    private(set) var ok = false
    private let sp = CGColorSpaceCreateDeviceRGB()

    init?() {
        guard let dev = MTLCreateSystemDefaultDevice(), let q = dev.makeCommandQueue() else { return nil }
        self.dev = dev; self.q = q
        for (l, f, z) in [(nhanL, "multiplyBlendMode", CGFloat(-1.55)), (ngayL, "screenBlendMode", -1.5)] {
            l.device = dev; l.pixelFormat = .bgra8Unorm; l.isOpaque = true; l.framebufferOnly = true; l.maximumDrawableCount = 3
            l.compositingFilter = f; l.zPosition = z; l.isHidden = true
        }
        dev.makeLibrary(source: AS_MSL, options: nil) { [weak self] lib, err in
            guard let self = self else { return }
            guard let lib = lib else { ghiLoi("AnhSang: \(err?.localizedDescription ?? "?")"); return }
            // Dựng đường vẽ ở luồng khác: gọi dựng ngay trong hàm báo xong của trình dịch thì lần đầu cài (chưa có bộ đệm shader)
            // Metal phải chờ chính hàng đợi đang chạy, app văng (EXC_BREAKPOINT trong MTLCompiler).
            DispatchQueue.global(qos: .userInitiated).async {
            func ps(_ f: String) -> MTLRenderPipelineState? {
                let d = MTLRenderPipelineDescriptor()
                d.vertexFunction = lib.makeFunction(name: "asV"); d.fragmentFunction = lib.makeFunction(name: f)
                d.colorAttachments[0].pixelFormat = .bgra8Unorm
                return try? self.dev.makeRenderPipelineState(descriptor: d)
            }
            let a = ps("nhanF"), b = ps("ngayF")
            DispatchQueue.main.async { self.psN = a; self.psD = b; self.ok = a != nil && b != nil }
            }
        }
    }

    /** Ảnh vườn ban ngày thành ảnh GPU (gọi được ở luồng nền). */
    func taoNgay(_ im: UIImage?) -> MTLTexture? {
        guard let cg = im?.cgImage else { return nil }
        return try? MTKTextureLoader(device: dev).newTexture(cgImage: cg, options: [.SRGB: false, .textureUsage: NSNumber(value: MTLTextureUsage.shaderRead.rawValue), .textureStorageMode: NSNumber(value: MTLStorageMode.private.rawValue)])
    }
    func datNgay(_ t: MTLTexture?) { ngay = t }

    // ---------- vẽ nguồn sáng (g đang ở hệ ô, y hướng xuống như web) ----------
    /** Quầng tròn tâm (x, y) bán kính R: các mốc (vị trí, độ đậm) nhân với a, màu c (0–255). */
    func toa(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ R: CGFloat, _ c: (CGFloat, CGFloat, CGFloat), _ st: [(CGFloat, CGFloat)], _ a: CGFloat, r0: CGFloat = 0) {
        if a <= 0.004 || R <= r0 { return }
        var comp: [CGFloat] = []; comp.reserveCapacity(st.count * 4)
        var loc: [CGFloat] = []; loc.reserveCapacity(st.count)
        for (p, v) in st { comp += [c.0 / 255, c.1 / 255, c.2 / 255, min(1, v * a)]; loc.append(p) }
        guard let gr = CGGradient(colorSpace: sp, colorComponents: comp, locations: loc, count: st.count) else { return }
        g.drawRadialGradient(gr, startCenter: CGPoint(x: x, y: y), startRadius: r0, endCenter: CGPoint(x: x, y: y), endRadius: R, options: [])
    }
    /** Như toa nhưng mỗi mốc có màu riêng (vòng nắng lúc thắng). */
    func toaMau(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ R: CGFloat, _ st: [(CGFloat, (CGFloat, CGFloat, CGFloat, CGFloat))]) {
        var comp: [CGFloat] = [], loc: [CGFloat] = []
        for (p, c) in st { comp += [c.0 / 255, c.1 / 255, c.2 / 255, c.3]; loc.append(p) }
        guard let gr = CGGradient(colorSpace: sp, colorComponents: comp, locations: loc, count: st.count) else { return }
        g.drawRadialGradient(gr, startCenter: CGPoint(x: x, y: y), startRadius: 0, endCenter: CGPoint(x: x, y: y), endRadius: R, options: [])
    }

    /** 17 vệt trăng xuyên qua tán lá (fxLeaf của web), trải khắp màn, lắc nhẹ. */
    private static let LA: [(x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat, p: CGFloat)] = (0..<17).map { i in
        let f = CGFloat(i)
        return ((f * 0.618 + 0.07).truncatingRemainder(dividingBy: 1), (f * 0.2763 + 0.11).truncatingRemainder(dividingBy: 1),
                1.0 + CGFloat(i * 7 % 5) * 0.28, 0.55 + CGFloat(i * 3 % 4) * 0.17, f * 2.1)
    }
    private static let TRANG: [(CGFloat, CGFloat)] = [(0, 1), (0.5, 0.6), (0.8, 0.18), (1, 0)]

    /** Vẽ ảnh ánh sáng của khung này rồi ghép lên nền.
     *  size: cỡ bàn chơi (điểm), tiLe: số điểm ảnh một điểm của ảnh nền, (cs, ox, oy): bố cục, t: giờ chạy;
     *  veBan vẽ các nguồn sáng của bàn chơi, g đã dời về hệ ô của mê cung. */
    func ve(_ size: CGSize, _ tiLe: CGFloat, _ cs: CGFloat, _ ox: CGFloat, _ oy: CGFloat, _ t: CGFloat, _ veBan: (CGContext) -> Void) {
        guard ok, size.width > 10, cs > 1, let psN = psN, let psD = psD else { return }
        let Q = AnhSang.Q
        let fw = size.width / cs * Q, fh = size.height / cs * Q
        let W = Int(ceil(fw)), H = Int(ceil(fh))
        if W != w || H != h || g == nil {
            w = W; h = H
            g = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W * 4, space: sp, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            lb = (0..<3).compactMap { _ in
                let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: W, height: H, mipmapped: false)
                d.usage = .shaderRead; d.storageMode = .shared
                return dev.makeTexture(descriptor: d)
            }
        }
        guard let g = g, let data = g.data, lb.count == 3 else { return }
        g.saveGState()
        g.clear(CGRect(x: 0, y: 0, width: W, height: H))
        g.translateBy(x: 0, y: CGFloat(H)); g.scaleBy(x: Q, y: -Q)   // hệ ô, y hướng xuống
        g.setBlendMode(.plusLighter)
        g.interpolationQuality = .low
        // trăng xuyên lá: theo màn hình, không theo mê cung
        let cw = size.width / cs, ch = size.height / cs
        for l in AnhSang.LA {
            let s = sin(t * 0.42 + l.p), a = 0.17 + 0.10 * sin(t * 0.63 + l.p * 1.7)
            g.saveGState()
            g.translateBy(x: l.x * cw + s * 0.16, y: l.y * ch + s * 0.07)
            g.concatenate(CGAffineTransform(a: 0.92, b: 0.38, c: -0.38, d: 0.92, tx: 0, ty: 0))
            g.scaleBy(x: l.w, y: l.h)
            toa(g, 0, 0, 1, (120, 158, 255), AnhSang.TRANG, a)
            g.restoreGState()
        }
        g.translateBy(x: ox / cs, y: oy / cs)
        veBan(g)
        g.restoreGState()

        cho.wait()
        vi = (vi + 1) % 3
        let tex = lb[vi]
        tex.replace(region: MTLRegionMake2D(0, 0, W, H), mipmapLevel: 0, withBytes: data, bytesPerRow: g.bytesPerRow)
        guard let cb = q.makeCommandBuffer() else { cho.signal(); return }
        var u = SIMD4<Float>(Float(fw / CGFloat(W)), Float(fh / CGFloat(H)), 0, 0)
        let dn = CGSize(width: size.width.rounded(), height: size.height.rounded())
        let dd = CGSize(width: (size.width * tiLe).rounded(), height: (size.height * tiLe).rounded())
        if nhanL.drawableSize != dn { nhanL.drawableSize = dn }
        if ngayL.drawableSize != dd { ngayL.drawableSize = dd }
        var ds: [MTLDrawable] = []
        func pass(_ l: CAMetalLayer, _ ps: MTLRenderPipelineState, _ day: MTLTexture?) {
            guard let d = l.nextDrawable() else { return }
            let rp = MTLRenderPassDescriptor()
            rp.colorAttachments[0].texture = d.texture; rp.colorAttachments[0].loadAction = .dontCare; rp.colorAttachments[0].storeAction = .store
            guard let e = cb.makeRenderCommandEncoder(descriptor: rp) else { return }
            e.setRenderPipelineState(ps)
            e.setFragmentTexture(tex, index: 0)
            if let day = day { e.setFragmentTexture(day, index: 1) }
            e.setFragmentBytes(&u, length: MemoryLayout<SIMD4<Float>>.size, index: 0)
            e.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            e.endEncoding()
            ds.append(d)
        }
        pass(nhanL, psN, nil)
        if let day = ngay { pass(ngayL, psD, day) }
        for d in ds { cb.present(d) }
        let sem = cho
        cb.addCompletedHandler { _ in sem.signal() }
        cb.commit()
        let anNgay = ngay == nil
        if nhanL.isHidden || ngayL.isHidden != anNgay {
            CATransaction.begin(); CATransaction.setDisableActions(true)
            nhanL.isHidden = false; ngayL.isHidden = anNgay
            CATransaction.commit()
        }
    }

    /** Ẩn cả hai lớp (khi chưa có bàn chơi). */
    func an() {
        CATransaction.begin(); CATransaction.setDisableActions(true)
        nhanL.isHidden = true; ngayL.isHidden = true
        CATransaction.commit()
    }
}

/** Hai chương trình vẽ: nhanF (bước nhân) và ngayF (ảnh ban ngày nhân ánh sáng). Một tam giác phủ cả màn. */
private let AS_MSL = #"""
#include <metal_stdlib>
using namespace metal;
struct VO { float4 p [[position]]; float2 uv; };
vertex VO asV(uint v [[vertex_id]]) {
  float2 q = float2((v << 1) & 2, v & 2);
  VO o; o.p = float4(q.x * 2 - 1, q.y * 2 - 1, 0, 1); o.uv = float2(q.x, 1 - q.y); return o;
}
constexpr sampler S(filter::linear, address::clamp_to_edge);
fragment half4 nhanF(VO i [[stage_in]], texture2d<half> lb [[texture(0)]], constant float4 &u [[buffer(0)]]) {
  half4 l = lb.sample(S, i.uv * u.xy);
  return half4(1.0h - 0.8h * l.a + 0.8h * l.rgb, 1.0h);
}
fragment half4 ngayF(VO i [[stage_in]], texture2d<half> lb [[texture(0)]], texture2d<half> d [[texture(1)]], constant float4 &u [[buffer(0)]]) {
  half4 l = lb.sample(S, i.uv * u.xy);
  return half4(d.sample(S, i.uv).rgb * 0.74h * l.rgb, 1.0h);
}
"""#

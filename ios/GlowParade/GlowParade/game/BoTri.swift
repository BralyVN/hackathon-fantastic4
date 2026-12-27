// Chỗ đứng của đèn, đồng hồ đếm lượt, công thức màu và đồ trang trí trên bàn chơi, theo gói Design 22/12
// (layoutVerge, timerPlate8, recipeAnchor, placeLaneProps27, gardenScatterPlan, beachPlan, borderPlan31 của game.html).
// Toạ độ tính bằng ô; cùng một màn luôn ra cùng một cách xếp.
import UIKit

enum BoTri {
    /** Đèn cao bao nhiêu ô: một cỡ cho mọi đèn ở mọi màn (CD của bản Home 6). */
    static func cao(_ l: Lamp, _ li: Int) -> CGFloat { CGFloat(CAO) }
    private static let CAO = 1.05
    static func chan(_ l: Lamp) -> CGPoint { CGPoint(x: l.chanX, y: l.chanY) }
    static func than(_ l: Lamp, _ li: Int) -> CGPoint { CGPoint(x: CGFloat(l.chanX), y: CGFloat(l.chanY) - cao(l, li) * 0.502) }

    // ---------- chỗ đứng của đèn ----------
    private struct Cho { let id: Int; var x, y, mid: Double; var side: Int; let cost: Double }
    /** Mỗi đèn có vài chỗ đứng được (sau lưng ô đậu hoặc bên cạnh); chọn bộ ít che cửa, lối đi, đàn và đèn khác nhất. */
    static func dat(_ L: Level, _ li: Int) {
        let W = L.W, H = L.H, hx = Double(L.exit % W) + 0.5
        func chanO(_ x: Int, _ y: Int) -> Bool { x < 0 || y < 0 || x >= W || y >= H || L.wall[y * W + x] }
        var sets: [[Cho]] = []
        for (id, l) in L.lamps.enumerated() {
            let u = l.i % W, v = l.i / W, X = Double(u) + 0.5, Y = Double(v) + 0.5
            var o: [Cho] = []
            func them(_ side: Int, _ off0: Double, _ c0: Double) {
                var off = off0, cost = c0
                let nut = L.nut[l.i]
                if side == 0 && v == 1 && abs(X - hx) == 1 { off *= l.han > 0 ? 2.15 : 2 }
                if side != 0 && li == 86 && u == 5 && v == 7 { off = -0.22 }
                if side != 0 && li == 21 && u == 1 && v == 2 { off = 0.81 }
                let x = X + (side != 0 ? Double(side) * (l.han > 0 ? 1 : nut ? 0.78 : 0.645) : off)
                let y = Y + (side != 0 ? off : nut ? -0.46 : -0.39), mid = y - 0.572
                if y < 1.82 && abs(x - hx) < 1.42 { cost += 80 * (1.47 - abs(x - hx)) }
                if y < 1.96 && abs(x - hx) < 1.78 { cost += 3 }
                if side != 0 {
                    if !chanO(u + side, v - 1) { cost += max(0, 0.68 - off) * 9 }
                    if !chanO(u + side, v + 1) { cost += max(0, off - 0.4) * 8 }
                    if chanO(u + side * 2, v) { cost -= 0.5 }
                    if x < 0.86 || x > Double(W) - 0.86 { cost += 0.24 }
                } else if !chanO(u, v - 2) { cost += 1.35 }
                for j in 0..<L.N where L.web[j] || L.cong[j] || L.flo[j] != 0 || L.vong.contains(j) {
                    let dx = x - (Double(j % W) + 0.5), dy = mid - (Double(j / W) + 0.5)
                    cost += max(0, 1 - hypot(dx / 0.94, dy / 1.15)) * 30
                }
                for w in L.swarms {
                    let dx = x - (Double(w.i % W) + 0.5), dy = mid - (Double(w.i / W) + 0.5)
                    cost += max(0, 1 - hypot(dx / 1.03, dy / 1.17)) * 35
                }
                o.append(Cho(id: id, x: x, y: y, mid: mid, side: side, cost: cost))
            }
            if chanO(u, v - 1) {
                them(0, 0, 0)
                for k in [1, -1] where !chanO(u + k, v) { them(0, Double(k) * 0.28, 3.2) }
            }
            for side in [-1, 1] where chanO(u + side, v) {
                let bias = side == (l.hy != 0 ? 0 : l.hx) ? 0.04 : 0.16
                them(side, 0.36, bias + 1)
                them(side, 0.12, bias + 3.8)
                if !chanO(u, v + 1) && chanO(u + side, v + 1) { them(side, 0.64, bias + 2.95) }
                if !chanO(u, v - 1) && chanO(u + side, v - 1) { them(side, -0.18, bias + 5.15) }
            }
            if o.isEmpty { o.append(Cho(id: id, x: X, y: Y - 0.39, mid: Y - 0.96, side: 0, cost: 0)) }
            sets.append(o.enumerated().sorted { $0.element.cost != $1.element.cost ? $0.element.cost < $1.element.cost : $0.offset < $1.offset }.map { $0.element })
        }
        func dung(_ a: Cho, _ b: Cho) -> Double {
            let dx = abs(a.x - b.x), dy = abs(a.y - b.y)
            if dx >= 1.36 || dy >= 1.46 { return 0 }
            let e = max(dx / 0.81, dy / 1.15)
            return (e < 1 ? 45 + 120 * (1 - e) : 0) + max(0, 1.13 - hypot(dx, dy)) * 7
        }
        var neo = [Cho?](repeating: nil, count: sets.count)
        func gia(_ a: Cho, _ khac: Int = -1) -> Double {
            var s = a.cost
            for b in neo { if let b = b, b.id != a.id, b.id != khac { s += dung(a, b) } }
            return s
        }
        for ds in sets.enumerated().sorted(by: { $0.element.count != $1.element.count ? $0.element.count < $1.element.count : $0.offset < $1.offset }).map({ $0.element }) {
            var best = ds[0], g = gia(best)
            for q in ds.dropFirst() { let h = gia(q); if h < g { best = q; g = h } }
            neo[best.id] = best
        }
        for _ in 0..<3 { for i in sets.indices { for j in sets.indices where j > i {
            let a = L.lamps[i].i, b = L.lamps[j].i
            if abs(a % W - b % W) > 2 || abs(a - b) > 3 * W { continue }
            var low = Double.infinity, ca = neo[i]!, cb = neo[j]!
            for p in sets[i] { let gp = gia(p, j); for q in sets[j] { let s = gp + gia(q, i) + dung(p, q); if s < low { low = s; ca = p; cb = q } } }
            neo[i] = ca; neo[j] = cb
        } } }
        var cho = neo.map { $0! }
        choNhan(L, &cho)
        datChan(L, &cho)
        for a in cho { let l = L.lamps[a.id]; l.phia = a.side; l.chanX = a.x; l.chanY = a.y }
        for a in cho where L.lamps[a.id].nen { L.lamps[a.id].cho = choNen(L, cho, a.id) }   // nến theo cột đèn, không bao giờ ngược lại
    }

    /** layoutLabels8: đèn nào có ô công thức hay đồng hồ thì chừa sẵn chỗ phía trên, kể cả lúc ô chưa hiện. */
    private static func choNhan(_ L: Level, _ cho: inout [Cho]) {
        let W = L.W, hx = Double(L.exit % W) + 0.5
        let pha = Set(L.flo.filter { (1...3).contains($0) }.map { Engine.MIX[$0]![2] })
        func loi(_ i: Int) -> Bool { i >= 0 && i < L.N && !L.wall[i] }
        for (id, l) in L.lamps.enumerated() {
            l.coCT = false
            if l.han > 0 || !pha.contains(l.c) { continue }
            l.coCT = true
            let a = cho[id], X = Double(l.i % W) + 0.5, Y = Double(l.i / W) + 0.5
            if a.side != 0 {
                // hai đèn chung một dải đất hẹp dưới ngã tư: đèn trên sang dải đối diện nếu còn trống
                if loi(l.i + a.side - W) && !loi(l.i - a.side) && !loi(l.i - a.side + W)
                    && cho.contains(where: { $0.side == a.side && L.lamps[$0.id].i == l.i + 2 * W })
                    && !cho.contains(where: { abs($0.x - X + Double(a.side)) < 0.9 && abs($0.y - Y) < 2 }) { cho[id].side = -a.side }
            } else if !loi(l.i - 2 * W) && a.y < 1.8 && abs(a.x - hx) < 1.71 {
                cho[id].x = hx + (a.x > hx ? 1 : a.x < hx ? -1 : 0) * 1.71
            }
        }
    }
    /** Phần đá chân đèn nhô về phía lối đi (ô), đo riêng từng kiểu đèn: đèn bên trái lối, đèn bên phải lối. */
    private static let MEP: [[Double]] = [[0.193, 0.210, 0.195, 0.193, 0.193, 0.195], [0.191, 0.175, 0.192, 0.193, 0.193, 0.192]]
    /** alignLampFeet8: chân đá của mọi đèn đặt sát mép đường. */
    private static func datChan(_ L: Level, _ cho: inout [Cho]) {
        let W = L.W
        func tuong(_ i: Int) -> Bool { i >= 0 && i < L.N && L.wall[i] }
        for k in cho.indices {
            var a = cho[k]
            let l = L.lamps[a.id], dir = a.side, hang = Double(l.i / W)
            l.khungX = nil
            if dir == 0 { a.y = hang + 0.11 }
            else {
                let X = Double(l.i % W) + 0.5, Y = hang + 0.5, o = l.i + dir, d = Double(dir), nhan = l.han > 0 || l.coCT
                a.y = min(a.y, Y + (tuong(l.i + W) ? 0.16 : 0.45))
                if nhan && tuong(l.i - W) && tuong(o - W) { a.y = min(a.y, Y + 0.18) }
                let ngan = nhan && !tuong(o - W), dao = ngan && !tuong(o + W)
                if ngan { a.y = Y + (dao ? 0.38 : 0.49) }
                let hep = l.nen && o % W > 0 && o % W < W - 1 && !tuong(o + dir)
                l.khungX = X + d * (ngan ? (dao ? 0.55453 : 0.57112) : hep ? 0.62 : 0.64)
                a.x = X + d * (0.39 + 0.0045 + MEP[dir > 0 ? 1 : 0][l.c])
            }
            a.mid = a.y - 0.502 * CAO
            cho[k] = a
        }
    }
    /** placeCandle8: chỗ cây nến (tính một lần theo ô), quai quay ra ngoài, không lấn lối đi. */
    private static func choNen(_ L: Level, _ cho: [Cho], _ id: Int) -> ChoNen {
        let a0 = cho[id], x = a0.x, y = a0.y, side = a0.side, W = L.W, sc = ChoNen.CO, c = L.lamps[id].c, i0 = L.lamps[id].i
        let giua = y - 0.30 * sc
        var ds: [(cost: Double, n: ChoNen)] = []
        func tuong(_ i: Int) -> Bool { i >= 0 && i < L.N && L.wall[i] }
        func moi(_ a: Double, _ b: Double, _ dir: Int, _ c0: Double, goc: Bool = false) {
            var cost = c0
            let nw = 0.265 * sc, nh = 0.324 * sc, mid = b - 0.024 * sc
            for i in 0..<L.N where !L.wall[i] {
                let ux = Double(i % W) + 0.5, row = i / W
                if goc && i == i0 {   // góc bo tròn: thử riêng chân cốc và quai với mép đường
                    let dx = (a - ux) * Double(dir) - 0.014, dy = Double(row) + 0.486 - mid - nh
                    if dx <= nw || dy <= 0 || min(hypot(dx - 0.15, dy), hypot(dx - nw, dy + 0.08)) < 0.418 + 0.05 + 0.018 { return }
                    continue
                }
                let tren = side == 0 && row == i0 / W
                let de = min(0.535 + nw - abs(a - ux), (tren ? 0.5 : 0.535) + nh - abs(mid - Double(row) - 0.5))
                if de > 1e-8 { cost += 100 + de * 100 }
            }
            if b < 1.35 && abs(a - Double(L.exit % W) - 0.5) < 1.45 { cost += 50 }
            for o in cho where o.id != id && abs(a - o.x) < 0.72 && abs(b - o.mid) < 0.96 { cost += 50 }
            ds.append((cost, ChoNen(a: CGFloat(a), b: CGFloat(b), dir: dir, nuaRong: CGFloat(nw), nuaCao: CGFloat(nh), mid: CGFloat(mid), day: CGFloat(y), thang: side == 0 && !goc)))
        }
        let dau = side != 0 ? side : 1
        for dir in [dau, -dau] {
            let bias: Double = side != 0 && dir != side ? 4 : 0, d = Double(dir)
            let dx = (dir < 0 ? [0.413, 0.397, 0.414, 0.416, 0.416, 0.413] : [0.415, 0.433, 0.416, 0.416, 0.416, 0.413])[c] + 0.094
            if side == 0 && tuong(i0 - W) && tuong(i0 + dir) { moi(x + d * dx, giua, dir, 0, goc: true) }
            let voi = side != 0 ? dx : [0.565, 0.505, 0.535, 0.53, 0.54, 0.555][c], cy = side != 0 ? giua : giua - 0.115
            moi(x + d * voi, cy, dir, bias + 2)
            moi(x + d * (voi - 0.025), cy, dir, bias + 3)
        }
        var tot = ds[0]
        for q in ds.dropFirst() where q.cost < tot.cost { tot = q }
        return tot.n
    }

    // ---------- đồng hồ đếm lượt ----------
    /** Tâm và cỡ viên đồng hồ (ô): luôn trên đỉnh đèn, rộng bằng ô công thức (timerPlate8). */
    static func dongHo(_ l: Lamp, _ li: Int, _ cs: CGFloat) -> CGRect {
        let nap = dinhNap(l, li), w = 4.17 * NUA_CT, h = w * 0.58, b = nap.y - kheNhan(cs) - h / 2 - 0.03 * w
        return CGRect(x: nap.x - w / 2, y: b - h / 2, width: w, height: h)
    }
    /** clearLabels8: đẩy hình con đàn vòng quanh cây nến, đồng hồ và ô công thức khi nó lượn qua. hienCT: ô công thức của đèn này có đang hiện không. */
    static func tranhNhan(_ L: Level, _ li: Int, _ cs: CGFloat, _ x0: CGFloat, _ y0: CGFloat, _ z: CGFloat, hienCT: (Lamp) -> Bool) -> CGPoint {
        var x = x0, y = y0
        if L.coNen { for l in L.lamps {
            guard let t = l.cho else { continue }
            // nến đứng thẳng hàng trên lối ngang: vòng quanh cả cặp đèn và nến
            let vx = CGFloat(l.chanX)
            let trai = t.thang ? min(vx - 0.31, t.a - t.nuaRong) : t.a - t.nuaRong, phai = t.thang ? max(vx + 0.31, t.a + t.nuaRong) : t.a + t.nuaRong
            let tren = t.thang ? t.day - 0.98 : t.mid - t.nuaCao
            let dx = x - max(trai, min(phai, x)), dy = y - max(tren, min(t.day, y)), d = hypot(dx, dy), lim = 0.03 + 0.626 * z
            if d >= lim + 0.08 { continue }
            let push = d < lim - 0.08 ? lim - d : pow(lim + 0.08 - d, 2) / 0.32
            if d < 0.001 { y = y < (tren + t.day) / 2 ? tren - lim : t.day + lim } else { x += dx * push / d; y += dy * push / d }
        } }
        for l in L.lamps where l.han > 0 || l.coCT {
            if l.han == 0 && !hienCT(l) { continue }
            let r: CGRect
            if l.han > 0 { r = dongHo(l, li, cs) } else { let q = congThuc(l, li, cs: cs); r = CGRect(x: q.x - 2.085 * q.h, y: q.y - 1.14 * q.h, width: 4.17 * q.h, height: 2.28 * q.h) }
            let end = (r.width - r.height) / 2
            let dx = x - r.midX - max(-end, min(end, x - r.midX)), dy = y - r.midY, d = hypot(dx, dy)
            let lim = r.height * 0.55 + 0.626 * z + 0.025
            if d >= lim + 0.08 { continue }
            let push = d < lim - 0.08 ? lim - d : pow(lim + 0.08 - d, 2) / 0.32
            if d < 0.001 { y += push } else { x += dx * push / d; y += dy * push / d }
        }
        return CGPoint(x: x, y: y)
    }

    // ---------- công thức màu trên đỉnh đèn ----------
    /** Nửa chiều cao ô công thức: một cỡ cho mọi màn. */
    private static let NUA_CT: CGFloat = 0.18
    /** Khe giữa nắp đèn và nhãn phía trên. */
    private static func kheNhan(_ cs: CGFloat) -> CGFloat { min(0.064, max(0.045, 1.85 / cs)) }
    /** Đỉnh nắp đèn. */
    static func dinhNap(_ l: Lamp, _ li: Int) -> CGPoint { CGPoint(x: CGFloat(l.chanX), y: CGFloat(l.chanY) - 222.5 * cao(l, li) / 252) }
    /** recipeAnchor: ô công thức (tâm x, y và nửa chiều cao) luôn nằm ngay trên nắp đèn. */
    static func congThuc(_ l: Lamp, _ li: Int, cs: CGFloat) -> (x: CGFloat, y: CGFloat, h: CGFloat) {
        let nap = dinhNap(l, li)
        return (nap.x, nap.y - kheNhan(cs) - 1.14 * NUA_CT, NUA_CT)
    }
}

/** Chỗ cây nến (ô): a, b tâm; dir hướng quai; day chân cột đèn; thang: đứng trên lối ngang, không ở góc. */
struct ChoNen {
    static let CO = 0.92
    let a, b: CGFloat, dir: Int, nuaRong, nuaCao, mid, day: CGFloat, thang: Bool
}

/** Đồ trang trí tĩnh của một màn. vung: khung nhìn tính bằng ô, dayO: mép trên hàng nút dưới (ô). */
struct TrangTri {
    let L: Level, li: Int, wt: Int, cs: CGFloat, ox: CGFloat, oy: CGFloat, size: CGSize, dayPt: CGFloat
    let tiLe: (String) -> CGFloat
    private var nhaX: CGFloat { CGFloat(L.exit % L.W) + 0.5 }
    private var lat: Bool { nhaX / CGFloat(L.W) > 0.74 }
    private var x0: CGFloat { -ox / cs }
    private var x1: CGFloat { (size.width - ox) / cs }
    private func tam(_ i: Int) -> CGPoint { CGPoint(x: CGFloat(i % L.W) + 0.5, y: CGFloat(i / L.W) + 0.5) }

    struct Hop { let a, b, c, d: CGFloat }   // trái, trên, phải, dưới
    struct Muc { let id: String; let x, y, h, w, cx, cy: CGFloat; let lat: Bool }
    struct Cum { let o: Int; let x, y, w, h, cy: CGFloat; let lat, mep: Bool }

    /** Chỗ đã có vật của luật chơi: không đặt trang trí lên. */
    func chiem() -> [Hop] {
        var o: [Hop] = []
        func giu(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) { o.append(Hop(a: x - w, b: y - h, c: x + w, d: y + h)) }
        var pha = Set<Int>()
        for i in 0..<L.N {
            let p = tam(i)
            if (1...3).contains(L.flo[i]) { pha.insert(Engine.MIX[L.flo[i]]![2]) }
            if L.cong[i] { giu(p.x, p.y - 0.22, 0.79, 1.04) }
            if L.flo[i] != 0 || L.web[i] || L.nut[i] || L.vong.contains(i) { giu(p.x, p.y, 0.65, 0.69) }
        }
        for s in L.swarms { let p = tam(s.i); giu(p.x, p.y, 0.65, 0.71) }
        for l in L.lamps {
            let c = BoTri.chan(l)
            giu(c.x, c.y - 0.59, 0.54, 0.81)
            if l.han > 0 { let t = BoTri.dongHo(l, li, cs); giu(t.midX, t.midY, t.width * 0.53 + 0.12, t.height * 0.56 + 0.12) }
            else if let n = l.cho { giu(n.a, n.b, 0.33, 0.46) }
            if pha.contains(l.c) {
                let r = BoTri.congThuc(l, li, cs: cs)
                giu(r.x, r.y, max(0.28, 2.09 * r.h) + 0.13, max(0.28, 1.15 * r.h) + 0.13)
            }
        }
        return o
    }

    /** placeLaneProps27: cây vẽ nét trên ô đất kẹp giữa hai lối đi. */
    func giuaLoi(_ bl: [Hop]) -> [Muc] {
        var r = RndW(3127 + li * 157)
        let zone = wt / 2
        let parts: [String] = [["c1_4", "c1_6", "c1_3", "c1_0"], ["world2_1", "world2_2"], ["world4_0", "world4_1", "world4_2"], ["world6_0", "world6_2", "world6_1"], ["world8_1", "world8_2"]][zone]
        func loi(_ x0: Int, _ y0: Int, _ dx: Int, _ dy: Int) -> Bool {
            var x = x0 + dx, y = y0 + dy
            while x > 0 && x < L.W - 1 && y > 0 && y < L.H - 1 { if !L.wall[y * L.W + x] { return true }; x += dx; y += dy }
            return false
        }
        struct Cho { let x, y, r, rank: CGFloat }
        var spots: [Cho] = []
        if L.H > 3 && L.W > 2 { for y in 2..<(L.H - 1) { for x in 1..<(L.W - 1) where L.wall[y * L.W + x] {
            let ngang = loi(x, y, -1, 0) && loi(x, y, 1, 0), doc = loi(x, y, 0, -1) && loi(x, y, 0, 1)
            if !ngang && !doc { continue }
            let X = CGFloat(x) + 0.5, Y = CGFloat(y) + 0.5
            guard let q = [CGFloat(0.39), 0.325, 0.27].first(where: { q in bl.allSatisfy { X + q <= $0.a || X - q >= $0.c || Y + q <= $0.b || Y - q >= $0.d } }) else { continue }
            spots.append(Cho(x: X, y: Y, r: q, rank: r.f() * 0.36 + q * 1.7 + (ngang && doc ? 0.15 : 0)))
        } } }
        let toi = min(L.lamps.count >= 7 ? 5 : 6, max(3, Int(ceil(CGFloat(spots.count) * 0.36))))
        let lech = Int(r.f() * CGFloat(zone == 0 ? 2 : parts.count))
        var o: [Muc] = []
        while o.count < toi {
            let id = parts[(lech + o.count) % parts.count]
            var best: CGFloat = -1, chon: Cho?
            for p in spots {
                let d = o.reduce(CGFloat(4)) { min($0, hypot($1.cx - p.x, $1.cy - p.y)) }
                if d < 1.9 || o.contains(where: { $0.id == id && hypot($0.cx - p.x, $0.cy - p.y) < 2.8 }) { continue }
                let s = p.rank + d * 0.32
                if s > best { best = s; chon = p }
            }
            guard let p = chon else { break }
            let tl = tiLe(id), co = min(2 * p.r - 0.025, (o.count % 3 == 0 ? 0.69 : 0.60) + r.f() * 0.066)
            let h = co / max(1, tl), w = h * tl
            let x = p.x + (r.f() - 0.5) * (2 * p.r - w) * 0.65, y = p.y + p.r - r.f() * 0.018
            o.append(Muc(id: id, x: x, y: y, h: h, w: w, cx: p.x, cy: p.y, lat: r.f() < 0.5))
        }
        return o
    }

    /** gardenScatterPlan: 3–4 cụm vẽ khối nằm trên đất trống (mọi vườn trừ bãi biển). */
    func rai(_ lanes: [Muc], _ bl: [Hop]) -> [Cum] {
        guard wt != 2 else { return [] }
        let hang = [0, -1, 1, 2, 3][wt / 2]
        var r = RndW(8803 + li * 263)
        let left = x0, right = x1, bottom = (dayPt - oy) / cs - 0.16, vw = size.width / cs
        var bi = bl
        for i in 0..<L.N where !L.wall[i] { let p = tam(i); bi.append(Hop(a: p.x - 0.61, b: p.y - 0.61, c: p.x + 0.61, d: p.y + 0.61)) }
        for p in lanes { bi.append(Hop(a: p.x - p.w / 2 - 0.25, b: p.y - p.h - 0.25, c: p.x + p.w / 2 + 0.25, d: p.y + 0.25)) }
        let foot = (size.height - 0.36 * size.width - oy) / cs
        if hang == 0 || hang == 2 {   // tránh cây có sẵn trong tranh nền
            var cay: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [(0.947, 0.242, 0.062, 0.09), (0.04, 0.445, 0.054, 0.076), (0.04, 0.79, 0.064, 0.085)]
            if hang == 0 { cay += [(0.265, 0.417, 0.066, 0.08), (0.723, 0.754, 0.07, 0.08), (0.95, 0.788, 0.058, 0.065), (0.06, 0.14, 0.05, 0.05)] }
            for (u, v, rx, ry) in cay {
                let x = left + (lat ? 1 - u : u) * vw, y = 1 + v * (foot - 1), w = rx * vw, h = ry * (foot - 1)
                bi.append(Hop(a: x - w, b: y - h, c: x + w, d: y + h))
            }
        }
        for s in [left, right - 0.28 * vw] { bi.append(Hop(a: s, b: foot, c: s + 0.28 * vw, d: bottom + 2)) }
        struct Cho { let x, y, r: CGFloat; let mep: Bool; let diem: CGFloat }
        var spots: [Cho] = []
        func xet(_ x: CGFloat, _ y: CGFloat, _ mep: Bool) {
            var q = min(0.5 * (mep ? 1.23 : 0.87), min(x - left - 0.05, right - x - 0.05, y - 1.86, bottom - y))
            for k in bi { q = min(q, max(k.a - x, x - k.c, k.b - y, y - k.d)); if q < 0.262 { return } }
            let d = lanes.reduce(CGFloat(3)) { min($0, hypot($1.cx - x, $1.cy - y)) }
            if d < 1.35 { return }
            spots.append(Cho(x: x, y: y, r: q, mep: mep, diem: q * 2 + 0.18 * d + r.f() * 0.28))
        }
        var y: CGFloat = 2.2
        while y < bottom - 0.25 { for i: CGFloat in [0.33, 0.52, 0.73] { xet(left + i, y, true); xet(right - i, y, true) }; y += 0.32 }
        y = 2.5
        while y < bottom - 0.25 { var x: CGFloat = 1.5; while x < CGFloat(L.W) - 1 { xet(x, y, false); x += 1 }; y += 1 }
        var loai = [0, 1, 2, 3], o: [Cum] = []
        let so = lanes.count >= 5 || li < 5 ? 3 : 4, giua = CGFloat(L.W) / 2
        while o.count < so {
            var chon: Cho?, best = -CGFloat.infinity
            for p in spots {
                let g = o.reduce(CGFloat(4)) { min($0, hypot($1.x - p.x, $1.cy - p.y)) }
                if g < 2.3 { continue }
                let s = p.diem + 0.16 * g - 0.28 * CGFloat(o.filter { $0.mep && p.mep && ($0.x < giua) == (p.x < giua) }.count)
                if s > best { best = s; chon = p }
            }
            guard let p = chon else { break }
            let k = loai.remove(at: min(loai.count - 1, Int(r.f() * CGFloat(loai.count)))), co = 2 * p.r * (0.94 + 0.05 * r.f())
            o.append(Cum(o: hang * 4 + k, x: p.x, y: p.y + co / 2, w: co, h: co, cy: p.y, lat: r.f() < 0.5, mep: p.mep))
        }
        return o
    }

    /** Khung cắt sáu món bãi biển trong bien.webp. */
    static let CAT_BIEN: [CGRect] = [CGRect(x: 31, y: 35, width: 206, height: 202), CGRect(x: 284, y: 56, width: 184, height: 174), CGRect(x: 549, y: 29, width: 177, height: 206),
                                     CGRect(x: 45, y: 281, width: 178, height: 212), CGRect(x: 269, y: 295, width: 208, height: 187), CGRect(x: 512, y: 295, width: 235, height: 185)]
    /** beachPlan: vỏ ốc, san hô trên ô đất và tối đa 4 cụm lớn hai bên rìa bãi biển. */
    func bien(_ lanes: [Muc], _ bl: [Hop]) -> [Cum] {
        guard wt == 2 else { return [] }
        var r = RndW(18037 + li * 83), o: [Cum] = []
        let bottom = (dayPt - oy) / cs - 0.12, vw = size.width / cs
        func tl(_ k: Int) -> CGFloat { TrangTri.CAT_BIEN[k].width / TrangTri.CAT_BIEN[k].height }
        let thu = li % 2 == 1 ? [1, 2, 3, 4] : [4, 3, 2, 1]
        for (i, p) in lanes.dropFirst(2).enumerated() {
            let k = thu[(i + li / 2) % 4], q = tl(k), h = min(p.h, p.w / q)
            o.append(Cum(o: k, x: p.x, y: p.y, w: h * q, h: h, cy: p.cy, lat: p.lat, mep: false))
        }
        var giu = bl
        let dai = (size.height - 0.36 * size.width - oy) / cs - 1
        for (u, v) in [(CGFloat(0.93), CGFloat(0.335)), (0.087, 0.68)] {
            let x = x0 + (lat ? 1 - u : u) * vw, y = 1 + v * dai
            giu.append(Hop(a: x - 0.31, b: y - 0.20, c: x + 0.31, d: y + 0.20))
        }
        for i in 0..<L.N where !L.wall[i] { let p = tam(i); giu.append(Hop(a: p.x - 0.61, b: p.y - 0.61, c: p.x + 0.61, d: p.y + 0.61)) }
        struct Cho { let x, y, co: CGFloat; let ben: Int; let diem: CGFloat }
        var spots: [Cho] = []
        for ben in [-1, 1] {
            var y: CGFloat = 2.35
            while y < bottom - 0.23 {
                for co: CGFloat in [1.18, 0.95, 0.76, 0.60, 0.55] {
                    let x = ben < 0 ? x0 + 0.055 + co / 2 : x1 - 0.055 - co / 2, n = co / 2
                    if y + n > bottom || y - n < 1.85 { continue }
                    if !giu.allSatisfy({ x + n <= $0.a || x - n >= $0.c || y + n <= $0.b || y - n >= $0.d }) { continue }
                    let d = lanes.reduce(CGFloat(4)) { min($0, hypot(x - $1.cx, y - $1.cy)) }
                    if d > 1.38 { spots.append(Cho(x: x, y: y, co: co, ben: ben, diem: co + d * 0.12 + r.f() * 0.28)) }
                    break
                }
                y += 0.33
            }
        }
        var mep: [Cho] = []
        for ben in [1, -1, 1, -1, 1, -1] {
            let ds = spots.filter { p in p.ben == ben && mep.allSatisfy { abs(p.y - $0.y) > (p.ben == $0.ben ? 2.65 : 0.78) } }
            guard let p = ds.max(by: { $0.diem < $1.diem }) else { continue }
            let types = li % 2 == 1 ? [0, 5, 2, 3] : [5, 0, 3, 2]
            let k = types.first { t in !o.contains { $0.o == t } } ?? types[mep.count], q = tl(k), h = p.co / max(1, q)
            mep.append(p)
            o.append(Cum(o: k, x: p.x, y: p.y + h / 2, w: h * q, h: h, cy: p.y, lat: ben > 0, mep: true))
            if mep.count >= 4 { break }
        }
        return o
    }

    /** borderPlan31: bụi cây hai bên nhà, cắt từ tranh nền. (rộng, cao gốc, bề rộng muốn có) */
    private static let BO: [[(CGFloat, CGFloat, CGFloat)]] = [
        [(232, 232, 0.96), (110, 95, 0.82), (125, 152, 0.72)], [(156, 66, 1.16), (234, 88, 1.02)],
        [(279, 174, 1.05), (317, 205, 0.93)], [(220, 202, 1.06), (284, 261, 0.90)], [(251, 161, 1.11), (319, 183, 1.06)]]
    func bo() -> [(anh: String, ben: CGFloat, x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat)] {
        let x = nhaX, day = CGFloat(L.front / L.W) + 0.06, zone = wt / 2, fam = TrangTri.BO[zone]
        var r = RndW(li * 17 + 173)
        let gan = L.lamps.map { BoTri.chan($0) }.filter { $0.y < 2.16 }, dau = [CGFloat(0.85), 0.91, 0.83, 0.86, 0.92][zone], first = li % fam.count
        var o: [(anh: String, ben: CGFloat, x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat, ngoai: Bool)] = []
        for ben: CGFloat in [-1, 1] {
            let k = (first + (ben == 1 ? 1 : 0)) % fam.count, (sw, sh, muon) = fam[k]
            let lim = min(2.72, (ben == 1 ? x1 - x : x - x0) - 0.03), vao: CGFloat = zone == 0 && k == 0 ? 0.94 : dau
            var a = vao, b = lim
            for dx in gan.map({ ben * ($0.x - x) }).sorted() {
                if dx + 0.46 <= a { continue }
                if dx - 0.46 - a >= 0.48 { b = min(b, dx - 0.46); break }
                a = dx + 0.46
            }
            let w = min(b - a, muon * (0.92 + r.f() * 0.11))
            if w < 0.43 { continue }
            o.append(("bo\(zone)_\(k)", ben, x + ben * (a + w * 0.5), day - 0.005, w, w * sh / sw, a > vao))
        }
        let ds = o.contains { !$0.ngoai } ? o.filter { !$0.ngoai } : Array(o.prefix(1))
        return ds.map { ($0.anh, $0.ben, $0.x, $0.y, $0.w, $0.h) }
    }
}

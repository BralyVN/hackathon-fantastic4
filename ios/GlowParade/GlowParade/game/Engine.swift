// Luật chơi thuần (không vẽ), chuyển từ game/Engine.kt của app Android (vốn chuyển từ engine.js bản web base 6).
// Giữ đúng từng bước để màn chơi, số chạm ít nhất (par) và gợi ý giống bản Android, trừ một luật iOS sửa ngày 22/12:
// một đàn về nhà, trộn hay tách màu không còn tắt đèn mà đàn khác cùng màu đang bay tới (xem tatDen). Màn 15, 29, 30, 39, 49, 50 vì thế ít hơn 1 chạm; Màn 40 dời một đèn cho giải được.
// Và một luật iOS sửa ngày 23/12: hai đường dài bằng nhau mà một đường có đàn đứng chắn thì đi đường trống (xem oToi); số chạm ít nhất không màn nào đổi.
//
// Ô trong bản đồ:
//   # tường · . lối đi · E cửa nhà · X mạng nhện · r g b y o p đèn · R G B Y O P đàn
//   1 đỏ+vàng=cam · 2 đỏ+xanh dương=tím · 3 vàng+xanh dương=xanh lá · 4..6 hoa tách
//   > < ^ v lối một chiều · = cổng · @ vòng nấm (luôn có đúng hai vòng, nối với nhau)
// Sau hàng "~" là phần ghi thêm cho từng đèn, mỗi dòng "x,y,loại": số 1..9 đèn hẹn giờ · c đèn nến · n nút mở cổng.
import Foundation

/** Màu: 0 đỏ, 1 xanh lá, 2 xanh dương, 3 vàng, 4 cam, 5 tím. */
let COL: [Character] = Array("rgbyop")
/** Hướng mũi tên một chiều: 0 lên, 1 phải, 2 xuống, 3 trái. */
let MUI: [Character] = Array("^>v<")

/** Trạng thái một đàn đom đóm. */
enum St {
    static let MAZE = 0, EXIT = 1, HOME = 2, STUCK = 3, HOLD = 4, MERGED = 5, UNBORN = 6
}

final class Lamp {
    let c: Int, i: Int
    var han = 0          // đèn hẹn giờ: tắt hẳn sau bấy nhiêu lần chạm (0 = không)
    var nen = false      // đèn nến: chỉ bật được một lần
    var hx = 0, hy = 0, w = -1   // hướng hàng rào treo đèn và ô hàng rào
    // chỗ đứng trên hình (BoTri.dat, không thuộc luật chơi): chân đèn, cây nến, có ô công thức không, mốc canh khung bàn chơi
    var chanX: Double = 0, chanY: Double = 0
    var cho: ChoNen?, coCT = false, khungX: Double?
    /** Bên treo đèn trên hình (BoTri.dat): -1 trái, 1 phải, 0 phía trên ô. Có thể khác hx, vì chỗ vẽ còn phải tránh vật khác. */
    var phia = 0
    init(_ c: Int, _ i: Int) { self.c = c; self.i = i }
}

struct SwarmStart { let c: Int; let i: Int; var an = false }

final class Level {
    let W: Int, H: Int, N: Int
    var wall: [Bool], web: [Bool], flo: [Int], mui: [Int], cong: [Bool], nut: [Bool]
    var vong: [Int] = []
    var exit = -1, front = -1
    var lamps: [Lamp] = []
    var swarms: [SwarmStart] = []
    var hanMax = 0, coNen = false, coCong = false
    var nb: [[Int]] = [], vao: [[Int]] = [], mask: [Int] = [], dist: [[Int]] = [], go: [[Int]] = []
    init(_ W: Int, _ H: Int) {
        self.W = W; self.H = H; N = W * H
        wall = Array(repeating: false, count: N); web = wall; cong = wall; nut = wall
        flo = Array(repeating: 0, count: N); mui = Array(repeating: -1, count: N)
    }
}

/** c ô đang đứng, n ô đang bay tới (-1 đứng yên), t số nhịp đã bay, q màu, into đàn đã nhập vào, wait 1 chờ đàn khác, 2 chờ cổng. */
final class Swarm {
    var c: Int, n: Int, t: Int, st: Int, wait: Int, q: Int, into: Int
    init(c: Int, n: Int = -1, t: Int = 0, st: Int = 0, wait: Int = 0, q: Int, into: Int = -1) {
        self.c = c; self.n = n; self.t = t; self.st = st; self.wait = wait; self.q = q; self.into = into
    }
    func copy() -> Swarm { Swarm(c: c, n: n, t: t, st: st, wait: wait, q: q, into: into) }
}

/** on: các đèn đang sáng (mỗi bit một đèn), k: số lần chạm (đèn hẹn giờ), u: các đèn nến đã dùng. */
final class GameState {
    var on: Int, k: Int, u: Int
    let s: [Swarm]
    init(_ on: Int, _ k: Int, _ u: Int, _ s: [Swarm]) { self.on = on; self.k = k; self.u = u; self.s = s }
    func copy() -> GameState { GameState(on, k, u, s.map { $0.copy() }) }
}

struct Route { let j: Int; let cells: [Int]; let end: String; let block: Int; let cong: Int; let len: Int }
struct Solution { let path: [Int]?; let n: Int; var cap = false; var chan = false }

enum Engine {
    private static let DIR = [[0, -1], [1, 0], [0, 1], [-1, 0]]
    /** Hoa pha màu: [màu 1, màu 2, màu ra]. */
    static let MIX: [[Int]?] = [nil, [0, 3, 4], [0, 2, 5], [3, 2, 1]]

    static func takes(_ f: Int, _ q: Int) -> Bool { f >= 1 && f <= 3 && (MIX[f]![0] == q || MIX[f]![1] == q) }
    static func don(_ L: Level, _ S: GameState, _ c: Int, _ q: Int) -> Bool {
        takes(L.flo[c], q) && !S.s.contains { $0.st == St.HOLD && $0.c == c && $0.q == q }
    }
    static func tachRa(_ f: Int) -> [Int]? { f > 3 ? MIX[f - 3] : nil }
    static func tach(_ f: Int, _ q: Int) -> Bool { f > 3 && MIX[f - 3]![2] == q }

    static func parse(_ all: [String]) -> Level {
        let cat = all.firstIndex(of: "~")
        let them = cat == nil ? [] : Array(all[(cat! + 1)...])
        let rows = cat == nil ? all : Array(all[..<cat!])
        let H = rows.count
        let W = rows[0].count
        let L = Level(W, H)
        let N = L.N
        for y in 0..<H {
            let row = Array(rows[y])
            for x in 0..<W {
                let ch = row[x]
                let i = y * W + x
                if ch == "#" { L.wall[i] = true }
                else if let d = ch.wholeNumberValue, (1...6).contains(d) { L.flo[i] = d }
                else if ch == "X" { L.web[i] = true }
                else if ch == "E" { L.exit = i }
                else if ch == "=" { L.cong[i] = true }
                else if ch == "@" { L.vong.append(i) }
                else if let m = MUI.firstIndex(of: ch) { L.mui[i] = m }
                else if let c = COL.firstIndex(of: ch) { L.lamps.append(Lamp(c, i)) }
                else if let c = COL.firstIndex(of: Character(ch.lowercased())) { L.swarms.append(SwarmStart(c: c, i: i)) }
            }
        }
        // sắp xếp ổn định theo màu (giống Array.sort của JS)
        L.swarms = L.swarms.enumerated().sorted { $0.element.c != $1.element.c ? $0.element.c < $1.element.c : $0.offset < $1.offset }.map { $0.element }
        for i in 0..<N where L.flo[i] > 3 { L.swarms.append(SwarmStart(c: tachRa(L.flo[i])![1], i: i, an: true)) }
        for t in them {
            let p = t.split(separator: ",", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
            if p.count < 3 { continue }
            guard let px = Int(p[0]), let py = Int(p[1]) else { continue }
            let i = py * W + px
            guard let l = L.lamps.first(where: { $0.i == i }) else { continue }
            switch p[2] {
            case "c": l.nen = true
            case "n": L.nut[i] = true
            default: l.han = Int(p[2]) ?? 0
            }
        }
        L.hanMax = L.lamps.map { $0.han }.max() ?? 0
        L.coNen = L.lamps.contains { $0.nen }
        L.coCong = L.cong.contains(true)
        var nb = Array(repeating: [Int](), count: N)
        for i in 0..<N {
            let x = i % W, y = i / W
            if L.wall[i] { continue }
            for d in 0...3 {
                let u = x + DIR[d][0], v = y + DIR[d][1]
                if u < 0 || v < 0 || u >= W || v >= H { continue }
                let n = v * W + u
                if L.wall[n] { continue }
                if L.mui[i] >= 0 && L.mui[i] != d { continue }
                if L.mui[n] >= 0 && L.mui[n] == (d + 2) % 4 { continue }
                nb[i].append(n)
            }
        }
        if L.vong.count == 2 { let a = L.vong[0], b = L.vong[1]; nb[a].append(b); nb[b].append(a) }
        L.nb = nb
        var vao = Array(repeating: [Int](), count: N)
        for i in 0..<N { for n in L.nb[i] { vao[n].append(i) } }
        L.vao = vao
        L.mask = (0..<6).map { c in L.lamps.enumerated().reduce(0) { m, e in e.element.c == c ? m | (1 << e.offset) : m } }
        L.front = L.nb[L.exit][0]
        let isWall = { (i: Int) -> Bool in i >= 0 && i < N && L.wall[i] }
        var used = Set<Int>()
        for l in L.lamps {
            var bs = -99
            for d in [[0, -1], [-1, 0], [1, 0]] {
                let dx = d[0], dy = d[1]
                let x = l.i % W + dx, y = l.i / W + dy
                let i = y * W + x
                let u = x + dx, v = y + dy
                if !isWall(i) { continue }
                let thick = u < 0 || v < 0 || u >= W || isWall(v * W + u)
                let sc = (thick ? 2 : 0) + (dy != 0 ? 1 : 0) - (used.contains(i) ? 6 : 0)
                if sc > bs { bs = sc; l.hx = dx; l.hy = dy; l.w = i }
            }
            used.insert(l.w)
        }
        L.dist = L.lamps.map { bfs(L, $0.i) }
        L.go = L.dist.map { d in (0..<N).map { c in L.nb[c].first { d[$0] >= 0 && d[$0] == d[c] - 1 } ?? -1 } }
        return L
    }

    /** Số ô phải bay để tới ô from, theo chiều mũi tên và lối tắt vòng nấm. Cổng đóng vẫn tính là có đường. */
    static func bfs(_ L: Level, _ from: Int) -> [Int] {
        var d = Array(repeating: -1, count: L.N)
        var q = Array(repeating: 0, count: L.N)
        var tail = 0
        q[tail] = from; tail += 1
        d[from] = 0
        var h = 0
        while h < tail {
            let c = q[h]; h += 1
            for n in L.vao[c] where d[n] < 0 && n != L.exit { d[n] = d[c] + 1; q[tail] = n; tail += 1 }
        }
        return d
    }

    static func start(_ L: Level) -> GameState {
        GameState(0, 0, 0, L.swarms.map { Swarm(c: $0.i, st: $0.an ? St.UNBORN : St.MAZE, q: $0.c) })
    }

    static func target(_ L: Level, _ S: GameState, _ k: Int) -> Int {
        let w = S.s[k]
        let from = w.n >= 0 ? w.n : w.c
        var best = -1, bd = Int.max
        if w.st != St.MAZE { return -1 }
        for j in L.lamps.indices where lit(S, j) && L.lamps[j].c == w.q {
            let d = L.dist[j][from]
            if d >= 0 && d < bd { bd = d; best = j }
        }
        return best
    }

    static func lit(_ S: GameState, _ j: Int) -> Bool { (S.on >> j) & 1 == 1 }

    /** Đèn hẹn giờ còn bao nhiêu lần chạm (-1: không hẹn giờ). */
    static func conGio(_ L: Level, _ S: GameState, _ j: Int) -> Int { L.lamps[j].han > 0 ? max(0, L.lamps[j].han - S.k) : -1 }

    /** Đèn đã tắt hẳn chưa (hết giờ, hoặc nến đã dùng). */
    static func hong(_ L: Level, _ S: GameState, _ j: Int) -> Bool {
        !lit(S, j) && (L.lamps[j].han > 0 && S.k >= L.lamps[j].han || L.lamps[j].nen && (S.u >> j) & 1 == 1)
    }

    /** Chạm đèn j có tác dụng không. */
    static func can(_ L: Level, _ S: GameState, _ j: Int) -> Bool {
        !lit(S, j) && !hong(L, S, j) && S.s.contains { $0.st == St.MAZE && $0.q == L.lamps[j].c && L.dist[j][$0.n >= 0 ? $0.n : $0.c] >= 0 }
    }

    /** Chạm đèn j: đèn này sáng, đèn khác cùng màu tự tắt. */
    @discardableResult
    static func press(_ L: Level, _ S: GameState, _ j: Int) -> Bool {
        if !can(L, S, j) { return false }
        S.on = (S.on & ~L.mask[L.lamps[j].c]) | (1 << j)
        if L.lamps[j].nen { S.u |= (1 << j) }
        if L.hanMax > 0 {
            S.k = min(L.hanMax, S.k + 1)
            // đèn hẹn giờ vừa hết lượt: tắt, trừ khi đang có đàn bay tới (bay nốt rồi step mới tắt)
            for (i, l) in L.lamps.enumerated() where i != j && l.han > 0 && S.k >= l.han && !S.s.contains(where: { $0.st == St.MAZE && $0.q == l.c && $0.n >= 0 }) { S.on &= ~(1 << i) }
        }
        return true
    }

    /** Ô c đang có đàn khác đứng chắn (đàn sắp cất cánh thì không tính), hoặc là cổng đang đóng. */
    private static func coChan(_ L: Level, _ S: GameState, _ k: Int, _ c: Int) -> Bool {
        S.s.indices.contains { m in m != k && S.s[m].st == St.MAZE && S.s[m].n < 0 && S.s[m].c == c && !(dangBay(L, S, m) && S.s[m].wait == 0) } || L.cong[c] && !moCong(L, S)
    }
    /** Đàn màu q tới ô c thì đường bay hết ở đó: mắc mạng, về nhà, hoặc vào hoa ghép / hoa tách. */
    private static func hetDuong(_ L: Level, _ S: GameState, _ c: Int, _ q: Int) -> Bool { L.web[c] || c == L.front || don(L, S, c, q) || tach(L.flo[c], q) }

    /**
     Ô kế tiếp của đàn k khi bay từ ô c tới đèn j. Luôn theo đường ngắn nhất. Có nhiều đường dài bằng nhau thì theo thứ tự hướng như trước,
     trừ khi đường đó đang có đàn đứng chắn mà một đường khác dài bằng lại trống hẳn thì đi đường trống (anh Khải thấy ở Màn 10, 23/12/2026).
     Đường khác dài hơn thì không tính: đàn vẫn đứng đợi, luật nhường đường giữ nguyên.
     */
    static func oToi(_ L: Level, _ S: GameState, _ k: Int, _ j: Int, _ c: Int) -> Int {
        let md = L.go[j][c], d = L.dist[j], q = S.s[k].q
        if md < 0 { return md }
        var x = md
        while !coChan(L, S, k, x) {
            if d[x] == 0 || hetDuong(L, S, x, q) { return md }
            x = L.go[j][x]
        }
        var nho = [Int: Bool]()
        func trong(_ i: Int) -> Bool {   // từ ô i tới đèn còn một đường ngắn nhất trống hẳn, không ghé mạng hay hoa
            if coChan(L, S, k, i) { return false }
            if d[i] == 0 || i == L.front { return true }
            if hetDuong(L, S, i, q) { return false }
            if let v = nho[i] { return v }
            let v = L.nb[i].contains { d[$0] >= 0 && d[$0] == d[i] - 1 && trong($0) }
            nho[i] = v
            return v
        }
        return L.nb[c].first { d[$0] >= 0 && d[$0] == d[c] - 1 && trong($0) } ?? md
    }
    private static func busy(_ S: GameState, _ k: Int, _ c: Int) -> Bool {
        for m in S.s.indices {
            let o = S.s[m]
            if m != k && o.st < 2 && (o.c == c || o.n == c) { return true }
        }
        return false
    }

    /** Cổng mở khi có đàn đứng trên nút. */
    static func moCong(_ L: Level, _ S: GameState) -> Bool { S.s.contains { $0.st == St.MAZE && $0.c >= 0 && L.nut[$0.c] } }

    /** Đàn k còn đang trên đường tới một đèn sáng (kể cả đúng nhịp vừa đặt chân vào ô giữa đường, hay đang chờ đường). */
    static func dangBay(_ L: Level, _ S: GameState, _ k: Int) -> Bool {
        let j = target(L, S, k)
        return j >= 0 && (S.s[k].n >= 0 || L.dist[j][S.s[k].c] > 0)
    }

    /** Tắt đèn màu q khi đàn tru đã xong việc ở màu đó. Còn đàn khác cùng màu đang trên đường tới đèn thì đèn vẫn sáng cho nó bay nốt, như đèn hẹn giờ. */
    private static func tatDen(_ L: Level, _ S: GameState, _ q: Int, tru: Int) {
        for (k, o) in S.s.enumerated() where k != tru && o.q == q && dangBay(L, S, k) { return }
        S.on &= ~L.mask[q]
    }

    /** Sự kiện trong một nhịp: "stuck", "exit", "home", "hold", "mix" (m = đàn nhập vào), "tach" (m = đàn mới sinh). */
    typealias Events = (_ e: String, _ k: Int, _ m: Int) -> Void

    /** Đàn đang nhảy giữa hai vòng nấm (hai vòng không liền nhau). */
    static func dangNhay(_ L: Level, _ w: Swarm) -> Bool {
        w.n >= 0 && L.vong.count == 2 && L.vong.contains(w.c) && L.vong.contains(w.n) && abs(w.n % L.W - w.c % L.W) + abs(w.n / L.W - w.c / L.W) > 1
    }

    /** Chạy 1 nhịp. K = số nhịp để bay hết 1 ô; nhay = số nhịp cho riêng cú nhảy qua vòng nấm (0: như một ô thường). Trả về true nếu còn chuyển động. */
    @discardableResult
    static func step(_ L: Level, _ S: GameState, _ K: Int, nhay: Int = 0, _ ev: Events? = nil) -> Bool {
        var mv = false
        for k in S.s.indices {
            let w = S.s[k]
            if w.st == St.EXIT {
                mv = true
                w.t += 1
                if w.t >= K {
                    w.st = St.HOME; w.c = -1; w.t = 0
                    tatDen(L, S, w.q, tru: k)
                    ev?("home", k, -1)
                }
            } else if w.st == St.MAZE && w.n >= 0 {
                mv = true
                w.t += 1
                if w.t >= (nhay > 0 && dangNhay(L, w) ? nhay : K) {
                    w.c = w.n; w.n = -1; w.t = 0
                    let f = L.flo[w.c]
                    if L.web[w.c] { w.st = St.STUCK; ev?("stuck", k, -1) }
                    else if w.c == L.front { w.st = St.EXIT; ev?("exit", k, -1) }
                    else if don(L, S, w.c, w.q) {
                        if let m = S.s.firstIndex(where: { $0.st == St.HOLD && $0.c == w.c }) {
                            let o = S.s[m]
                            tatDen(L, S, o.q, tru: m); tatDen(L, S, w.q, tru: k)
                            o.q = MIX[f]![2]; o.st = St.MAZE
                            w.st = St.MERGED; w.c = -1; w.into = m
                            ev?("mix", m, k)
                        } else { w.st = St.HOLD; ev?("hold", k, -1) }
                    } else if tach(f, w.q) {
                        if let m = S.s.indices.first(where: { S.s[$0].st == St.UNBORN && L.swarms[$0].i == w.c }) {
                            let o = S.s[m]
                            let ab = tachRa(f)!
                            for q in [w.q, ab[0], ab[1]] { tatDen(L, S, q, tru: k) }
                            w.q = ab[0]; o.q = ab[1]; o.st = St.MAZE; o.c = w.c; o.n = -1; o.t = 0
                            ev?("tach", k, m)
                        }
                    }
                }
            }
        }
        for k in S.s.indices {
            let w = S.s[k]
            if w.st != St.MAZE || w.n >= 0 { continue }
            w.wait = 0
            let j = target(L, S, k)
            if j < 0 || L.dist[j][w.c] == 0 { continue }
            let n = oToi(L, S, k, j, w.c)
            if L.cong[n] && !moCong(L, S) { w.wait = 2; continue }
            if busy(S, k, n) { w.wait = 1; continue }
            w.n = n; w.t = 0; mv = true
        }
        if L.hanMax > 0 {
            for (j, l) in L.lamps.enumerated() where l.han > 0 && S.k >= l.han && lit(S, j) &&
                !S.s.contains(where: { $0.st == St.MAZE && $0.q == l.c && ($0.n >= 0 || $0.wait > 0) }) {
                S.on &= ~(1 << j)
            }
        }
        return mv
    }

    @discardableResult
    static func settle(_ L: Level, _ S: GameState, _ K: Int) -> GameState {
        var g = 0
        while step(L, S, K) && g < 9000 { g += 1; if S.s.contains(where: { $0.st == St.STUCK }) { break } }
        return S
    }

    static func won(_ S: GameState) -> Bool { S.s.allSatisfy { $0.st == St.HOME || $0.st == St.MERGED || $0.st == St.UNBORN } }
    static func lost(_ S: GameState) -> Bool { S.s.contains { $0.st == St.STUCK } }

    /** Số việc đã xong: đàn về nhà, hai đàn đã pha, trừ đàn chưa sinh. */
    static func viec(_ S: GameState) -> Int {
        S.s.reduce(0) { $0 + ($1.st == St.HOME || $1.st == St.MERGED ? 1 : 0) - ($1.st == St.UNBORN ? 1 : 0) }
    }

    /** Khoá của một thế đứng yên. */
    static func key(_ S: GameState) -> String {
        var b = "\(S.on).\(S.k).\(S.u)"
        for w in S.s { b += ",\(w.st == St.HOME ? 255 : w.st == St.MERGED ? 240 + w.into : w.st == St.UNBORN ? 254 : w.c)" }
        return b
    }

    /** Đường đàn k sẽ bay với các đèn đang bật. end: lamp, web, exit, flo. */
    static func route(_ L: Level, _ S: GameState, _ k: Int) -> Route? {
        let j = target(L, S, k)
        if j < 0 { return nil }
        let w = S.s[k]
        var c = w.n >= 0 ? w.n : w.c
        var cells = [c]
        var end = "lamp"
        var block = -1, cong = -1
        let mo = moCong(L, S)
        func at(_ q: Int) -> Int { S.s.indices.first { m in m != k && S.s[m].st == St.MAZE && S.s[m].c == q && S.s[m].n < 0 } ?? -1 }
        while L.dist[j][c] > 0 {
            c = oToi(L, S, k, j, c); cells.append(c)
            if cong < 0 && L.cong[c] && !mo { cong = cells.count - 1 }
            if block < 0 && at(c) >= 0 { block = cells.count - 1 }
            if L.web[c] { end = "web"; break }
            if c == L.front { end = "exit"; break }
            if don(L, S, c, w.q) || tach(L.flo[c], w.q) && S.s.indices.contains(where: { S.s[$0].st == St.UNBORN && L.swarms[$0].i == c }) { end = "flo"; break }
        }
        return Route(j: j, cells: cells, end: end, block: block, cong: cong, len: L.dist[j][w.n >= 0 ? w.n : w.c])
    }

    private final class Seen { var v: String?; var j: Int; let d: Int; var p: Int
        init(_ v: String?, _ j: Int, _ d: Int, _ p: Int) { self.v = v; self.j = j; self.d = d; self.p = p } }

    /** Tìm chuỗi chạm ngắn nhất, mỗi lần chạm chờ mọi đàn dừng hẳn. */
    static func solve(_ L: Level, _ S0: GameState, cap: Int = 60000, maxD: Int = 60) -> Solution {
        let a = settle(L, S0.copy(), 1)
        if lost(a) { return Solution(path: nil, n: 1) }
        if won(a) { return Solution(path: [], n: 1) }
        var seen = [String: Seen]()
        seen[key(a)] = Seen(nil, -1, 0, 0)
        var q = [a]
        var n = 1, d = 0
        while d < maxD && !q.isEmpty {
            var nx = [GameState]()
            var dich: String? = nil
            for S in q {
                let ks = key(S)
                let p0 = seen[ks]!.p
                for j in L.lamps.indices {
                    if !can(L, S, j) { continue }
                    let T = S.copy(); press(L, T, j)
                    var p = p0
                    for k in T.s.indices where T.s[k].st == St.MAZE && T.s[k].q == L.lamps[j].c {
                        if let r = route(L, T, k) { p += (r.block >= 0 || r.cong > 0 ? 1000 : 0) + r.cells.count }
                    }
                    settle(L, T, 1)
                    if lost(T) { continue }
                    let kt = key(T)
                    if let cu = seen[kt] {
                        if cu.d == d + 1 && p < cu.p { cu.v = ks; cu.j = j; cu.p = p }
                    } else {
                        seen[kt] = Seen(ks, j, d + 1, p); n += 1
                        if !won(T) { nx.append(T) }
                    }
                    if won(T) && (dich == nil || p < seen[dich!]!.p || dich == kt) { dich = kt }
                }
                if n > cap && dich == nil { return Solution(path: nil, n: n, cap: true) }
            }
            if let dich = dich {
                var P = [Int]()
                var u = seen[dich]!
                while let v = u.v { P.append(u.j); u = seen[v]! }
                return Solution(path: P.reversed(), n: n)
            }
            q = nx
            d += 1
        }
        return Solution(path: nil, n: n)
    }

    private static func biChan(_ r: Route?) -> Bool { r != nil && (r!.block >= 0 || r!.cong > 0) }

    /** Đàn mà đèn j gọi có đang bị đàn khác (hoặc cổng) chắn đường không. */
    static func chan(_ L: Level, _ S: GameState, _ j: Int) -> Bool {
        let T = S.copy()
        if !press(L, T, j) { return false }
        return T.s.indices.contains { k in T.s[k].st == St.MAZE && T.s[k].q == L.lamps[j].c && biChan(route(L, T, k)) }
    }

    private static func thong(_ L: Level, _ S0: GameState, _ p: [Int]) -> Bool {
        let S = S0.copy(); settle(L, S, 1)
        for j in p { if chan(L, S, j) || !press(L, S, j) { return false }; settle(L, S, 1) }
        return true
    }

    /** Gợi ý từ thế đang đứng yên: đường về ngắn nhất, tránh bước đầu rơi vào đàn đang bị chắn. */
    /// diThong: mọi bước đầu đều bị chắn thì chọn con tự đi tới nơi (tự đè nút mở cổng), không chỉ con phải đứng chờ con khác.
    static func goiY(_ L: Level, _ S0: GameState, con: Int = 1_000_000_000, dai: Int = 1, diThong: Bool = false) -> Solution {
        let r = solve(L, S0, cap: 250000)
        guard let p = r.path, !p.isEmpty else { return r }
        let a = settle(L, S0.copy(), 1)
        if !chan(L, a, p[0]) { return r }
        var tot: [Int]? = nil
        for j in L.lamps.indices {
            if !can(L, a, j) || chan(L, a, j) { continue }
            let T = a.copy(); press(L, T, j); settle(L, T, 1)
            if lost(T) { continue }
            guard let q = solve(L, T, cap: 250000).path else { continue }
            if q.count + 1 <= min(con, p.count + dai) && (tot == nil || q.count + 1 < tot!.count) && (q.count < p.count || thong(L, a, [j] + q)) { tot = [j] + q }
        }
        if tot == nil && diThong {
            for j in L.lamps.indices where can(L, a, j) {
                let T = a.copy(); press(L, T, j); settle(L, T, 1)
                if lost(T) || T.s.contains(where: { $0.st == St.MAZE && $0.wait != 0 }) { continue }
                if let q = solve(L, T, cap: 250000).path, q.count + 1 <= min(con, p.count) { return Solution(path: [j] + q, n: r.n) }
            }
        }
        return tot != nil ? Solution(path: tot, n: r.n) : Solution(path: r.path, n: r.n, cap: r.cap, chan: true)
    }
}

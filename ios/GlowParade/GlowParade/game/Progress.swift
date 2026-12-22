// Tiến độ người chơi, lưu trong máy (UserDefaults, dạng JSON giống app Android):
//   best  số sao cao nhất từng màn · vi  ví hạt sương và đồ trang trí · phu  gợi ý / số lần thua của màn đang dở · toi  các màn đã tới
// Chuyển từ game/Progress.kt, giữ nguyên luật thưởng / tiêu hạt sương.
import Foundation

struct Reward { let n: Int; let vung: Int; let lai: Bool }
struct Mon { let k: String; let gia: Int; var ten: String { Chu.sub("do", k) } }

final class Progress {
    static let THUONG = [0, 5, 7, 10]
    static let THUONG_VUNG = 30
    static let GIA_GY = 30
    static let GIA_DOM = 20
    static let THEM = 3
    static let LUI = 3
    /** Thua nhiều thì mỗi màn chỉ được cộng thêm tối đa bấy nhiêu gợi ý (ngoài gợi ý gốc của màn). */
    static let TANG_GOI = 3
    /** Ô đất: mỗi vùng ba ô, mở khi thắng 1, 3, 5 màn của vùng đó. */
    static let O_CAN = [1, 3, 5]
    static let GY_VOHAN = false
    static let DO: [Mon] = [("chau", 20), ("ghe", 25), ("denda", 30), ("ban", 40), ("tho", 45), ("chong", 50), ("leu", 65),
                            ("cong", 80), ("xich", 90), ("cay", 100), ("phun", 120), ("coi", 150), ("khinh", 180)].map { Mon(k: $0.0, gia: $0.1) }
    private static let GIA15 = [10, 10, 15, 15, 20, 20, 25, 30, 30, 35, 40, 45, 50, 60, 70]
    private static let GIA14 = [10, 10, 15, 15, 20, 25, 30, 30, 35, 40, 45, 50, 60, 70]
    /** Món của từng khu: khu 1 (Khu vườn) 13 món; khu 2–5 (b, k, n, d) bộ riêng b1..b15… */
    static let DO_KHU: [[Mon]] = [DO] + ["b", "k", "n", "d"].map { t in
        let ma = (1...15).filter { !(t == "n" && $0 == 7) }
        let gia = t == "n" ? GIA14 : GIA15
        return ma.enumerated().map { Mon(k: "\(t)\($0.element)", gia: gia[$0.offset]) }
    }
    private static let DO_CU = [Mon(k: "n7", gia: 60)]
    static func doKhu(_ vp: Int) -> [Mon] { DO_KHU[vp.clamped(0, DO_KHU.count - 1)] }
    static let DOK: [String: Mon] = { var m = [String: Mon](); for x in DO_KHU.flatMap({ $0 }) + DO_CU { m[x.k] = x }; return m }()

    let levels: [LevelData]
    let td: TrinhDo
    let best: JObj
    let vi: JObj
    let phu: JObj
    private let toi: JObj

    init(_ levels: [LevelData]) {
        self.levels = levels
        td = TrinhDo(levels)
        best = JObj(text: Prefs.string("best"))
        vi = JObj(text: Prefs.string("vi"))
        phu = JObj(text: Prefs.string("phu"))
        toi = JObj(text: Prefs.string("toi"))
        if !vi.has("s") { vi.put("s", 0) }
        for k in ["da", "vung", "co", "o"] where !vi.has(k) { vi.put(k, JObj()) }
        if !vi.has("ngay") { vi.put("ngay", ["", 0]) }
    }

    var luatDa: Set<String> {
        get { Set((Prefs.string("luatDa") ?? "").split(separator: ",").map(String.init)) }
        set { Prefs.set("luatDa", newValue.joined(separator: ",")) }
    }

    func save() {
        Prefs.set("best", best.text); Prefs.set("vi", vi.text); Prefs.set("phu", phu.text); Prefs.set("toi", toi.text)
    }

    // ---------- màn ----------
    func stars(_ i: Int) -> Int { best.optInt(String(i)) }
    func setStars(_ i: Int, _ s: Int) { if s > stars(i) { best.put(String(i), s) }; save() }
    /** Màn cao nhất được chơi: màn đầu tiên chưa thắng. */
    func unlocked() -> Int { var i = 0; while i < levels.count - 1 && stars(i) > 0 { i += 1 }; return i }
    func soThang() -> Int { levels.indices.filter { stars($0) > 0 }.count }

    // ---------- hạt sương ----------
    var suong: Int { vi.optInt("s") }
    func vungXong(_ k: Int) -> Bool { (0...4).allSatisfy { stars(k * 5 + $0) > 0 } }
    func thangVung(_ k: Int) -> Int { (0...4).filter { stars(k * 5 + $0) > 0 }.count }

    /** Trả thưởng cho lần thắng màn i với st sao: chỉ trả phần sao vượt kỷ lục cũ; màn khó gấp đôi; sáng trọn vùng thêm 30. */
    func thuongMan(_ i: Int, _ st: Int) -> Reward {
        let da = vi.j("da")
        best.put(String(i), max(stars(i), st))
        let tr = da.optInt(String(i))
        var n = 0, lai = false, vung = 0
        if st > tr { n = (Progress.THUONG[st] - Progress.THUONG[tr]) * (levels[i].dinh ? 2 : 1); da.put(String(i), st) }
        else { lai = true }
        let k = i / 5
        let vg = vi.j("vung")
        if !vg.has(String(k)) && vungXong(k) { vg.put(String(k), 1); vung = Progress.THUONG_VUNG }
        vi.put("s", suong + n + vung)
        save()
        return Reward(n: n, vung: vung, lai: lai)
    }

    func tru(_ g: Int) -> Bool { if suong < g { return false }; vi.put("s", suong - g); save(); return true }
    func them(_ g: Int) { vi.put("s", suong + g); save() }

    // ---------- đồ trang trí, ô đất ----------
    func moO(_ o: Int) -> Bool { thangVung(o / 3) >= Progress.O_CAN[o % 3] }
    func maMon(_ vp: Int, _ k: String) -> String { vp > 0 ? "\(vp).\(k)" : k }
    func coMon(_ vp: Int, _ k: String) -> Bool { vi.j("co").has(maMon(vp, k)) }
    func soMon(_ vp: Int) -> Int { cuaHang(vp).filter { coMon(vp, $0.k) }.count }
    func cuaHang(_ vp: Int) -> [Mon] {
        let ch = Array("xbknd")[vp.clamped(0, 4)]
        return Progress.doKhu(vp) + Progress.DO_CU.filter { $0.k.first == ch && coMon(vp, $0.k) }
    }
    func dangO(_ vp: Int, _ k: String) -> Int {
        let o = vi.j("o")
        for key in o.keys { if let n = Int(key), n / 12 == vp, o.optString(key) == k { return n } }
        return -1
    }
    func monO(_ o: Int) -> String? { let s = vi.j("o").optString(String(o)); return s.isEmpty ? nil : s }

    /** Đặt món k vào ô o: chưa có thì mua, đang ở ô khác thì chuyển sang. Trả 0 không được, 1 chuyển, 2 mua mới. */
    func datDo(_ vp: Int, _ o: Int, _ k: String) -> Int {
        guard let m = Progress.DOK[k] else { return 0 }
        if !moO(o) { return 0 }
        let mua = !coMon(vp, k)
        if mua { if suong < m.gia { return 0 }; vi.put("s", suong - m.gia); vi.j("co").put(maMon(vp, k), 1) }
        let cu = dangO(vp, k)
        if cu >= 0 { vi.j("o").remove(String(cu)) }
        vi.j("o").put(String(o), k)
        vi.j("oc").put(String(o / 12), o)
        save()
        return mua ? 2 : 1
    }
    func oc(_ vp: Int) -> Int { vi.optJ("oc")?.optInt(String(vp), -1) ?? -1 }
    func daKeo(_ k: Int) -> Bool { vi.optJ("keo")?.has(String(k)) == true }
    func keo(_ k: Int) { vi.j("keo").put(String(k), 1); save() }
    func muaDuoc(_ vp: Int) -> Bool { cuaHang(vp).contains { coMon(vp, $0.k) ? dangO(vp, $0.k) < 0 : suong >= $0.gia } }
    func catDo(_ o: Int) { vi.j("o").remove(String(o)); save() }

    // ---------- phu: gợi ý và số lần thua của từng màn ----------
    // a: gợi ý tới màn (0/1) · x: gợi ý thêm · t: số lần thua · k: thế cờ lúc gợi ý gần nhất · co: đã được tặng gợi ý tới màn · moi: gợi ý được tặng chờ cộng · q: số gợi ý đã được cộng vì thua (tối đa TANG_GOI, giữ cả khi đã thắng màn)
    func phuM(_ i: Int) -> JObj {
        if let o = phu.optJ(String(i)) { return o }
        let o = JObj().put("t", 0).put("k", "").put("a", 0).put("x", 0)
        phu.put(String(i), o); return o
    }
    func thua(_ i: Int) -> Int { phu.optJ(String(i))?.optInt("t") ?? 0 }
    func conGoi(_ i: Int) -> Int { phu.optJ(String(i)).map { $0.optInt("a") + $0.optInt("x") } ?? 0 }
    /** Vào màn i (không phải màn dạy): tới lần đầu thì tặng 1 gợi ý. */
    func ganToi(_ i: Int) {
        let da = toi.has(String(i))
        if phu.optJ(String(i)) == nil {
            phu.put(String(i), JObj().put("t", 0).put("k", "").put("a", da ? 0 : 1).put("co", da ? 0 : 1).put("x", 0))
        }
        // tiến độ lưu từ bản chưa có mức trần: ước số đã cộng theo số lần thua, phần cộng quá trần thì bỏ
        if let p = phu.optJ(String(i)), !p.has("q") {
            p.put("q", min(Progress.TANG_GOI, max(p.optInt("x"), p.optInt("t") / 2))); p.put("x", min(Progress.TANG_GOI, p.optInt("x")))
        }
        toi.put(String(i), 1); save()
    }
    /** Cộng 1 gợi ý vì thua nhiều ở màn i; đã cộng đủ TANG_GOI lần thì thôi (trả false). */
    func tangGoi(_ i: Int) -> Bool {
        let p = phuM(i), q = p.optInt("q")
        if q >= Progress.TANG_GOI { return false }
        p.put("q", q + 1); p.put("x", p.optInt("x") + 1); save()
        return true
    }
    func traGoi(_ i: Int) { let p = phuM(i); if p.optInt("co") == 1 { p.put("a", 1) }; p.put("k", ""); save() }
    func dungGoi(_ i: Int, _ k: String) {
        let p = phuM(i); if p.optString("k") == k { return }
        p.put("k", k)
        if p.optInt("a") > 0 { p.put("a", p.optInt("a") - 1) } else if p.optInt("x") > 0 { p.put("x", p.optInt("x") - 1) }
        save()
    }
    func daGoiO(_ i: Int, _ k: String) -> Bool { phu.optJ(String(i))?.optString("k") == k }
    var tuBam: Int { get { Prefs.int("gyt") } set { Prefs.set("gyt", newValue) } }
    var cuaBao: Int { get { Prefs.int("cuaN") } set { Prefs.set("cuaN", newValue) } }
    func xoaPhu(_ i: Int) {
        let q = phu.optJ(String(i))?.optInt("q") ?? 0
        phu.remove(String(i))
        if q > 0 { phu.put(String(i), JObj().put("t", 0).put("k", "").put("a", 0).put("co", 0).put("x", 0).put("q", q)) }
        save()
    }

    // ---------- cờ một lần ----------
    func co(_ k: String) -> Bool { Prefs.bool("co_\(k)") }
    func datCo(_ k: String, _ v: Bool = true) { Prefs.set("co_\(k)", v) }
}

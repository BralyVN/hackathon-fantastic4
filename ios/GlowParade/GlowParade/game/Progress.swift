// Tiến độ người chơi, lưu trong máy (UserDefaults, dạng JSON giống app Android):
//   best  số sao cao nhất từng màn · vi  ví hạt sương và đồ trang trí · phu  gợi ý / số lần thua của màn đang dở · toi  các màn đã tới
// Chuyển từ game/Progress.kt, giữ nguyên luật thưởng / tiêu hạt sương.
import Foundation

struct Reward { let n: Int; let vung: Int; let lai: Bool }
struct Mon { let k: String; let gia: Int; var ten: String { Chu.sub("do", k) } }

final class Progress {
    /** Đang trang trí: bản xếp thử, chưa lưu và chưa trừ hạt sương. Bấm Xong (chotHome) mới mua và lưu; tắt app giữa chừng thì như chưa xếp. */
    var nhap: JObj?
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
    /** Số level đầu phải thắng trước khi khu vườn mở. */
    static let N_VUON = 10
    /** Chưa ra khu vườn lần nào. Người đã thấy vườn ở bản cũ (mở sau Level 5) có cờ vv nên không bị đóng lại. */
    var chuaVuon: Bool { !(vi.has("vv") || (Progress.N_VUON..<max(Progress.N_VUON, levels.count)).contains { stars($0) > 0 }) }
    /** Đã thắng đủ các level trước khi mở vườn. */
    var xongDau: Bool { levels.count >= Progress.N_VUON && (0..<Progress.N_VUON).allSatisfy { stars($0) > 0 } }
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

// ---------- trang trí trên màn Home mới ----------
// Mỗi khu có 9 chỗ: 0–6 dọc đường (gộp từ 12 ô đất cũ theo khúc cua), 7–8 trước nhà (mở khi thắng đủ 20 màn của khu).
// Món đã mua vẫn nằm ở vi.co như khu vườn cũ; món đang đặt nằm ở vi.h với khoá "khu.chỗ". Khu vườn cũ (vi.o) giữ nguyên, không xoá.
extension Progress {
    static let SO_CHO = 9
    static func bend(_ w: Int) -> [[Int]] {
        w == 0 ? [[0, 1], [2, 3], [4, 5], [6, 7], [8, 9], [10], [11]] : [[0], [1], [2, 3], [4, 5], [6, 7], [8, 9], [10, 11]]
    }
    /** Món chỉ khu đó có. */
    static let MON_RIENG: [[Mon]] = [
        [("m1_0", 35), ("m1_4", 45), ("m1_2", 30), ("m1_6", 55)], [("world2_0", 40), ("world2_1", 55), ("world2_2", 30)],
        [("world4_0", 35), ("world4_1", 55), ("world4_2", 30)], [("world6_0", 45), ("world6_1", 55), ("world6_2", 30)],
        [("world8_0", 60), ("world8_1", 35), ("world8_2", 30)]].map { $0.map { Mon(k: $0.0, gia: $0.1) } }
    private static let MON_HOME: [String: Mon] = { var m = DOK; for x in MON_RIENG.flatMap({ $0 }) { m[x.k] = x }; return m }()
    static func monHome(_ k: String) -> Mon? { MON_HOME[k] }
    /** Món đặt được ở khu w: mọi món của cả năm khu. bac 0: đúng chủ đề khu w, 1: 13 món dùng chung, 2: của khu khác (khu: khu gốc).
        Người chơi thích món nào thì đặt món đó, ở khu nào cũng được (user chốt 27/12/2026). */
    func khoHome(_ w: Int) -> [(mon: Mon, bac: Int, khu: Int)] {
        let rieng = Progress.MON_RIENG[w] + (w == 0 ? [] : cuaHang(w))
        return rieng.enumerated().sorted { ($0.element.gia, $0.offset) < ($1.element.gia, $1.offset) }.map { ($0.element, 0, w) } + Progress.DO.map { ($0, w == 0 ? 0 : 1, 0) }
            + (0..<5).filter { $0 != w }.flatMap { v in (Progress.MON_RIENG[v] + (v == 0 ? [] : Progress.doKhu(v))).sorted { $0.gia < $1.gia }.map { ($0, 2, v) } }
    }
    func choMo(_ w: Int, _ j: Int) -> Bool {
        j < 7 ? Progress.bend(w)[j].contains { moO(w * 12 + $0) } : (w * 20..<w * 20 + 20).allSatisfy { stars($0) > 0 }
    }
    /** Số màn ghi trên chỗ còn khoá. */
    func manMoCho(_ w: Int, _ j: Int) -> Int {
        if j >= 7 { return w * 20 + 20 }
        let o = Progress.bend(w)[j][0]; return w * 20 + o / 3 * 5 + Progress.O_CAN[o % 3]
    }
    private var hNay: JObj { nhap ?? vi.j("h") }
    func moNhap() { nhap = JObj(vi.j("h").raw) }
    /** Các món xếp thử mà chưa mua. */
    private var choMua: [(w: Int, j: Int, mon: Mon)] {
        guard let n = nhap else { return [] }
        return n.keys.sorted().compactMap { o in
            let a = o.split(separator: ".").compactMap { Int($0) }; guard a.count == 2 else { return nil }
            let k = n.optString(o); guard !coMon(a[0], k), let m = Progress.monHome(k) else { return nil }
            return (a[0], a[1], m)
        }
    }
    /** Tổng hạt sương sẽ trừ khi bấm Xong; tru: bỏ qua món đang ở chỗ này (sắp bị đổi). */
    func tongNhap(tru: (w: Int, j: Int)? = nil) -> Int { choMua.reduce(0) { $0 + ($1.w == tru?.w && $1.j == tru?.j ? 0 : $1.mon.gia) } }
    /** Bấm Xong: mua các món xếp thử, lưu bản đồ. Trả về bản đồ cũ và các món vừa mua (kèm số hạt sương còn lại). */
    func chotHome() -> (cu: JObj, mua: [(w: Int, j: Int, mon: Mon, con: Int)]) {
        let cu = vi.j("h"), ds = choMua; var mua = [(w: Int, j: Int, mon: Mon, con: Int)]()
        guard let n = nhap else { return (cu, []) }
        for x in ds {
            if suong < x.mon.gia { n.remove("\(x.w).\(x.j)"); continue }
            vi.put("s", suong - x.mon.gia); vi.j("co").put(maMon(x.w, x.mon.k), 1); mua.append((x.w, x.j, x.mon, suong))
        }
        vi.put("h", n); nhap = nil; save()
        return (cu, mua)
    }
    func monCho(_ w: Int, _ j: Int) -> String? { let s = hNay.optString("\(w).\(j)"); return s.isEmpty ? nil : s }
    func choCua(_ w: Int, _ k: String) -> Int? { (0..<Progress.SO_CHO).first { monCho(w, $0) == k } }
    func soDat(_ w: Int) -> Int { (0..<Progress.SO_CHO).filter { monCho(w, $0) != nil }.count }
    /** Xếp thử món k vào chỗ j (chỉ dùng khi đang trang trí): 0 không đủ hạt sương, 1 món đã có, 2 món chưa mua. */
    func datHome(_ w: Int, _ j: Int, _ k: String) -> Int {
        guard let m = khoHome(w).first(where: { $0.mon.k == k })?.mon, choMo(w, j) else { return 0 }
        let mua = !coMon(w, k), cu = choCua(w, k)
        if mua, cu == nil, suong - tongNhap(tru: (w, j)) < m.gia { return 0 }
        if let c = cu { hNay.remove("\(w).\(c)") }
        hNay.put("\(w).\(j)", k)
        return mua ? 2 : 1
    }
    /** Khu w còn chỗ mở đang trống và có món trong kho hoặc đủ hạt sương để mua. */
    func choTrong(_ w: Int) -> Int { (0..<Progress.SO_CHO).filter { choMo(w, $0) && monCho(w, $0) == nil }.count }
    func datDuocHome(_ w: Int) -> Bool { choTrong(w) > 0 && khoHome(w).contains { coMon(w, $0.mon.k) ? choCua(w, $0.mon.k) == nil : suong >= $0.mon.gia } }
    func catHome(_ w: Int, _ j: Int) { hNay.remove("\(w).\(j)") }
    /** Chuyển một lần từ khu vườn cũ: món ở ô cũ sang chỗ mới cùng khúc cua; trùng chỗ thì sang chỗ mở còn trống của khu; hết chỗ thì nằm trong kho. */
    func chuyenVuonCu() {
        if vi.has("h6") { return }
        for w in 0..<5 {
            var du = [String]()
            for (j, os) in Progress.bend(w).enumerated() { for o in os {
                guard let k = monO(w * 12 + o), Progress.monHome(k) != nil else { continue }
                vi.j("co").put(maMon(w, k), 1)
                if monCho(w, j) == nil, choMo(w, j) { vi.j("h").put("\(w).\(j)", k) } else { du.append(k) }
            } }
            for k in du { if let j = (0..<Progress.SO_CHO).first(where: { monCho(w, $0) == nil && choMo(w, $0) }) { vi.j("h").put("\(w).\(j)", k) } }
        }
        vi.put("h6", 1); save()
    }
    #if DEBUG
    /** Bản thử, nút chọn level: đưa tiến độ về đúng như vừa thắng n level đầu (3 sao) và chưa chơi level n + 1; các câu dạy hiện lại từ đầu. */
    func thuTai(_ n: Int) {
        for k in best.keys where (Int(k) ?? 0) >= n { best.remove(k) }
        if n < Progress.N_VUON { let tb = vi.optInt("tb"), tbh = vi.optInt("tbh"); vi.removeAll(); vi.put("tb", tb); vi.put("tbh", tbh); /* giữ số lần đã mời bật thông báo, khỏi hỏi lại mỗi lần nhảy level */ for k in ["da", "vung", "co", "o", "h"] { vi.put(k, JObj()) }; vi.put("s", 0); nhap = nil }   // chưa tới khu vườn: vườn như mới
        for k in vi.j("da").keys where (Int(k) ?? 0) >= n { vi.j("da").remove(k) }
        var them = 0
        for i in 0..<n { if best.optInt(String(i)) == 0 { best.put(String(i), 3) }; if !vi.j("da").has(String(i)) { vi.j("da").put(String(i), 3); them += Progress.THUONG[3] } }
        if n > Progress.N_VUON, !vi.has("vv") { vi.put("vv", 2); vi.j("co").put("chau", 1); vi.put("qua", 2) }   // nhảy quá Level 10: coi như đã ra vườn và đã nhận Chậu hoa
        vi.put("s", suong + them); save()
        for (k, _) in Prefs.ud.dictionaryRepresentation() where ["gp.day_", "gp.lm_", "gp.co_"].contains(where: { k.hasPrefix($0) }) { Prefs.ud.removeObject(forKey: k) }
    }
    /** -thuChuyenVuon 1: thử việc chuyển khu vườn cũ trên nhiều tiến độ ngẫu nhiên, ghi kết quả ra nhật ký. Chỉ chạy với kho tạm (-khongLuu). */
    static func thuChuyen(_ levels: [LevelData]) {
        guard UserDefaults.standard.integer(forKey: "khongLuu") == 2 else { NSLog("CHUYEN VUON: cần -khongLuu 2"); return }
        var loi = 0, dat = 0, vaoKho = 0
        for lan in 0..<400 {
            let p = Progress(levels)
            for k in ["best", "vi"] { (k == "best" ? p.best : p.vi).removeAll() }
            for k in ["da", "vung", "co", "o"] { p.vi.put(k, JObj()) }
            let thang = lan % 101; for i in 0..<thang { p.best.put(String(i), 3) }
            p.vi.put("s", 100000)
            for w in 0..<5 { for o in 0..<12 where p.moO(w * 12 + o) && Int.random(in: 0..<3) > 0 {
                let ds = p.cuaHang(w).filter { p.dangO(w, $0.k) < 0 }; if let m = ds.randomElement() { _ = p.datDo(w, w * 12 + o, m.k) }
            } }
            let s = p.suong, co = Set(p.vi.j("co").keys), o = p.vi.j("o").keys.count
            p.chuyenVuonCu(); let h1 = p.vi.j("h").text; p.vi.remove("h6"); p.vi.j("h").removeAll(); p.chuyenVuonCu()
            var ok = p.suong == s && Set(p.vi.j("co").keys) == co && p.vi.j("o").keys.count == o && JObj(text: h1).keys.count == p.vi.j("h").keys.count
            for w in 0..<5 {
                let cu = (0..<12).compactMap { p.monO(w * 12 + $0) }, moi = (0..<SO_CHO).compactMap { p.monCho(w, $0) }, mo = (0..<SO_CHO).filter { p.choMo(w, $0) }.count
                if Set(moi).count != moi.count || !Set(moi).isSubset(of: Set(cu)) || moi.count != min(cu.count, mo) { ok = false }
                for k in cu where !p.khoHome(w).contains(where: { $0.mon.k == k }) || !p.coMon(w, k) { ok = false }
                dat += moi.count; vaoKho += cu.count - moi.count
            }
            if !ok { loi += 1 }
        }
        NSLog("CHUYEN VUON: 400 tiến độ, lỗi %d, món giữ trên bản đồ %d, món vào kho %d", loi, dat, vaoKho)
    }
    #endif
}

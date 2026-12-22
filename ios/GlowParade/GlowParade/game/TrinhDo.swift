// Độ khó theo trình độ người chơi (đặc tả 6.2 của anh Thực, 22/12/2026; chuyển từ nguon/trinh-do.js).
//   Màn khó (10, 15, …, 100): bản đồ và số lượt dư đổi theo nhóm. Màn nhịp (hai màn ngay trước màn khó, từ Màn 13): bớt lượt dư.
//   Sau mỗi lượt chơi xong từ Màn 6 thì chấm điểm, so với điểm kỳ vọng của đúng bản vừa chơi, rồi xếp lại nhóm.
// Số liệu ở assets/do-kho: cau-hinh.json (chỉnh được), ky-vong.json (tính theo levels.json; đổi bản đồ hay par thì phải tính lại), man-sau.json.
import Foundation

enum Nhom: String, Codable, CaseIterable {
    case hoc, pho, gioi
    var ten: String { self == .hoc ? "Đang học" : self == .pho ? "Phổ thông" : "Giỏi" }
}

/** Bản của một màn trong một lượt chơi, chốt lúc vào màn: đổi nhóm giữa chừng không đổi bản đang chơi. du: số lượt dư, kv: điểm kỳ vọng. */
struct BanChoi {
    let i: Int, map: [String], par: Int, ket: Bool, du: Int, kv: Double, ten: String
    /** Số sao bù khi lượt dư ít hơn 3: thắng đúng par chạm vẫn 3 sao, mỗi chạm thừa bớt 1 sao như màn thường. */
    var bu: Int { max(0, 3 - du) }
    /** Số sao nếu thắng khi còn con lượt: đúng số chạm ít nhất 3 sao, thừa 1 chạm 2 sao, thừa nữa 1 sao. tang: lượt được tặng (không làm tăng sao); mua thêm thì 1 sao. */
    func sao(con: Int, tang: Int, mua: Bool) -> Int { mua ? 1 : max(1, min(3, con - tang + bu)) }
}

final class TrinhDo {
    private struct CauHinh: Decodable {
        struct Nguong: Decodable { let a, hocVao, hocRa, gioiVao, gioiRa: Double; let min: Int }
        struct Nhip: Decodable { let tu_man: Int, vi_tri: [Int], du: Int, nhom: [Nhom] }
        let du_sau, du_sau_pho: Int, nguong: Nguong, nhip: Nhip
    }
    private struct KyVong: Decodable { let goc: [Double], kho0, kho1, sau, sauPho, nhip: [String: Double] }
    private struct ManSau: Decodable { let map: [String], par, ket: Int }
    private struct SoLieu { let ch: CauHinh, kv: KyVong, sau: [String: ManSau] }

    /** Một lần chấm (giữ 10 lần gần nhất để soát lỗi). */
    struct LanCham: Codable { let m: Int, ban: String, diem, ky, lech: Double }
    /** r: chỉ số (độ lệch trung bình trượt) · n: số lần đã chấm · ep: nhóm ép để thử, nil là tự chấm. */
    struct TrangThai: Codable { var r = 0.0, n = 0, nhom = Nhom.pho, ep: Nhom?, ls = [LanCham]() }

    static let TANG = 2          // số lượt tặng khi đã thua màn này nhiều lần
    private static let KEY = "td"
    private let levels: [LevelData]
    private let sl: SoLieu?
    private(set) var st: TrangThai

    init(_ levels: [LevelData]) {
        self.levels = levels
        func doc<T: Decodable>(_ f: String) -> T? { Res.data("do-kho/\(f).json").flatMap { try? JSONDecoder().decode(T.self, from: $0) } }
        if let c: CauHinh = doc("cau-hinh"), let k: KyVong = doc("ky-vong"), let s: [String: ManSau] = doc("man-sau") { sl = SoLieu(ch: c, kv: k, sau: s) } else { sl = nil }
        assert(sl != nil && sl!.kv.goc.count == levels.count, "assets/do-kho thiếu hoặc sai")
        st = Prefs.string(TrinhDo.KEY).flatMap { $0.data(using: .utf8) }.flatMap { try? JSONDecoder().decode(TrangThai.self, from: $0) } ?? TrangThai()
    }
    private func luu() { if let d = try? JSONEncoder().encode(st) { Prefs.set(TrinhDo.KEY, String(decoding: d, as: UTF8.self)) } }

    var nhom: Nhom {
        #if DEBUG
        if let e = UserDefaults.standard.string(forKey: "nhom").flatMap({ Nhom(rawValue: $0) }) ?? st.ep { return e }   // -nhom hoc|pho|gioi: ép nhóm cho lần chạy này
        #endif
        return st.nhom
    }

    // ---------- bản chơi ----------
    static func kho(_ i: Int) -> Bool { i >= 9 && i < 100 && (i + 1) % 5 == 0 }
    func laNhip(_ i: Int) -> Bool {
        guard let n = sl?.ch.nhip, i + 1 >= n.tu_man, !TrinhDo.kho(i) else { return false }
        return n.vi_tri.contains((i + 1 - 10) % 5)
    }
    /** Bản sẽ chơi ở màn i theo nhóm lúc này. Gọi mỗi lần bắt đầu lượt chơi rồi giữ nguyên tới hết lượt. */
    func chot(_ i: Int) -> BanChoi {
        let b = levels[i], g = nhom, k = String(i)
        func goc(_ du: Int, _ kv: Double?, _ ten: String) -> BanChoi { BanChoi(i: i, map: b.map, par: b.par, ket: b.ket, du: du, kv: kv ?? 0, ten: ten) }
        guard let s = sl else { return goc(3, nil, "thường") }
        if !TrinhDo.kho(i) {
            if laNhip(i) && s.ch.nhip.nhom.contains(g) { return goc(s.ch.nhip.du, s.kv.nhip[k], "nhịp +\(s.ch.nhip.du)") }
            return goc(3, i < s.kv.goc.count ? s.kv.goc[i] : nil, "thường")
        }
        if g == .hoc { return goc(1, s.kv.kho1[k], "gốc +1") }
        guard let m = s.sau[k] else { return goc(0, s.kv.kho0[k], "gốc +0") }   // Màn 30, 40, 70, 90
        let du = g == .gioi ? s.ch.du_sau : s.ch.du_sau_pho
        return BanChoi(i: i, map: m.map, par: m.par, ket: m.ket == 1, du: du, kv: (g == .gioi ? s.kv.sau : s.kv.sauPho)[k] ?? 0, ten: "sâu +\(du)")
    }

    // ---------- chấm ----------
    static func diem(cham: Int, par: Int, goi: Int) -> Double { max(0.2, min(1, 1 - 0.12 * Double(max(0, cham - par)) - 0.25 * Double(goi))) }
    func thang(_ b: BanChoi, cham taps: Int, goi: Int) { cham(b, TrinhDo.diem(cham: taps, par: b.par, goi: goi)) }
    func thua(_ b: BanChoi) { cham(b, 0) }
    private func cham(_ b: BanChoi, _ diem: Double) {
        guard let ng = sl?.ch.nguong, b.i >= 5, b.i < 100, !levels[b.i].tay else { return }
        let lech = diem - b.kv
        st.r = st.n > 0 ? st.r * (1 - ng.a) + lech * ng.a : lech
        st.n += 1
        st.ls = Array(([LanCham(m: b.i + 1, ban: b.ten, diem: diem, ky: b.kv, lech: lech)] + st.ls).prefix(10))
        st.nhom = xep(st.r, st.n, st.nhom)
        luu()
    }
    /** Mốc vào và mốc ra khác nhau để nhóm không nhảy qua lại. */
    func xep(_ r: Double, _ n: Int, _ g: Nhom) -> Nhom {
        guard let ng = sl?.ch.nguong, n >= ng.min else { return .pho }
        switch g {
        case .hoc: return r >= ng.hocRa ? (r >= ng.gioiVao ? .gioi : .pho) : .hoc
        case .gioi: return r < ng.gioiRa ? (r <= ng.hocVao ? .hoc : .pho) : .gioi
        case .pho: return r <= ng.hocVao ? .hoc : r >= ng.gioiVao ? .gioi : .pho
        }
    }

    // ---------- trợ giúp: nhóm Đang học được giúp sớm hơn ----------
    /** Thua màn này bao nhiêu lần thì các lượt sau được thêm TANG lượt. */
    var thuaTang: Int { nhom == .hoc ? 2 : 3 }
    /** Cứ thua bao nhiêu lần thì tặng 1 gợi ý. */
    var moiGoi: Int { nhom == .hoc ? 1 : 2 }
    /** Nút Gợi ý tự lắc sau bao nhiêu lần vướng mạng nhện hoặc kẹt / sau bao nhiêu giây đứng yên. */
    var khoLac: Int { nhom == .hoc ? 1 : 2 }
    var yenLac: Double { nhom == .hoc ? 8 : 15 }

    /** Xoá tiến trình: chấm lại từ đầu, giữ nhóm đang ép thử. */
    func xoa() { st = TrangThai(ep: st.ep); luu() }
    #if DEBUG
    /** Hàng "Trình độ" trong Cài đặt › Chơi thử: Tự chấm → Đang học → Phổ thông → Giỏi. */
    func doiEp() { let v: [Nhom?] = [nil, .hoc, .pho, .gioi]; st.ep = v[(v.firstIndex(of: st.ep)! + 1) % v.count]; luu() }
    var nhan: String {
        if let e = st.ep { return "\(e.ten) (ép thử)" }
        return "\(st.nhom.ten) · \(st.n) lượt · " + (st.r < 0 ? "−" : "+") + String(format: "%.2f", abs(st.r)).replacingOccurrences(of: ".", with: ",")
    }
    #endif
}

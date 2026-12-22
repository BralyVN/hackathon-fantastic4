// Độ khó theo trình độ người chơi (đặc tả 6.2 của anh Thực, 22/12/2026; chuyển từ nguon/trinh-do.js).
//   Màn khó (10, 15, …, 100): nhóm Phổ thông và Giỏi chơi bản đồ sâu hơn, nhóm Đang học chơi bản đồ gốc.
//   Số lượt ở mọi màn, mọi nhóm: số chạm ít nhất (chấm tròn) + 3 (ba sao). Trừ hết chấm mới trừ tới sao, hết sao là thua, thắng còn mấy sao thì được bấy nhiêu
//   (anh Khải chốt 23/12/2026; đặc tả gốc cho một số màn ít hơn 3 lượt dư nên 3 sao tắt cùng lúc khi thua).
//   Sau mỗi lượt chơi xong từ Màn 6 thì chấm điểm, so với điểm kỳ vọng của đúng bản vừa chơi, rồi xếp lại nhóm.
// Số liệu ở assets/do-kho: cau-hinh.json (chỉnh được), ky-vong.json (tính theo levels.json và luật bay trong Engine; đổi bản đồ, par hay luật thì phải tính lại. Màn 89 công thức gốc ra 0 vì không tính nút Lùi lại, nên đặt 0,502 theo mô hình có báo kẹt), man-sau.json.
import Foundation

enum Nhom: String, Codable, CaseIterable {
    case hoc, pho, gioi
}

/** Bản của một màn trong một lượt chơi, chốt lúc vào màn: đổi nhóm giữa chừng không đổi bản đang chơi. kv: điểm kỳ vọng. */
struct BanChoi {
    let i: Int, map: [String], par: Int, ket: Bool, kv: Double, ten: String
    /** Số lượt dư = 3 sao: ba lượt cuối của thanh lượt, mỗi sao là một lượt thật. */
    static let DU = 3
    /** Số sao nếu thắng khi còn con lượt (thắng ở đúng lượt cuối vẫn được 1 sao). Lượt mua hay được tặng là chấm tròn thêm vào, nên không làm sao tắt sớm. */
    func sao(con: Int) -> Int { max(1, min(BanChoi.DU, con)) }
}

final class TrinhDo {
    private struct CauHinh: Decodable {
        struct Nguong: Decodable { let a, hocVao, hocRa, gioiVao, gioiRa: Double; let min: Int }
        let nguong: Nguong
    }
    private struct KyVong: Decodable { let goc: [Double], sau: [String: Double] }
    private struct ManSau: Decodable { let map: [String], par, ket: Int }
    private struct SoLieu { let ch: CauHinh, kv: KyVong, sau: [String: ManSau] }

    /** Một lần chấm (giữ 10 lần gần nhất để soát lỗi). */
    struct LanCham: Codable { let m: Int, ban: String, diem, ky, lech: Double }
    /** r: chỉ số (độ lệch trung bình trượt) · n: số lần đã chấm. */
    struct TrangThai: Codable { var r = 0.0, n = 0, nhom = Nhom.pho, ls = [LanCham]() }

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
        if let e = UserDefaults.standard.string(forKey: "nhom").flatMap({ Nhom(rawValue: $0) }) { return e }   // -nhom hoc|pho|gioi: ép nhóm cho lần chạy này
        #endif
        return st.nhom
    }

    // ---------- bản chơi ----------
    static func kho(_ i: Int) -> Bool { i >= 9 && i < 100 && (i + 1) % 5 == 0 }
    /** Bản sẽ chơi ở màn i theo nhóm lúc này. Gọi mỗi lần bắt đầu lượt chơi rồi giữ nguyên tới hết lượt. */
    func chot(_ i: Int) -> BanChoi {
        let b = levels[i], k = String(i)
        // Màn 30, 40, 70, 90 không có bản sâu: mọi nhóm chơi bản gốc
        if TrinhDo.kho(i), nhom != .hoc, let m = sl?.sau[k] {
            return BanChoi(i: i, map: m.map, par: m.par, ket: m.ket == 1, kv: sl?.kv.sau[k] ?? 0, ten: "sâu")
        }
        return BanChoi(i: i, map: b.map, par: b.par, ket: b.ket, kv: sl?.kv.goc[safe: i] ?? 0, ten: TrinhDo.kho(i) ? "gốc" : "thường")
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
}

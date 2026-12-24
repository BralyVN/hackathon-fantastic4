// Đồ dùng chung: đọc file trong assets/, JSON có thể sửa tại chỗ (thay org.json của bản Android), lưu máy, màu, tỉ lệ thiết kế.
import UIKit

/** Thư mục assets/ chép nguyên từ app Android (app/src/main/assets). */
enum Res {
    static let root: URL = Bundle.main.url(forResource: "assets", withExtension: nil)!
    static func url(_ path: String) -> URL { root.appendingPathComponent(path) }
    static func data(_ path: String) -> Data? { try? Data(contentsOf: url(path)) }
    static func text(_ path: String) -> String? { data(path).flatMap { String(data: $0, encoding: .utf8) } }
    static func json(_ path: String) -> Any? { data(path).flatMap { try? JSONSerialization.jsonObject(with: $0) } }
    static func image(_ path: String) -> UIImage? { data(path).flatMap { UIImage(data: $0) } }
    static func list(_ dir: String) -> [String] { (try? FileManager.default.contentsOfDirectory(atPath: url(dir).path)) ?? [] }
}

/** Object JSON sửa được tại chỗ, giữ kiểu tham chiếu như JSONObject của Android (đối tượng con cũng là JObj). */
final class JObj {
    private(set) var d: [String: Any] = [:]
    init() {}
    init(_ raw: [String: Any]) { for (k, v) in raw { d[k] = JObj.wrap(v) } }
    convenience init(text: String?) {
        if let t = text, let data = t.data(using: .utf8), let o = try? JSONSerialization.jsonObject(with: data) as? [String: Any] { self.init(o) } else { self.init() }
    }
    private static func wrap(_ v: Any) -> Any {
        if let o = v as? [String: Any] { return JObj(o) }
        if let a = v as? [Any] { return a.map { wrap($0) } }
        return v
    }
    private static func unwrap(_ v: Any) -> Any {
        if let o = v as? JObj { return o.raw }
        if let a = v as? [Any] { return a.map { unwrap($0) } }
        return v
    }
    var raw: [String: Any] { d.mapValues { JObj.unwrap($0) } }
    var keys: [String] { Array(d.keys) }
    var count: Int { d.count }
    func has(_ k: String) -> Bool { d[k] != nil }
    @discardableResult func put(_ k: String, _ v: Any) -> JObj { d[k] = JObj.wrap(v); return self }
    func remove(_ k: String) { d[k] = nil }
    func removeAll() { d.removeAll() }
    func opt(_ k: String) -> Any? { d[k] }
    func optInt(_ k: String, _ def: Int = 0) -> Int {
        if let n = d[k] as? NSNumber { return n.intValue }
        if let s = d[k] as? String, let n = Int(s) { return n }
        return def
    }
    func optDouble(_ k: String, _ def: Double = 0) -> Double { (d[k] as? NSNumber)?.doubleValue ?? def }
    func optBool(_ k: String, _ def: Bool = false) -> Bool { (d[k] as? NSNumber)?.boolValue ?? def }
    func optString(_ k: String, _ def: String = "") -> String {
        if let s = d[k] as? String { return s }
        if let n = d[k] as? NSNumber { return n.stringValue }
        return def
    }
    func optJ(_ k: String) -> JObj? { d[k] as? JObj }
    /** Lấy object con k, chưa có thì tạo rỗng. */
    func j(_ k: String) -> JObj { if let o = d[k] as? JObj { return o }; let o = JObj(); d[k] = o; return o }
    func optArray(_ k: String) -> [Any]? { d[k] as? [Any] }
    var text: String {
        guard let data = try? JSONSerialization.data(withJSONObject: raw), let s = String(data: data, encoding: .utf8) else { return "{}" }
        return s
    }
}

/** Lưu trong máy (thay SharedPreferences "glowparade" của bản Android). */
enum Prefs {
    #if DEBUG
    /** Bản thử -khongLuu 1: chép tiến độ sang kho tạm rồi dùng kho đó, để tự chơi đo máy mà không đụng tiến độ thật. */
    static let ud: UserDefaults = {
        let that = UserDefaults.standard, ten = "gp-khong-luu"
        guard that.integer(forKey: "khongLuu") > 0, let tam = UserDefaults(suiteName: ten) else { return that }
        tam.removePersistentDomain(forName: ten)
        // -khongLuu 2: kho tạm trống, như người vừa cài app lần đầu
        if that.integer(forKey: "khongLuu") != 2 { for (key, v) in that.dictionaryRepresentation() where key.hasPrefix("gp.") { tam.set(v, forKey: key) } }
        return tam
    }()
    #else
    static let ud = UserDefaults.standard
    #endif
    private static func k(_ key: String) -> String { "gp." + key }
    static func string(_ key: String) -> String? { ud.string(forKey: k(key)) }
    static func int(_ key: String, _ def: Int = 0) -> Int { ud.object(forKey: k(key)) == nil ? def : ud.integer(forKey: k(key)) }
    static func bool(_ key: String, _ def: Bool = false) -> Bool { ud.object(forKey: k(key)) == nil ? def : ud.bool(forKey: k(key)) }
    static func has(_ key: String) -> Bool { ud.object(forKey: k(key)) != nil }
    static func set(_ key: String, _ v: Any?) { ud.set(v, forKey: k(key)) }
}

/** Màu viết dạng số 0xRRGGBB (hoặc 0xAARRGGBB với argb) như bản Android. */
extension UIColor {
    convenience init(rgb: Int, a: CGFloat = 1) {
        self.init(red: CGFloat((rgb >> 16) & 0xff) / 255, green: CGFloat((rgb >> 8) & 0xff) / 255, blue: CGFloat(rgb & 0xff) / 255, alpha: a)
    }
    convenience init(argb: UInt32) {
        self.init(red: CGFloat((argb >> 16) & 0xff) / 255, green: CGFloat((argb >> 8) & 0xff) / 255, blue: CGFloat(argb & 0xff) / 255, alpha: CGFloat((argb >> 24) & 0xff) / 255)
    }
    convenience init(_ r: Int, _ g: Int, _ b: Int, _ a: Int = 255) {
        self.init(red: CGFloat(r) / 255, green: CGFloat(g) / 255, blue: CGFloat(b) / 255, alpha: CGFloat(a) / 255)
    }
    /** "#RRGGBB" hoặc "#AARRGGBB" (kiểu Color.parseColor của Android). */
    convenience init(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespaces); if s.hasPrefix("#") { s.removeFirst() }
        let v = UInt32(s, radix: 16) ?? 0
        if s.count == 8 { self.init(argb: v) } else { self.init(argb: 0xFF00_0000 | v) }
    }
}

/** Tỉ lệ thiết kế: khung Figma 390×844 điểm luôn vừa màn hình (như attachBaseContext của MainActivity bản Android). */
enum Dp {
    static var k: CGFloat = 1
    /** Hệ số cho các số đo cố định theo điểm (phím, thanh sao, chấm…): iPhone giữ nguyên 1, iPad phóng theo màn. */
    private(set) static var may: CGFloat = 1
    /** Cỡ cửa sổ của app (iPhone: cả màn hình; iPad có thể nhỏ hơn màn hình). */
    private(set) static var man = UIScreen.main.bounds.size
    static func update(_ size: CGSize) {
        man = size
        k = max(0.75, min(size.width / 390, size.height / 844))
        may = k > 1.2 ? k : 1
    }
    /** Bề ngang cảnh vẽ sẵn theo khung điện thoại: iPad giữ đúng dáng (tối đa 0,58 chiều cao), phần dư hai bên nối bằng ảnh lật gương. */
    static let GIAN: CGFloat = 1.6   // ảnh lật gương giãn ngang để không lộ trăng, nhà chim thứ hai ở mép
    static func rongCanh(_ s: CGSize) -> CGFloat { may > 1 ? min(s.width, ceil(s.height * 0.58)) : s.width }
}
/** Đổi số đo thiết kế (dp) ra điểm iOS. */
@inline(__always) func dp(_ v: CGFloat) -> CGFloat { v * Dp.k }
/** Số đo cố định theo điểm trên iPhone, phóng theo màn trên iPad. */
@inline(__always) func px(_ v: CGFloat) -> CGFloat { v * Dp.may }

extension Comparable {
    func clamped(_ a: Self, _ b: Self) -> Self { min(max(self, a), b) }
}

/** Đồng hồ tính bằng giây (thay SystemClock). */
@inline(__always) func now() -> Double { CACurrentMediaTime() }

/** Hẹn giờ trên luồng chính (thay postDelayed). */
func after(_ s: Double, _ f: @escaping () -> Void) { DispatchQueue.main.asyncAfter(deadline: .now() + s, execute: f) }

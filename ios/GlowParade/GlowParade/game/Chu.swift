// Toàn bộ chữ trong game (assets/chu.json): en, vi, es, fr, hi — dùng chung với app Android.
// T("khoa", ["n": 3]): {n} là chỗ điền số; {n|a|b} chọn a khi n = 1, b khi khác.
import Foundation

enum Chu {
    private static var all: [String: Any] = [:]
    private(set) static var tenGame = "Glow Parade: Maze Puzzle"
    /** [mã, tên] các ngôn ngữ có trong game. */
    private(set) static var ngus: [(String, String)] = []
    private(set) static var ngu = "en"
    static var daChon: Bool { Prefs.has("ngu") }

    static func initOnce() {
        if !all.isEmpty { return }
        guard let o = Res.json("chu.json") as? [String: Any] else { return }
        tenGame = o["ten"] as? String ?? tenGame
        ngus = (o["ngu"] as? [[String]] ?? []).map { ($0[0], $0[1]) }
        all = o["chu"] as? [String: Any] ?? [:]
        if let m = Prefs.string("ngu"), all[m] != nil { ngu = m } else { ngu = "en" }
    }

    static func chon(_ m: String) {
        guard all[m] != nil else { return }
        ngu = m; Prefs.set("ngu", m)
    }

    static func raw(_ k: String) -> Any? { (all[ngu] as? [String: Any])?[k] ?? (all["en"] as? [String: Any])?[k] }
    /** Phần tử thứ i của danh sách k. */
    static func at(_ k: String, _ i: Int) -> String { ((raw(k) as? [Any])?[safe: i] as? String) ?? "" }
    /** Mục con q của bảng k. */
    static func sub(_ k: String, _ q: String) -> String { ((raw(k) as? [String: Any])?[q] as? String) ?? q }

    private static let PLURAL = try! NSRegularExpression(pattern: "\\{(\\w+)\\|([^|}]*)\\|([^}]*)\\}")
    private static let SLOT = try! NSRegularExpression(pattern: "\\{(\\w+)\\}")

    static func T(_ k: String, _ v: [String: Any] = [:]) -> String { fill(raw(k) as? String ?? k, v) }

    static func fill(_ s: String, _ v: [String: Any]) -> String {
        func rep(_ re: NSRegularExpression, _ s: String, _ f: ([String]) -> String) -> String {
            let ns = s as NSString
            var out = ""; var last = 0
            for m in re.matches(in: s, range: NSRange(location: 0, length: ns.length)) {
                out += ns.substring(with: NSRange(location: last, length: m.range.location - last))
                out += f((0..<m.numberOfRanges).map { m.range(at: $0).location == NSNotFound ? "" : ns.substring(with: m.range(at: $0)) })
                last = m.range.location + m.range.length
            }
            return out + ns.substring(from: last)
        }
        let a = rep(PLURAL, s) { g in
            let x = v[g[1]].map { "\($0)" }.flatMap { Double($0) }
            return x == 1 ? g[2] : g[3]
        }
        return rep(SLOT, a) { g in v[g[1]].map { "\($0)" } ?? "" }
    }
}

extension Array {
    subscript(safe i: Int) -> Element? { i >= 0 && i < count ? self[i] : nil }
}

// 5 chủ đề × 20 màn (Khu vườn, Bãi biển, Xứ kẹo, Rừng nấm, Ốc đảo) — thế giới 0, 2, 4, 6, 8 trong bảng 10 thế giới của game/Theme.kt.
import UIKit

struct World {
    /** Hệ số nhân RGB cho bản đêm của mặt đất, lối đi, cây, hàng bụi chân trời. */
    let dat: [CGFloat], duong: [CGFloat], cay: [CGFloat]
    /** 3 màu trời từ trên xuống, màu dãy đồi. */
    let troi: [UIColor], doi: UIColor
    let bui: [CGFloat]
    /** Loại hạt bay trong không khí. */
    let khi: String
}

enum Theme {
    private static func t(_ a: String, _ b: String, _ c: String) -> [UIColor] { [UIColor(hex: a), UIColor(hex: b), UIColor(hex: c)] }
    static let WORLDS: [World] = [
        World(dat: [0.25, 0.47, 0.54], duong: [0.58, 0.53, 0.68], cay: [0.62, 0.70, 0.86], troi: t("#0B1038", "#1B2170", "#3A3A9A"), doi: UIColor(hex: "#3B2F86"), bui: [0.24, 0.46, 0.54], khi: "bui"),
        World(dat: [0.46, 0.42, 0.50], duong: [0.62, 0.54, 0.62], cay: [0.74, 0.68, 0.74], troi: t("#120B33", "#3A1E5E", "#8A4468"), doi: UIColor(hex: "#5A2E5C"), bui: [0.52, 0.44, 0.50], khi: "rom"),
        World(dat: [0.60, 0.54, 0.60], duong: [0.56, 0.56, 0.74], cay: [0.60, 0.74, 0.86], troi: t("#071A3E", "#123F78", "#2C7C9E"), doi: UIColor(hex: "#1D5C7E"), bui: [0.34, 0.60, 0.66], khi: "gio"),
        World(dat: [0.62, 0.69, 0.88], duong: [0.50, 0.53, 0.74], cay: [0.80, 0.87, 1.00], troi: t("#0A1440", "#20367E", "#5271B4"), doi: UIColor(hex: "#3F5C9C"), bui: [0.74, 0.83, 0.98], khi: "tuyet"),
        World(dat: [0.62, 0.44, 0.64], duong: [0.62, 0.52, 0.72], cay: [0.78, 0.64, 0.84], troi: t("#1D0B3E", "#572075", "#B04A97"), doi: UIColor(hex: "#7C3486"), bui: [0.62, 0.42, 0.66], khi: "canh"),
        World(dat: [0.46, 0.38, 0.52], duong: [0.62, 0.56, 0.70], cay: [0.66, 0.70, 0.92], troi: t("#150F3A", "#33286E", "#6A4F92"), doi: UIColor(hex: "#4A3B82"), bui: [0.40, 0.46, 0.76], khi: "bui"),
        World(dat: [0.24, 0.40, 0.50], duong: [0.54, 0.54, 0.66], cay: [0.66, 0.60, 0.90], troi: t("#081533", "#13365A", "#2B6C78"), doi: UIColor(hex: "#1E4B66"), bui: [0.34, 0.34, 0.62], khi: "baotu"),
        World(dat: [0.26, 0.48, 0.62], duong: [0.56, 0.62, 0.74], cay: [0.64, 0.78, 0.80], troi: t("#061A38", "#0F4A6C", "#3B8F9A"), doi: UIColor(hex: "#1C6478"), bui: [0.26, 0.56, 0.58], khi: "bot"),
        World(dat: [0.60, 0.48, 0.50], duong: [0.62, 0.55, 0.64], cay: [0.68, 0.76, 0.70], troi: t("#1A0F36", "#54285C", "#BE6A58"), doi: UIColor(hex: "#7A3E56"), bui: [0.46, 0.50, 0.44], khi: "gio"),
        World(dat: [0.44, 0.44, 0.72], duong: [0.58, 0.58, 0.80], cay: [0.70, 0.70, 0.96], troi: t("#070722", "#1A1650", "#463A94"), doi: UIColor(hex: "#39308A"), bui: [0.52, 0.50, 0.86], khi: "sao"),
    ]
    /** Chủ đề của màn li: thế giới 0, 2, 4, 6, 8. */
    static func so(_ li: Int) -> Int { 2 * ((li / 20) % 5) }
    /** Ảnh nhà của chủ đề w. */
    static func nha(_ w: Int) -> String { w == 0 ? "nha" : "nha\(w)" }
    static func of(_ li: Int) -> World { WORLDS[so(li)] }
}

/** Số ngẫu nhiên có hạt giống (để cây mọc đúng chỗ mỗi lần vào màn). */
struct Rnd {
    private var s: UInt32
    init(_ seed: Int) { s = UInt32(truncatingIfNeeded: seed &* 2654435761 &+ 1013904223) | 1 }
    mutating func f() -> CGFloat {
        s ^= s << 13; s ^= s >> 17; s ^= s << 5
        return CGFloat(s % 100000) / 100000
    }
}

extension UIColor {
    /** Nhân từng kênh màu với m (LightingColorFilter của Android). */
    static func mul(_ m: [CGFloat]) -> UIColor { UIColor(red: min(1, m[0]), green: min(1, m[1]), blue: min(1, m[2]), alpha: 1) }
}

#if DEBUG
import UIKit

/** Quay video cho bảng Luật chơi (chỉ bản Debug): `-quay <khoá>`.
 *  Năm bài đầu ("1"…"5") tự chơi đúng Màn 1–5 theo bàn tay; các luật sau chơi trên màn mini dưới đây, để video không lộ lời giải của màn thật.
 *  Ẩn thanh trên, bong bóng chữ và chữ khen nên video dùng chung cho mọi ngôn ngữ. Trước và sau đoạn cần lấy, màn hình phủ hồng cánh sen
 *  để công cụ cắt nhận ra đầu và cuối. */
enum QuayLuat {
    static let khoa = UserDefaults.standard.string(forKey: "quay") ?? ""
    static var bat: Bool { !khoa.isEmpty }
    struct Mini { let li: Int; let map: [String]; let cham: [Int] }
    /** li: màn mượn phông nền (đếm từ 0); cham: thứ tự đèn cần chạm (đánh số theo hàng, từ trái sang). */
    static let MINI: [String: Mini] = [
        "gio": Mini(li: 30, map: ["###E###", "#r...b#", "#.###.#", "#.###.#", "#.###.#", "#B###R#", "#######", "~", "1,1,2"], cham: [0, 1]),
        "mui": Mini(li: 40, map: ["###E###", "#....r#", "#.###v#", "#.###.#", "#.###v#", "#....R#", "#######"], cham: [0]),
        "cong": Mini(li: 50, map: ["###E###", "#b...r#", "#.###=#", "#r###.#", "#.###B#", "#R#####", "#######", "~", "1,3,n"], cham: [2, 0, 1]),
        "vong": Mini(li: 60, map: ["###E###", "#....r#", "#.###.#", "#@###b#", "#######", "#@.B.R#", "#######"], cham: [1, 0]),
        "tach": Mini(li: 70, map: ["###E###", "#....r#", "#.###y#", "#.#####", "#..4.o#", "###.###", "###O###", "#######"], cham: [2, 0, 1]),
        "nen": Mini(li: 80, map: ["###E###", "#....r#", "#.#####", "#r#####", "#.....#", "#####R#", "#######", "~", "1,3,c"], cham: [1, 0]),
    ]
    static var mini: Mini? { MINI[khoa] }
    static var man: Int { mini.map { $0.li + 1 } ?? Int(khoa) ?? 0 }
    static let che: UIView = { let v = UIView(); v.backgroundColor = UIColor(red: 1, green: 0, blue: 1, alpha: 1); v.isUserInteractionEnabled = false; return v }()
}
#endif

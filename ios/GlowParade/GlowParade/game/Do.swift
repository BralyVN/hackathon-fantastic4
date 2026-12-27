import UIKit
#if canImport(FirebaseCrashlytics)
import FirebaseCrashlytics
#endif

/**
 Đo hành vi người chơi theo kế hoạch đo (docs/tracking-plan.md, PO duyệt P0 ngày 18/12/2026) — bản iOS của track/Do.kt.
 Tên sự kiện và tham số giữ đúng như Android để số liệu hai nền tảng gộp chung một bảng.
 Mọi sự kiện đi qua Do.su(): bản Debug in ra console ("[Do] ..."); app có Firebase (FirebaseAnalytics + GoogleService-Info.plist)
 thì gửi lên Firebase Analytics. Firebase được gọi qua runtime ObjC: build chưa có Firebase vẫn chạy, chỉ không gửi đi.
 Crashlytics (báo lỗi văng app) khởi động cùng FirebaseApp.configure(); mỗi báo cáo kèm level đang chơi, màn hình đang mở và ngôn ngữ.
 Repo public: không đưa GoogleService-Info.plist vào repo.
 */
enum Do {
    private static let ud = Prefs.ud
    private static var debug: Bool = {
        #if DEBUG
        return true
        #else
        return false
        #endif
    }()
    /** Sự kiện vừa bắn (để bản Debug soát lại). */
    private(set) static var gan: [(String, [String: Any])] = []
    private static var daInit = false

    static func initDo() {
        if daInit { return }
        daInit = true
        if choGui { batFirebase() }
        if debug { print("[Do] Firebase: " + (fb != nil ? "bật" : !daHoi ? "chưa hỏi người chơi" : !choGui ? "người chơi tắt gửi số liệu" : "chưa có Firebase/GoogleService-Info.plist, chỉ ghi console")) }
        nguoi("tester", debug ? "1" : "0")
        if ud.object(forKey: "do_t_mo") == nil { ud.set(Date().timeIntervalSince1970, forKey: "do_t_mo") }
    }
    /** Nơi gửi: nil khi chưa có Firebase, chưa có file cấu hình hoặc người chơi chưa đồng ý gửi số liệu. */
    private static var fb: NSObject.Type? { daCauHinh && choGui ? NSClassFromString("FIRAnalytics") as? NSObject.Type : nil }

    // ---------- người chơi cho gửi số liệu hay không ----------
    /**
     Khoá của phần xin đồng ý gửi số liệu. Đang TẮT (anh Khải chốt 22/12/2026): không hỏi, không có công tắc trong Cài đặt, app luôn gửi số liệu.
     Đổi thành true là bật cả hai (App Review 5.1.1(ii): được đồng ý rồi mới thu, và phải có chỗ rút lại):
     bảng hỏi lúc mở app lần đầu (GameController.hoiSoLieu) và công tắc "Gửi số liệu chơi" trong Cài đặt.
     */
    static let XIN_DONG_Y = false
    /** Người chơi đã trả lời chưa. */
    static var daHoi: Bool { !XIN_DONG_Y || Prefs.has("so_lieu") }
    /** Người chơi đồng ý gửi số liệu. Chưa hỏi thì coi như chưa đồng ý. */
    static var choGui: Bool { !XIN_DONG_Y || Prefs.bool("so_lieu", false) }
    /** Sự kiện xảy ra trước khi người chơi trả lời: chỉ giữ trong bộ nhớ, đồng ý thì gửi, từ chối thì xoá. */
    private static var cho: [(String, [String: Any])] = []
    /** Thuộc tính người chơi của lần mở này, để đặt lại khi được đồng ý. */
    private static var tt: [String: String?] = [:]
    /** Từ chối hoặc tắt: ngừng gửi ngay, lần mở app sau không khởi động Firebase. Đồng ý hoặc bật lại: gửi từ lúc đó. */
    static func datChoGui(_ b: Bool) {
        let giu = cho; cho = []
        Prefs.set("so_lieu", b)
        if b { batFirebase() }
        if daCauHinh, let f = NSClassFromString("FIRAnalytics") {
            let sel = NSSelectorFromString("setAnalyticsCollectionEnabled:")
            if let m = class_getClassMethod(f, sel) {
                unsafeBitCast(method_getImplementation(m), to: (@convention(c) (AnyClass, Selector, ObjCBool) -> Void).self)(f, sel, ObjCBool(b))
            }
        }
        #if canImport(FirebaseCrashlytics)
        if daCauHinh { Crashlytics.crashlytics().setCrashlyticsCollectionEnabled(b) }
        #endif
        if debug { print("[Do] gửi số liệu: \(b ? "bật, gửi \(giu.count) sự kiện đang giữ" : "tắt, bỏ \(giu.count) sự kiện đang giữ")") }
        if b { for (k, v) in tt { guiNguoi(k, v) }; for (ten, m) in giu { gui(ten, m) } }
    }
    private static var daCauHinh = false
    /** FirebaseApp.configure() nếu có Firebase và có file cấu hình. */
    private static func batFirebase() {
        if daCauHinh { return }
        guard let app = NSClassFromString("FIRApp") as? NSObject.Type,
              Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil else { return }
        let sel = NSSelectorFromString("configure")
        if app.responds(to: sel) { app.perform(sel); daCauHinh = true }
    }
    /** Ghi kèm vào báo cáo lỗi văng app: tình trạng lúc văng. Không có Firebase thì bỏ qua. */
    static func khiVang(_ k: String, _ v: Any) {
        #if canImport(FirebaseCrashlytics)
        if daCauHinh && choGui { Crashlytics.crashlytics().setCustomValue(v, forKey: k) }
        #endif
    }
    /** Lúc mở app lần đầu (giây kể từ 1970). */
    static func tMo() -> TimeInterval { ud.object(forKey: "do_t_mo") as? TimeInterval ?? Date().timeIntervalSince1970 }

    /** Bắn sự kiện name với các tham số (bỏ qua giá trị nil). Bool ghi 0/1, chuỗi cắt 100 ký tự. */
    static func su(_ name: String, _ p: KeyValuePairs<String, Any?> = [:]) {
        var m = [String: Any](); var thuTu: [String] = []
        for (k, v) in p {
            guard let v = v else { continue }
            let g: Any
            switch v {
            case let b as Bool: g = b ? 1 : 0
            case let i as Int: g = i
            case let d as Double: g = d
            case let f as CGFloat: g = Double(f)
            case let f as Float: g = Double(f)
            default: g = String(String(describing: v).prefix(100))
            }
            m[k] = g; thuTu.append(k)
        }
        gan.append((name, m)); if gan.count > 50 { gan.removeFirst() }
        if debug { print("[Do] \(name) {" + thuTu.map { "\($0)=\(m[$0]!)" }.joined(separator: ", ") + "}") }
        #if DEBUG
        if name == "game_open" || name == "notification_open" { NSLog("[Do] %@ %@", name, "\(m)") }   // print mất khi app được mở từ thông báo, nhật ký hệ thống thì còn
        #endif
        if name == "level_start", let i = m["level"] { khiVang("level", i) }
        #if canImport(FirebaseCrashlytics)
        if daCauHinh && choGui { Crashlytics.crashlytics().log(name) }   // các sự kiện ngay trước lúc văng
        #endif
        if daHoi { gui(name, m) } else if cho.count < 100 { cho.append((name, m)) }
    }
    private static func gui(_ name: String, _ m: [String: Any]) {
        guard let f = fb else { return }
        let sel = NSSelectorFromString("logEventWithName:parameters:")
        if f.responds(to: sel) { f.perform(sel, with: name, with: m as NSDictionary) }
    }

    /** Thuộc tính người chơi (gắn vào mọi sự kiện sau đó). */
    static func nguoi(_ k: String, _ v: String?) {
        if debug { print("[Do] user_property \(k)=\(v ?? "nil")") }
        tt.updateValue(v, forKey: k)
        if k == "app_language", let v = v { khiVang(k, v) }
        guiNguoi(k, v)
    }
    private static func guiNguoi(_ k: String, _ v: String?) {
        guard let f = fb else { return }
        let sel = NSSelectorFromString("setUserPropertyString:forName:")
        if f.responds(to: sel) { f.perform(sel, with: v as NSString?, with: k as NSString) }
    }

    /** screen_view: màn hình đang mở. Không ghi lại nếu vẫn là màn hình đó. */
    private static var manNay: String?
    static func man(_ ten: String) {
        if ten == manNay { return }
        manNay = ten
        khiVang("screen", ten)
        su("screen_view", ["screen_name": ten, "screen_class": ten])
    }

    // ---------- đếm lưu trong máy ----------
    /** Tăng bộ đếm k và trả số mới (ví dụ số lần vào một màn từ khi cài). */
    @discardableResult static func dem(_ k: String) -> Int { let n = ud.integer(forKey: "do_" + k) + 1; ud.set(n, forKey: "do_" + k); return n }
    /** Cờ một lần: lần đầu gọi trả true. */
    static func lanDau(_ k: String) -> Bool { if ud.bool(forKey: "do1_" + k) { return false }; ud.set(true, forKey: "do1_" + k); return true }

    /** ram_class: lt3, 3to4, gt4 (GB). */
    static func ramClass() -> String {
        let gb = Double(ProcessInfo.processInfo.physicalMemory) / 1_073_741_824.0
        return gb < 3 ? "lt3" : gb <= 4.2 ? "3to4" : "gt4"
    }
}

/** Ghi ra console khi chạy thử; bản phát hành không ghi gì. */
func ghiLoi(_ s: @autoclosure () -> String) {
    #if DEBUG
    print(s())
    #endif
}

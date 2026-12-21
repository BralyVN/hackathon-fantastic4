// App iOS Glow Parade: Maze Puzzle, viết lại bằng Swift theo logic app Android (Kotlin).
// Màn chơi: game/GameView.swift (vẽ) + game/Engine.swift (luật). Khu vườn: ui/Garden*.swift. Cài đặt: ui/CaiDat.swift.
// GameController (ui/GameController.swift) dựng thanh trên / dưới, thẻ thắng / thua, lớp phủ, rung, âm thanh.
import UIKit
import AVFoundation

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        // ảnh màn tải giải nén sẵn ở luồng nền, song song với phần dựng giao diện
        DispatchQueue.global(qos: .userInteractive).async { _ = ManTai.ANH }
        // phát tiếng cả khi máy gạt im lặng; không tắt nhạc của app khác.
        // Bật phiên âm thanh mất 0,3–0,5 giây trên iPhone XS nên làm ở luồng nền, không chặn khung đầu.
        DispatchQueue.global(qos: .userInitiated).async {
            try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try? AVAudioSession.sharedInstance().setActive(true)
        }
        return true
    }
    func application(_ application: UIApplication, configurationForConnecting s: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let c = UISceneConfiguration(name: "Default", sessionRole: s.role); c.delegateClass = SceneDelegate.self; return c
    }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let ws = scene as? UIWindowScene else { return }
        let w = UIWindow(windowScene: ws)
        w.backgroundColor = Ui.NIGHT
        w.rootViewController = GameController()
        w.makeKeyAndVisible()
        window = w
    }
    func sceneWillResignActive(_ scene: UIScene) { (window?.rootViewController as? GameController)?.vaoNen() }
    func sceneDidBecomeActive(_ scene: UIScene) {
        try? AVAudioSession.sharedInstance().setActive(true)
        (window?.rootViewController as? GameController)?.raNen()
    }
}

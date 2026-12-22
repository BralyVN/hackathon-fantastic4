import UIKit

#if DEBUG
/**
 Đo khi chơi lâu (chỉ bản Debug, cờ -choiDai 1): app tự chơi qua các màn; cứ 10 giây ghi một dòng vào Documents/choi-dai.txt:
 phút đã chạy · màn · khung/giây trung bình 10 s · khung chậm nhất · số khung > 25 ms · CPU của app (% một nhân, cộng mọi luồng)
 · bộ nhớ app (MB) · nhiệt của máy (bình thường / hơi nóng / nóng / rất nóng) · pin (%) · chế độ tiết kiệm pin.
 */
final class DoDai: NSObject {
    static let bat = UserDefaults.standard.integer(forKey: "choiDai") > 0
    static let shared = DoDai()
    var man: () -> Int = { 0 }
    private var link: CADisplayLink?
    private var t0: CFTimeInterval = 0, tCua: CFTimeInterval = 0, last: CFTimeInterval = 0
    private var n = 0, cham = 0, maxDt: CFTimeInterval = 0
    private var cpu0: Double = 0
    private var file: URL? { FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?.appendingPathComponent("choi-dai.txt") }

    func batDau() {
        guard DoDai.bat, link == nil else { return }
        UIApplication.shared.isIdleTimerDisabled = true
        UIDevice.current.isBatteryMonitoringEnabled = true
        if let f = file { try? "phút | màn | khung/giây | chậm nhất ms | khung >25ms | CPU % | bộ nhớ MB | nhiệt | pin % | tiết kiệm pin\n".write(to: f, atomically: true, encoding: .utf8) }
        cpu0 = DoDai.cpuGiay()
        let l = CADisplayLink(target: self, selector: #selector(nhip(_:)))
        l.add(to: .main, forMode: .common); link = l
    }

    @objc private func nhip(_ l: CADisplayLink) {
        let t = l.timestamp
        if t0 == 0 { t0 = t; tCua = t; last = t; return }
        let dt = t - last; last = t
        n += 1; maxDt = max(maxDt, dt); if dt > 0.025 { cham += 1 }
        guard t - tCua >= 10 else { return }
        let khoang = t - tCua, cpu1 = DoDai.cpuGiay()
        let cpu = (cpu1 - cpu0) / khoang * 100
        let nhiet = ["bình thường", "hơi nóng", "nóng", "rất nóng"][min(3, ProcessInfo.processInfo.thermalState.rawValue)]
        let pin = UIDevice.current.batteryLevel
        let dong = String(format: "%.1f | %d | %.1f | %.1f | %d | %.0f | %.0f | %@ | %.0f | %@\n",
                          (t - t0) / 60, man() + 1, Double(n) / khoang, maxDt * 1000, cham, cpu, DoDai.boNhoMB(), nhiet,
                          pin < 0 ? -1 : Double(pin) * 100, ProcessInfo.processInfo.isLowPowerModeEnabled ? "bật" : "tắt")
        print("choiDai", dong, terminator: "")
        if let f = file, let h = try? FileHandle(forWritingTo: f) { h.seekToEndOfFile(); h.write(dong.data(using: .utf8)!); h.closeFile() }
        tCua = t; n = 0; cham = 0; maxDt = 0; cpu0 = cpu1
    }

    /** Tổng giây CPU mà mọi luồng của app đã dùng. */
    static func cpuGiay() -> Double {
        var u = rusage(); getrusage(RUSAGE_SELF, &u)
        return Double(u.ru_utime.tv_sec) + Double(u.ru_utime.tv_usec) / 1e6 + Double(u.ru_stime.tv_sec) + Double(u.ru_stime.tv_usec) / 1e6
    }
    /** Bộ nhớ app chiếm (phys_footprint, số Xcode hiện ở thanh Memory). */
    static func boNhoMB() -> Double {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let kq = withUnsafeMutablePointer(to: &info) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) } }
        return kq == KERN_SUCCESS ? Double(info.phys_footprint) / 1_048_576 : -1
    }
}
#endif

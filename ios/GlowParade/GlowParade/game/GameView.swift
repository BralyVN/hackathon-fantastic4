// Màn chơi native: chạy luật (Engine), vẽ bằng Core Graphics, nhận chạm đèn.
// Viết lại theo logic game/GameView.kt của app Android: cùng nhịp bay (K nhịp mỗi ô, 60 nhịp/giây), cùng luật sao, lùi lại, gợi ý,
// giữ đèn xem trước đường bay, hết đốm sáng, vướng mạng nhện. Phần vẽ rút gọn: nền vẽ sẵn một lần mỗi màn, hiệu ứng nhẹ hơn.
import UIKit

/** Những gì màn chơi cần báo ra ngoài (GameController vẽ thanh trên, thẻ thắng / thua, rung). */
protocol GameHost: AnyObject {
    func hud()
    func say(_ text: String?, warn: Bool)
    func haptic(_ style: String)
    func won(_ stars: Int)
    /** Hết đốm sáng. mau: màu các đàn chưa về; thieu > 0: chỉ còn thiếu bấy nhiêu chạm; tang: lần thua này được tặng 1 gợi ý. */
    func outOfTaps(_ mau: [Int], _ thieu: Int, _ tang: Bool, _ tangDom: Bool)
    /** Thông báo ngắn nổi trên sân, tự tắt. */
    func bao(_ text: String)
    func bao(_ text: String, _ giay: Double)
    /** Tắt ngay thông báo đang hiện (người chơi vừa chạm đèn). */
    func tatBao()
    /** Hết gợi ý mà còn đường: mời đổi hạt sương lấy 1 gợi ý. */
    func doiGoiY()
    /** Đang có thẻ (bảng) mở giữa màn hình. */
    func coThe() -> Bool
    /** Chữ khen ngắn bay lên dưới thanh lượt khi một đàn về tới nhà. theo: nối tiếp chữ khen vừa hiện. */
    func khen(_ text: String, theo: Bool)
    /** Thắng màn: phủ lớp sáng ấm từ cửa nhà (toạ độ trong bàn chơi) ngay trước khi thẻ thắng hiện. kin: gọi lúc lớp sáng đã che kín màn hình. */
    func nangVao(_ cua: CGPoint, kin: @escaping () -> Void)
    /** Chấm lượt rời thanh lượt, bay tới đèn vừa chạm (domBay của web); toi: thân đèn, toạ độ trong bàn chơi. */
    func domBay(_ toi: CGPoint)
    /** Màn dạy: chạm dồn lúc chưa được chạm thì đồng hồ cát hiện giữa màn, lật một vòng (#dongho của web). */
    func dongHo()
    /** Tâm trên của nút Lùi lại, theo toạ độ của bàn chơi (bong bóng "Bấm Lùi lại" chỉ vào đó). */
    func nutLui() -> CGPoint?
    /** Tâm trên của nút Gợi ý, theo toạ độ của bàn chơi. */
    func nutGoiY() -> CGPoint?
    /** Khoảng cách theo cỡ mê cung (§2.5): nang = nâng thanh nút dưới, gian = hạ ảnh đàn và thanh sao, dem = lề trên dưới của thông báo. */
    func khe(nang: CGFloat, gian: CGFloat, dem: CGFloat)
}

private let TICK = 1.0 / 60
private let NR: CGFloat = 2.45      // nhà nấm rộng bao nhiêu ô

/** Màu ánh sáng của 6 màu (đỏ, xanh lá, xanh dương, vàng, cam, tím). */
let LIT: [UIColor] = [UIColor(255, 58, 44), UIColor(70, 226, 110), UIColor(60, 140, 255), UIColor(255, 204, 56), UIColor(255, 132, 20), UIColor(176, 84, 255)]

final class GameView: UIView {
    let kit: Kit
    let sfx: Sfx
    weak var host: GameHost?
    var levels: [LevelData] = []
    var progress: Progress!

    // ---------- trạng thái ván chơi ----------
    private(set) var li = 0
    private(set) var loadId = 0
    private(set) var L: Level!
    private(set) var S: GameState!
    private(set) var taps = 0
    private var mat = 0                 // lượt mất vì vướng mạng nhện
    private var stack: [(GameState, Int, Int)] = []
    private(set) var over = false
    private var rest = true
    private var stuckT: Double = 0
    private var acc: Double = 0
    private var K = 11
    private(set) var time: Double = 0
    private var winT: Double = -1
    private var outT: Double = -1
    private var them = 0
    /** Đốm vừa mua / vừa được tặng, chưa hiện trên thanh lượt (domAn của bản Android): 1 giây sau khi vào màn mới nảy ra ở cuối hàng. */
    private(set) var domAn = 0
    private var domCho = 0.0
    /** Màn vừa được tặng thêm lượt (thua nhiều lần): lần vào kế tiếp các đốm tặng cũng nảy ra như đốm mua. */
    private var tangMoiLi = -1
    /** Đã báo thắng lượt này (thẻ thắng chỉ hiện một lần). */
    private var daBaoThang = false
    /** Lượt được tặng vì đã thua màn này nhiều lần (TrinhDo.thuaTang); không làm tăng sao. */
    private var tang2 = 0
    /** Bản đồ, số lượt của lượt chơi này, chốt lúc vào màn theo nhóm người chơi: trong lượt chỉ đọc par / ket / bản đồ từ đây. */
    private(set) var ban: BanChoi!
    private var luiCon = Progress.LUI
    private var hintWait = false
    private var plan: [Int]?
    private var planCho = false
    private var cue = -1
    private var calc = 0
    private let worker = DispatchQueue(label: "glowparade.solver", qos: .userInitiated)
    private struct Hold { let j: Int; let t0: Double; var show = false; var out = false }
    private var hold: Hold?
    private var downLamp = -1
    private var glow: [CGFloat] = []
    /** Độ sáng của thân đèn. Đèn tắt (chạm đèn khác cùng màu, đàn đã về hay đã pha màu) thì tối hẳn như lúc chưa bật; bản 21/12 còn giữ 59% sáng. */
    private var lampLight: [CGFloat] = []
    private var shake: [CGFloat] = []
    private var pressAt: [Double] = []
    private var nhayLui = false, nhayLai = false
    private var toi: CGFloat = 0
    private var fadeVao: CGFloat = 1
    private var exitFlash: CGFloat = 0
    private var nhaRung: CGFloat = 0
    private var idleCue: Double = 0
    private var yenT: Double = 0
    private var khoN = 0
    /** Gợi ý đang lắc (nút Gợi ý rung nhẹ để mời bấm). */
    private(set) var lacGY = 0

    /** Đầu đàn: chạy theo chỗ đàn đứng bằng lò xo. z: cỡ (về nhà 0, đậu ở hoa .7, vướng mạng .86). */
    private final class Dau { var x: CGFloat, y: CGFloat, vx: CGFloat = 0, vy: CGFloat = 0, z: CGFloat = 1, moving = false, landed: Double = -9
        var air: Bay?
        init(_ x: CGFloat, _ y: CGFloat) { self.x = x; self.y = y } }
    /** Dáng bay của đầu đàn (air8 của web): nhấc lên khỏi lối, đầu quay theo hướng bay, cánh vỗ nhanh dần; rắc bụi sáng sau bụng. */
    private final class Bay {
        var dx: CGFloat = 0, dy: CGFloat = 0, lift: CGFloat = 0, rise: CGFloat = 0, roll: CGFloat = 0, sway: CGFloat = 0, wing: CGFloat = 0.6
        var phase: CGFloat, beat: CGFloat, seed: CGFloat, at: Double = 0
        var dangBay = false, xuong = false, noi = false, luc: Double = -9, truoc: CGPoint?, goc: CGFloat = 0
        var bui: [Bui] = []
        init(_ k: Int, _ t: Double) { phase = CGFloat(k) * 1.73; beat = CGFloat(t) * 13 + CGFloat(k); seed = CGFloat(k) * 43 }
    }
    private struct Bui { let x, y: CGFloat; let t: Double; let c: Int; let seed, vx, vy, song: CGFloat; let sao: Bool }
    private var phan: Double = 0
    /** Lúc đồng hồ cát bắt đầu lật (mỗi lượt lật 180° trong nửa giây). */
    private var latAt: Double = -9
    private var dau: [Dau] = []
    /** Hạt sáng (khi đàn về nhà, vướng mạng, đậu hoa). */
    private struct Hat { var x, y, vx, vy: CGFloat; var life: CGFloat; let max: CGFloat; let r: CGFloat; let c: Int }
    private var hat: [Hat] = []

    // ---------- bố cục: cs điểm một ô, (ox, oy) góc trên trái mê cung ----------
    private var cs: CGFloat = 40
    private var ox: CGFloat = 0
    private var oy: CGFloat = 0
    var padTop: CGFloat = 0
    var padBottom: CGFloat = 0
    /** Nền vẽ sẵn của màn: nằm ở lớp nenL để GPU dán, mỗi khung không phải chép lại cả màn hình. */
    private var bg: UIImage? {
        didSet {
            CATransaction.begin(); CATransaction.setDisableActions(true)
            nenL.contents = bg?.cgImage; nenL.contentsScale = bg?.scale ?? 1
            CATransaction.commit()
            if bg == nil { anh?.datNgay(nil) }
        }
    }
    /** Lớp che lúc vào màn: phủ kín mọi lớp của bàn chơi cho tới khi nền màn mới có rồi mới mờ dần đi, để nhà, đèn và nền hiện ra cùng lúc. */
    private let cheL = CALayer()
    private let nenL = CALayer()
    /** Lớp vẽ mỗi khung (đèn, gạch, đàn, hiệu ứng) đè lên nền, trong suốt, 8 bit. */
    private let dong = Ve()
    /** Quầng sáng lớn: vẽ riêng ở 1x (mờ sẵn nên không cần nét) rồi cộng sáng lên cảnh. quangD dưới hình đèn/đàn, quangT trên. */
    private let quangD = Ve(), quangT = Ve()
    private var hangD: [(UIImage, CGRect, CGFloat)] = [], hangT: [(UIImage, CGRect, CGFloat)] = []
    /** Ảnh nhỏ đã vẽ lại đúng số điểm ảnh sẽ hiện, để mỗi khung chỉ dán chứ không thu nhỏ ảnh gốc lớn. */
    private var coSan = [String: UIImage]()
    private var bgKey = ""
    /** Bản đồ (chữ) của màn đang chơi: một phần của khoá nền, vì bản đồ màn khó đổi theo nhóm người chơi. */
    private var banDoHT: [String] = []
    /** Các nền đang nướng (khoá → cờ bỏ). Chỉ đụng ở luồng chính; cờ bỏ đọc được ở luồng nướng. */
    private var dangNau: [String: CoBo] = [:]
    private final class CoBo { private let k = NSLock(); private var b = false
        var bo: Bool { get { k.lock(); defer { k.unlock() }; return b } set { k.lock(); b = newValue; k.unlock() } } }
    /** Nền nướng sẵn của màn sắp vào (lúc đang xem thẻ thắng hoặc khu vườn): giữ một màn, vào màn đó thì có nền ngay. */
    private var san: (khoa: String, dem: UIImage, ngay: MTLTexture?)?
    /** Việc chờ nền của màn vừa nạp (khu vườn chờ rồi mới đóng). */
    private var choNen: (() -> Void)?
    private let bakeQ = DispatchQueue(label: "glowparade.bake", qos: .userInitiated)

    private var link: CADisplayLink?
    private var lastTs: CFTimeInterval = 0
    private var running = false

    // ảnh quầng sáng tròn dùng chung
    private lazy var dots: [UIImage] = LIT.map { GameView.radial($0, 96) }
    /** Quầng quanh đèn chưa bật: trải rộng hơn dots, để màu lộ ra ngoài thân đèn. */
    private lazy var quangCho: [UIImage] = LIT.map { GameView.radial($0, 96, al: [0.55, 0.46, 0.18, 0], loc: [0, 0.42, 0.72, 1]) }
    private lazy var warm = GameView.radial(UIColor(255, 196, 110), 160)
    private lazy var white = GameView.radial(.white, 64)
    private lazy var gold = GameView.radial(UIColor(255, 216, 106), 96)
    private var nhuom = [String: UIImage]()
    /** Lớp hạt Metal (LOP của web) và lớp làm xám cảnh khi hết đốm. */
    private let lop = Lop()
    private let xamV = UIView()
    private var daThang = false
    /** Cảnh thắng trên bàn chơi: sóng nắng từ cửa nhà (songL nhân màu nền; vành sáng nằm trong lượt ánh sáng), bông sáng nở theo sóng, pháo tia. */
    private let songL = CAGradientLayer()
    private struct Bong { var x, y, s: CGFloat; var c: Int; var p: CGFloat; var o: CGFloat = 0, v: CGFloat = 0, done = false }
    private var bong: [Bong] = []
    private var daNang = false, phaoT: CGFloat = 0
    /** Đồng hồ cảnh thắng như fx.win của web: web cho bàn chơi chạy nhanh 2,5–4,3 lần lúc thắng (frame của LOP), nên sóng,
     *  pháo, bông và hạt ở đây đi theo đồng hồ này; winR là hệ số nhanh của khung hiện tại. */
    private var winB: CGFloat = 0, winR: CGFloat = 1
    private lazy var glints: [UIImage] = LIT.map { GameView.glint($0) }
    /** Lượt ánh sáng (lightPass của web): nhân màu đèn lên nền và để ảnh ban ngày lộ ra dưới chỗ sáng. */
    private let anh = AnhSang()
    /** Vết sáng chân đàn (fx.foot): mỗi 0,24 ô một vết, sáng 0,225 giây. */
    private var foot: [[(x: CGFloat, y: CGFloat, t: Double)]] = []
    /** Chớp sáng khi đèn vừa bật (fx.lamp[j][2]), nhịp sáng ở hoa (fx.sen), lực hút của cửa nhà (hutM). */
    private var loe: [CGFloat] = [], sen = [Int: CGFloat](), hutM: CGFloat = 0.3
    /** Nhà và cửa (drawHouse, paintPortal, doorCurrent, pullThroughDoor, fxHome, arrivals61, chamNha của web).
        hut: đàn đang bị hút qua cửa (t: lúc bắt đầu, d: chỗ bắt đầu, side: phía lượn); denNha: hàng chờ "về tới nhà" (mỗi đàn cách nhau ≥ 0,225 s);
        hs/hv: lò xo nén giãn của nhà; goi: nhịp gọi đèn khi chạm nhà; lampSp: lò xo nhún của từng đèn (x: độ nhún, y: vận tốc); hutP: nhịp xoáy của cổng. */
    private struct Hut { var t: Double; var d: CGPoint? = nil; var side: CGFloat = 1 }
    private struct VeNha { let k: Int; let idx: Int; let at: Double; var started = false; var lit = false }
    private var hut = [Int: Hut](), denNha: [VeNha] = [], veNhom = [Int: Int](), choChip = Set<Int>()
    private var hs: CGFloat = 0, hv: CGFloat = 0, goi: CGFloat = 0, hutP: CGFloat = 0, lampSp: [CGPoint] = []
    private let DD = 0.56   // doorDuration khi chơi đêm: số giây một đàn bị hút qua cửa (bản 21/12: .68 → .56)
    /** BOARD_FIREFLY_SCALE / PLAY_FLIGHT_RATE của bản 22/12: đom đóm trên bàn chơi nhỏ còn 73%, bay chậm đi 7%. */
    static let CO_DOM: CGFloat = 0.73, NHIP_BAY = 0.93
    /** Nhịp cảnh thắng bản 21/12 (WIN_DOOR_S, WIN_FLIGHT_RATE, WIN_CARD_MS, WIN_LIGHT_IN): đàn nhấc lên sau .51 s, bay nhanh hơn 10%;
        lớp sáng phủ từ 1,12 s, thẻ thắng hiện ở 1,4 s sau khi đàn cuối về tới nhà. */
    static let WIN_DOOR: Double = 0.51, WIN_BAY: CGFloat = 1.10, WIN_THE = 1.4, WIN_SANG_VAO = 0.28
    private var sangHC = [String: UIImage]()
    /** Gợn sáng lan trên đất (fx.rip): tâm, màu (PC), tiến độ 0..1, thời gian, bán kính, độ đậm. */
    private struct Gon { var x, y: CGFloat; var c: Int; var t, d, R, a: CGFloat }
    private var rip: [Gon] = []
    /** Pha màu đang diễn (fx.pha của web): hai đàn rượt nhau quanh tâm vòng hoa i, hai dải sáng bện chéo, xoay nhanh dần, co vào giữa
     *  trong XOAY giây; chạm nhau thì loé 5 tia rồi bung ra thành đàn màu q. m: đàn đang đậu (dải 0, màu a), k: đàn bay tới (dải 1, màu b). */
    private struct Pha { let i, m, k, a, b, q: Int; var t: CGFloat = 0; var no = false; let from: [CGPoint] }
    private var pha: [Pha] = []
    private var XOAY: CGFloat { calmV ? 0.36 : 0.84 }
    /** 14 bông của vòng hoa pha màu (VONG của web): góc, bán kính, cỡ, nghiêng, lật, pha nhịp. */
    private static let VONG: [(a: CGFloat, r: CGFloat, s: CGFloat, rot: CGFloat, fl: Bool, ph: CGFloat)] = (0..<14).map { k in
        let r: (Int) -> CGFloat = { n in let v = sin(Double(n) * 127.1 + 31.7) * 43758.5; return CGFloat(v - floor(v)) }
        return ((CGFloat(k) + 0.5) / 14 * 6.283 - 1.571, 0.43 + (r(k) - 0.5) * 0.05, 0.40 + r(k + 20) * 0.10, (r(k + 60) - 0.5) * 0.9, r(k + 80) < 0.5, r(k + 90) * 6)
    }
    /** Hình riêng của mỗi màu (SHAPE của web), cho người khó phân biệt màu: tròn, giọt, thoi, sao, vuông, tim. */
    private static let HINH: [CGPath] = {
        func p(_ f: (CGMutablePath) -> Void) -> CGPath { let q = CGMutablePath(); f(q); q.closeSubpath(); return q }
        let tron = CGPath(ellipseIn: CGRect(x: -1, y: -1, width: 2, height: 2), transform: nil)
        let giot = p { $0.move(to: CGPoint(x: 0, y: -1.2)); $0.addCurve(to: CGPoint(x: 0, y: 1.1), control1: CGPoint(x: 1.15, y: -0.4), control2: CGPoint(x: 1.05, y: 0.75)); $0.addCurve(to: CGPoint(x: 0, y: -1.2), control1: CGPoint(x: -1.05, y: 0.75), control2: CGPoint(x: -1.15, y: -0.4)) }
        let thoi = p { $0.addLines(between: [CGPoint(x: 0, y: -1.2), CGPoint(x: 1.05, y: 0), CGPoint(x: 0, y: 1.2), CGPoint(x: -1.05, y: 0)]) }
        let sao = p { q in q.addLines(between: (0..<10).map { i in let a = -CGFloat.pi / 2 + CGFloat(i) * .pi / 5, r: CGFloat = i % 2 == 1 ? 0.56 : 1.2; return CGPoint(x: cos(a) * r, y: sin(a) * r) }) }
        let vuong = CGPath(rect: CGRect(x: -0.9, y: -0.9, width: 1.8, height: 1.8), transform: nil)
        let tim = p { $0.move(to: CGPoint(x: 0, y: 1.1)); $0.addCurve(to: CGPoint(x: -0.55, y: -1.05), control1: CGPoint(x: -1.5, y: 0.15), control2: CGPoint(x: -1.25, y: -1.05))
            $0.addCurve(to: CGPoint(x: 0, y: -0.55), control1: CGPoint(x: -0.2, y: -1.05), control2: CGPoint(x: 0, y: -0.8))
            $0.addCurve(to: CGPoint(x: 0.55, y: -1.05), control1: CGPoint(x: 0, y: -0.8), control2: CGPoint(x: 0.2, y: -1.05))
            $0.addCurve(to: CGPoint(x: 0, y: 1.1), control1: CGPoint(x: 1.25, y: -1.05), control2: CGPoint(x: 1.5, y: 0.15)) }
        return [tron, giot, thoi, sao, vuong, tim]
    }()
    /** Màu quầng GP2.colors của web (shine): sáng hơn LIT một chút. */
    private static let BUI_MAU = ["#ff989a", "#a7f4bf", "#94d6ff", "#ffea93", "#ffbf87", "#dfb0ff"]
    private static let GP2 = ["#ff4b4f", "#66ed91", "#42b8ff", "#ffdc45", "#ff902c", "#c87aff"]
    private lazy var khoi = GameView.radial(UIColor(196, 204, 240), 64, al: [0.55, 0.28, 0.07, 0], loc: [0, 0.4, 0.75, 1])
    private lazy var sangs: [UIImage] = GameView.GP2.map { GameView.radial(UIColor(cgColor: DuongTG.hx($0)), 96, al: [0.75, 0.27, 0], loc: [0, 0.5, 1]) }
    private var hoaVongC = [Int: UIImage]()
    /** Chỉnh màu toàn cảnh của lớp ghép LOP (SD.ghepF): cả cảnh nhân toi·tm, mép màn ngả về màu vc (tối góc).
     *  Lúc thắng toi giảm, tối góc nhẹ đi. Nằm dưới lớp hạt nên hạt không bị chỉnh, như web. */
    private let chinhL = CAGradientLayer()
    private var chinhNang: CGFloat = -1, chinhBo: ChinhMau?
    /** Không khí (drawBeams, drawAir của web): 2 cột ánh trăng xiên và 3 dải sương trôi, cộng sáng. Hạt bay theo thế giới vẽ trên dong (veKhi). */
    private let cotL = [CALayer(), CALayer()], suongL = [CALayer(), CALayer(), CALayer()]
    private lazy var chamTrang = GameView.radial(UIColor(222, 233, 255), 64)
    private lazy var loeTrang = GameView.glint(UIColor(222, 233, 255))

    init(kit: Kit, sfx: Sfx) {
        self.kit = kit; self.sfx = sfx
        super.init(frame: .zero)
        backgroundColor = UIColor(11, 20, 32)
        isOpaque = true
        contentMode = .redraw
        isMultipleTouchEnabled = false
        // vẽ đúng độ phân giải của máy như bản Android, máy đời cũ thì 2x cho nhẹ (Net.dong)
        nenL.contentsGravity = .resize
        layer.addSublayer(nenL)
        dong.isOpaque = false; dong.backgroundColor = .clear; dong.isUserInteractionEnabled = false
        dong.tiLe = Net.dong; dong.contentMode = .redraw
        dong.layer.contentsFormat = .RGBA8Uint
        // vẽ 3x tốn gấp đôi 2x: cho hệ thống dựng hình ở luồng khác để luồng chính kịp 60 khung/giây (-adl 1: tắt để đo)
        dong.layer.drawsAsynchronously = !UserDefaults.standard.bool(forKey: "adl")
        dong.ve = { [weak self] g in
            #if DEBUG
            let kd = CACurrentMediaTime(); defer { DoKhuc.nang("vẽ bàn", kd) }
            #endif
            self?.veKhung(g)
        }
        addSubview(dong)
        // dong vẽ trước (xếp hàng quầng), rồi hai lớp quầng vẽ theo hàng đó; thứ tự hiện do zPosition
        for (v, z) in [(quangD, -1), (quangT, 1)] as [(Ve, CGFloat)] {
            v.isOpaque = false; v.backgroundColor = .clear; v.isUserInteractionEnabled = false; v.contentMode = .redraw
            // lớp dưới toàn quầng to và nhoè: vẽ nửa độ phân giải nhìn như cũ mà CPU chỉ tô 1/4 số điểm ảnh; lớp trên có hạt nhỏ nên giữ 1x
            v.tiLe = z < 0 ? GameView.QD : 1; v.layer.contentsFormat = .RGBA8Uint
            v.layer.compositingFilter = "plusL"; v.layer.zPosition = z
            addSubview(v)
        }
        nenL.zPosition = -2
        vatL.zPosition = -0.5; layer.addSublayer(vatL)
        quangD.ve = { [weak self] g in if let s = self { s.veQuang(g, s.hangD) } }
        quangT.ve = { [weak self] g in if let s = self { s.veQuang(g, s.hangT) } }
        // hết đốm: cảnh ngả xám (độ bão hoà giảm 75% như web), nằm dưới lớp hạt nên hạt vẫn giữ màu
        xamV.backgroundColor = UIColor(white: 0.5, alpha: 1); xamV.isUserInteractionEnabled = false; xamV.alpha = 0
        xamV.layer.compositingFilter = "saturationBlendMode"; xamV.layer.zPosition = 1.5
        addSubview(xamV)
        if let lop = lop { lop.view.layer.zPosition = 2; addSubview(lop.view) }
        songL.type = .radial; songL.compositingFilter = "multiplyBlendMode"; songL.zPosition = -1.6; songL.isHidden = true
        layer.addSublayer(songL)
        if let anh = anh { layer.addSublayer(anh.nhanL); layer.addSublayer(anh.ngayL) }
        chinhL.type = .radial; chinhL.compositingFilter = "multiplyBlendMode"; chinhL.zPosition = 1.6
        chinhL.startPoint = CGPoint(x: 0.5, y: 0.5); chinhL.endPoint = CGPoint(x: 0.5 + 0.7071, y: 0.5 + 0.7071)   // tới góc màn là mốc 1
        layer.addSublayer(chinhL); datChinh(0)
        for l in cotL { l.contents = GameView.cotAnh.cgImage; l.compositingFilter = "plusL"; l.zPosition = 1.2; l.anchorPoint = CGPoint(x: 0.5, y: 0); layer.addSublayer(l) }
        for l in suongL { l.contents = GameView.suongAnh.cgImage; l.compositingFilter = "plusL"; l.zPosition = 1.25; l.opacity = 0.05; layer.addSublayer(l) }
        layer.addSublayer(lopDay.goc)
        bongV.layer.zPosition = 5; addSubview(bongV)
        cheL.backgroundColor = UIColor(hex: "#0B1420").cgColor; cheL.zPosition = 6; layer.addSublayer(cheL)
        NotificationCenter.default.addObserver(forName: UIApplication.didReceiveMemoryWarningNotification, object: nil, queue: .main) { [weak self] _ in self?.san = nil }
    }
    private func datChe() {
        let a = Float(1 - fadeVao)
        if cheL.isHidden != (a <= 0) || abs(cheL.opacity - a) > 0.001 {
            CATransaction.begin(); CATransaction.setDisableActions(true)
            cheL.opacity = a; cheL.isHidden = a <= 0
            CATransaction.commit()
        }
    }

    // ---------- lớp vật đứng yên ----------
    /** Nhà, đèn (kèm bóng chân), mạng nhện: mỗi ảnh một lớp nằm dưới dong, chip đồ hoạ tự ghép. Vẽ chung vào dong thì mỗi khung hình CPU
        phải tô lại từng ấy điểm ảnh dù chúng đứng yên, máy nóng (đo 22/12 trên XS). veKhung ghi vào hangV, xepVat đưa lên lớp.
        Vật nào đè lên thứ dong đã vẽ trước nó (cổng, vòng nấm, hoa: danh sách truoc) thì vẫn vẽ vào dong để giữ đúng thứ tự che nhau. */
    private let vatL = CALayer()
    private var vatC: [CALayer] = []
    private var hangV: [(CGImage, CGSize, CGAffineTransform, CGFloat)] = []
    /** Ma trận của dong lúc bắt đầu khung: đổi toạ độ đang vẽ về điểm màn hình. */
    private var gocV = CGAffineTransform.identity
    private var truoc: [CGRect] = []
    private var tach = false
    #if DEBUG
    private let khongTach = UserDefaults.standard.bool(forKey: "khongTach")   // -khongTach 1: vẽ hết vào dong như cũ, để so sánh
    #else
    private let khongTach = false
    #endif
    private static let QD: CGFloat = {
        #if DEBUG
        let n = UserDefaults.standard.double(forKey: "quangD")   // -quangD 1: như cũ, để so sánh
        if n > 0 { return CGFloat(n) }
        #endif
        return 0.5
    }()
    private func diem(_ g: CGContext) -> CGAffineTransform { g.ctm.concatenating(gocV.inverted()) }
    /** Ghi nhận dong vừa vẽ một thứ chiếm khung r (toạ độ đang vẽ). */
    private func daVe(_ g: CGContext, _ r: CGRect) { truoc.append(r.applying(diem(g))) }
    /** Chọn nơi vẽ cho vật chiếm khung r: true là tách lớp. Không tách được thì vật này cũng thành thứ dong đã vẽ. */
    private func chonTach(_ g: CGContext, _ r: CGRect) {
        let d = r.applying(diem(g))
        tach = !khongTach && !truoc.contains { $0.intersects(d) }
        if !tach { truoc.append(d) }
    }
    private func xepVat() {
        CATransaction.begin(); CATransaction.setDisableActions(true)
        while vatC.count < hangV.count {
            let l = CALayer(); l.anchorPoint = .zero; l.contentsGravity = .resize
            vatL.addSublayer(l); vatC.append(l)
        }
        for (i, l) in vatC.enumerated() {
            guard i < hangV.count else { if !l.isHidden { l.isHidden = true; l.contents = nil }; continue }
            let (im, sz, m, a) = hangV[i]
            if l.isHidden { l.isHidden = false }
            if (l.contents as AnyObject?) !== im { l.contents = im }
            if l.bounds.size != sz { l.bounds = CGRect(origin: .zero, size: sz) }
            if l.opacity != Float(a) { l.opacity = Float(a) }
            let p = CGPoint(x: m.tx, y: m.ty), k = CGAffineTransform(a: m.a, b: m.b, c: m.c, d: m.d, tx: 0, ty: 0)
            if l.position != p { l.position = p }
            if l.affineTransform() != k { l.setAffineTransform(k) }
        }
        CATransaction.commit()
    }
    /** Xếp ảnh vào khung r (toạ độ đang vẽ) thành một lớp dưới dong. khit: đặt đúng lưới điểm ảnh của màn hình. */
    private func vat(_ g: CGContext, _ im: CGImage, _ r: CGRect, _ a: CGFloat, khit: Bool = false) {
        if a <= 0.004 { return }
        let m = diem(g)
        if khit {
            let sc = Net.sc, d = r.applying(m)
            hangV.append((im, CGSize(width: CGFloat(im.width) / sc, height: CGFloat(im.height) / sc),
                          CGAffineTransform(translationX: (d.minX * sc).rounded() / sc, y: (d.minY * sc).rounded() / sc), min(1, a)))
        } else {
            hangV.append((im, CGSize(width: r.width * cs, height: r.height * cs),
                          CGAffineTransform(scaleX: 1 / cs, y: 1 / cs).concatenating(CGAffineTransform(translationX: r.minX, y: r.minY)).concatenating(m), min(1, a)))
        }
    }

    /** Bàn chơi không tự vẽ: vẽ lại là vẽ lại lớp dong và hai lớp quầng. */
    override func setNeedsDisplay() { dong.setNeedsDisplay(); quangD.setNeedsDisplay(); quangT.setNeedsDisplay() }

    private func veQuang(_ g: CGContext, _ hang: [(UIImage, CGRect, CGFloat)]) {
        guard L != nil, bounds.width > 10, tatBan & 2 == 0 else { return }
        g.interpolationQuality = .low
        g.translateBy(x: ox, y: oy); g.scaleBy(x: cs, y: cs)
        for (im, r, a) in hang { im.veO(g, r, .plusLighter, a) }
    }
    required init?(coder: NSCoder) { fatalError() }

    // ---------- số liệu cho thanh trên / dưới ----------
    private var led: Bool { levels[li].tay }
    var isTutorial: Bool { led }
    /** Giới hạn lượt chạm (0 = không giới hạn, ở 5 màn dạy luật). */
    var han: Int { led ? 0 : ban.par + BanChoi.DU + them + tang2 }
    var sparks: Int { han - taps }
    var lostTaps: Int { mat }
    var goiCon: Int { led || Progress.GY_VOHAN ? -1 : progress.conGoi(li) }
    var undoLeft: Int { led ? -1 : luiCon }
    var winning: Bool { winT >= 0 }
    /** Thanh lượt: đàn còn bay sau lần chạm vừa rồi (pending của web) / đang đứng chờ chạm tiếp. */
    var luotBay: Bool { !led && !rest && !Engine.won(S) && !over }
    var luotCho: Bool { !led && rest && !Engine.won(S) && !over }
    /** Màu các đàn chưa về nhà. */
    func conLai() -> [Int] { S.s.filter { $0.st != St.HOME && $0.st != St.MERGED && $0.st != St.UNBORN }.map { $0.q } }
    /** Màu các đàn (cho hàng biểu tượng trên thanh trên): (màu, đã về nhà chưa). */
    func danMau() -> [(Int, Bool)] { S.s.indices.filter { S.s[$0].st != St.MERGED && S.s[$0].st != St.UNBORN }.map { (S.s[$0].q, S.s[$0].st == St.HOME && !choChip.contains($0)) } }

    /** Số sao: thắng đúng số chạm ít nhất = 3 sao, thừa 1 chạm = 2 sao, thừa nữa = 1 sao, ở mọi bản chơi. Đốm mua thêm tính như đốm thường (F8 của bản Android): dùng hết đốm mua rồi mới bớt sao. */
    func stars() -> Int {
        if han > 0 { return ban.sao(con: sparks) }
        let p = ban.par
        let three = p < 8 ? p + 1 : p < 12 ? p + 2 : p + 3
        let two = Int(ceil(Double(p) * 1.6)) + 1
        return taps <= three ? 3 : taps <= two ? 2 : 1
    }

    /** Số sao sáng trên thanh lượt: thắng ở lượt này được bấy nhiêu, nên lúc thắng sao không nhảy. Hết lượt mà chưa thắng: 0. */
    func saoHien() -> Int { Engine.won(S) ? stars() : rest && sparks < 1 ? 0 : saoKhi(sparks) }
    private func saoKhi(_ con: Int) -> Int { ban.sao(con: con) }
    /** Số đốm tròn sáng khi còn con lượt: hết đốm (số chạm ít nhất, cộng lượt mua thêm và được tặng) rồi mới tới 3 sao là 3 lượt cuối. */
    private func domKhi(_ con: Int) -> Int { max(0, con - BanChoi.DU) }
    var domHien: Int { domKhi(sparks) }
    /** Tổng số ô đốm tròn của ván. */
    var domTong: Int { domKhi(han) }
    /** Ô của thanh lượt vừa dùng cho lần chạm này (0..2 là sao): đốm ngoài cùng, hết đốm thì sao ngoài cùng. */
    var oVuaDung: Int { let d = domKhi(sparks + 1); return d > 0 ? 2 + d : max(0, saoKhi(sparks + 1) - 1) }
    /** Đang bay ở lượt cuối: không thắng là thua, sao ngoài cùng nhịp sáng. */
    var saoSapTat: Bool { luotBay && sparks < 1 }

    func canUndo() -> Bool {
        if coDay && !tuLam { return dayLui && !stack.isEmpty }
        if led { return !stack.isEmpty && winT < 0 }
        // §2.6 bản 21/12: vướng mạng vẫn lùi được (và vẫn tính một lần lùi); còn lại hết lượt hay đã xong ván thì khoá
        return !stack.isEmpty && luiCon >= 1 && (Engine.lost(S) || !(over || (han > 0 && sparks < 1)))
    }
    func canHint() -> Bool { (!coDay || tuLam) && !Engine.won(S) && !(han > 0 && sparks < 1 && rest) && !winning }
    func undoPulse() -> Bool { coDay && !tuLam ? false : nhayLui || (over && Engine.lost(S) && canUndo()) }
    /** Đang có bàn tay chỉ đèn (gợi ý): nút Gợi ý không lắc nữa. */
    var dangChi: Bool { cue >= 0 }
    func resetPulse() -> Bool { !led && nhayLai }
    /** Level 2–5: nút Gợi ý nhắc khi đứng yên 3 giây, chạm nhầm 2 lần hoặc đã chạm quá số lần ít nhất. */
    func hintPulse() -> Bool {
        tuLam && !D.cho && (D.nhac || D.sai >= 2 || taps > ban.par) && cue < 0 && !nhayLui && !over && canHint()
    }
    /** Người chơi đã từng bấm Gợi ý: biết nút đó là gì rồi, từ đó nút vừa nhấp nháy vừa rung, không hiện lời giới thiệu (user 27/12). */
    var bietGoiY: Bool { Prefs.has("day_goiy") }
    /** Màn dạy đang ở bước bấm Lùi lại: phím Lùi lại có bàn tay chỉ. */
    var dayTayLui: Bool { dayLui }

    // ---------- đo (Do.swift, cùng tên sự kiện với bản Android) ----------
    /** Vào màn từ đâu: app_open, garden, next_button, win_replay, restart, lose_retry, buy_retry, prev_level, level_picker. */
    var nguon = "app_open"
    /** Lần nạp màn ngầm lúc mở app khi khu vườn mở ở trên: chưa tính là vào màn. Chạm đèn đầu tiên thì mới mở lượt (như bản Android). */
    var boQuaLuot = false
    private var luotMo = false, luotLai = false, luotLan = 0, choiS: Double = 0
    private var tap1: Double = -1, saiN0 = 0, luiN = 0, goiN = 0, xemN = 0, mangN = 0, ketN = 0, sauNhac = false
    private var khucT0: Double = 0, khucSai = 0
    private var choiGiay: Int { Int(choiS) }
    private func batLuot() {
        luotMo = true; luotLai = progress.stars(li) > 0; luotLan = Do.dem("lan_\(li)")
        choiS = 0; khucT0 = 0; khucSai = 0; tap1 = -1; saiN0 = 0; luiN = 0; goiN = 0; xemN = 0; mangN = 0; ketN = 0; sauNhac = false
        Do.su("level_start", ["level": li + 1, "attempt": luotLan, "is_replay": luotLai, "source": nguon, "theme": li / 20 + 1,
            "is_hard": levels[li].dinh, "spark_limit": han, "hints_left": max(0, goiCon)])
        Do.man("level")
    }
    /** Kết thúc lượt: win, lose, restart, quit. */
    func ketLuot(_ kq: String, thieu: Int = 0, tang: Bool = false) {
        if !luotMo { return }
        luotMo = false
        Do.su("level_end", ["result": kq, "success": kq == "win", "level": li + 1, "attempt": luotLan, "is_replay": luotLai,
            "theme": li / 20 + 1, "is_hard": levels[li].dinh, "duration_sec": choiGiay, "first_tap_sec": tap1 >= 0 ? Int(tap1) : nil,
            "taps": taps, "taps_min": ban.par, "wrong_taps": saiN0, "sparks_left": han > 0 ? max(0, sparks) : nil,
            "stars": kq == "win" ? stars() : 0, "undo_count": luiN, "hint_count": goiN, "preview_count": xemN,
            "web_count": mangN, "stuck_count": ketN, "bought_sparks": them, "near_miss": kq == "lose" && (1...Progress.THEM).contains(thieu), "gift_hint": tang])
    }
    /** App ra nền khi đang chơi dở. */
    func doNen() {
        if !luotMo || over { return }
        Do.su("level_pause", ["level": li + 1, "attempt": luotLan, "duration_sec": choiGiay, "taps": taps, "sparks_left": han > 0 ? sparks : nil])
    }
    private func nhacGoiY(_ ly: String? = nil) {
        sauNhac = true
        Do.su("hint_nudge_shown", ["level": li + 1, "taps": taps, "hints_left": max(0, goiCon), "reason": ly])
    }

    // ---------- vào màn ----------
    /** Vào màn i. themCho: số đốm vừa mua để chơi lại màn này. */
    func load(_ i: Int, themCho: Int = 0) {
        if luotMo { ketLuot(nguon == "restart" ? "restart" : "quit") }
        li = (i + levels.count) % levels.count
        loadId += 1
        ban = progress.td.chot(li)
        var banDo = ban.map
        #if DEBUG
        if let m = QuayLuat.mini, m.li == li { banDo = m.map }   // -quay: màn mini cho video Luật chơi
        #endif
        banDoHT = banDo
        #if DEBUG
        thuVao = time
        #endif
        L = Engine.parse(banDo)
        nhipCu = GameView.MAN_NHIP_CU.contains(li) && banDo == levels[li].map
        BoTri.dat(L, li)
        S = Engine.start(L)
        taps = 0; mat = 0; stack.removeAll(); nhayLui = false; nhayLai = false; over = false; rest = true; stuckT = 0; acc = 0; winT = -1; outT = -1
        them = themCho; tang2 = !led && progress.thua(li) >= progress.td.thuaTang ? TrinhDo.TANG : 0; luiCon = Progress.LUI; khoN = 0; yenT = 0
        domAn = them + (tangMoiLi == li ? tang2 : 0); domCho = 0; tangMoiLi = -1
        forget(); hintWait = false; hold = nil; downLamp = -1
        K = led || L.W > 9 ? 8 : L.H > 11 ? 10 : 11
        glow = Array(repeating: 0, count: L.lamps.count)
        lampLight = Array(repeating: 0, count: L.lamps.count)
        shake = glow
        pressAt = Array(repeating: -99, count: L.lamps.count)
        dau = L.swarms.map { Dau(cx($0.i), cy($0.i)) }
        hat.removeAll(); toi = 0; fadeVao = 0; exitFlash = 0; nhaRung = 0; idleCue = 0
        choNen = nil
        layoutBoard()
        requestBake()
        datChe()
        daThang = false; daBaoThang = false; xamV.alpha = 0; daNang = false; phaoT = 0
        CATransaction.begin(); CATransaction.setDisableActions(true); songL.isHidden = true; CATransaction.commit()
        foot = S.s.map { _ in [] }; loe = Array(repeating: 0, count: L.lamps.count); sen.removeAll(); rip.removeAll(); hutM = 0.3; pha.removeAll()
        hut.removeAll(); denNha.removeAll(); veNhom.removeAll(); choChip.removeAll(); hs = 0; hv = 0; goi = 0
        congNam = nil; vaoVong = -1
        moHien = 0; moCu = false; congSang = nil; luiVua = false; chia = nil
        quenCham()
        lampSp = Array(repeating: .zero, count: L.lamps.count)
        datBong()
        if let lop = lop {
            lop.xoa()
            lop.vaoMan(li: li, nha: home, den: L.lamps.map { (lampBody($0), $0.c) }, cao: L.H)
        }
        if !led { progress.ganToi(li) }
        host?.say(nil, warn: false)
        host?.hud()
        chuY = nil
        batDay()
        ccVao()
        if led && !coDay { after(0.6) { [weak self] in self?.tuChi() } }
        if boQuaLuot { boQuaLuot = false } else { batLuot() }
        nguon = "app_open"
        setNeedsDisplay()
    }

    func restart() { load(li) }

    /** Mua thêm đốm sau khi hết đốm: chơi lại màn với thêm n đốm. */
    func choiLaiThem(_ n: Int) { load(li, themCho: n) }

    // ---------- bố cục ----------
    func cx(_ i: Int) -> CGFloat { CGFloat(i % L.W) + 0.5 }
    func cy(_ i: Int) -> CGFloat { CGFloat(i / L.W) + 0.5 }
    /** Các luật có trong màn đang chơi (coTrongMan của bản Android): thẻ Luật chơi của chúng xếp lên đầu. */
    func coTrongMan() -> Set<String> {
        guard let L = L else { return [] }
        var o = Set<String>()
        if L.web.contains(true) { o.insert("mang") }
        for f in L.flo { if (1...3).contains(f) { o.insert("mau") } else if f > 3 { o.insert("tach") } }
        if L.hanMax > 0 { o.insert("gio") }
        if L.mui.contains(where: { $0 >= 0 }) { o.insert("mui") }
        if L.coCong { o.insert("cong") }
        if L.vong.count == 2 { o.insert("vong") }
        if L.coNen { o.insert("nen") }
        return o
    }
    private func doorY() -> CGFloat { cy(L.front) - 0.44 }
    private var home: CGPoint { CGPoint(x: cx(L.front), y: doorY() - 0.6) }

    private func lampFoot(_ l: Lamp) -> CGPoint { BoTri.chan(l) }
    private func lampBody(_ l: Lamp) -> CGPoint { BoTri.than(l, li) }
    /** Màn có nến, đồng hồ hay ô công thức: đàn lượn qua thì né ra. */
    private var coVatTranh: Bool { L.hanMax > 0 || L.coNen || !choCT.isEmpty }
    private func tranhNhan(_ x: CGFloat, _ y: CGFloat, _ z: CGFloat) -> CGPoint { BoTri.tranhNhan(L, li, cs, x, y, z) { [unowned self] in self.unmixed($0.c) } }
    /** Chỗ viên công thức màu của từng đèn màu pha (tâm và nửa chiều cao, tính bằng ô). */
    private var choCT = [Int: (x: CGFloat, y: CGFloat, h: CGFloat)]()

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin(); CATransaction.setDisableActions(true)
        nenL.frame = bounds; vatL.frame = bounds; dong.frame = bounds; quangD.frame = bounds; quangT.frame = bounds
        songL.frame = bounds; anh?.nhanL.frame = bounds; anh?.ngayL.frame = bounds; chinhL.frame = bounds
        xamV.frame = bounds; lop?.view.frame = bounds; cheL.frame = bounds
        CATransaction.commit()
        layoutBoard()
    }

    private struct Khung { let n, ox, oy, nang, gian, dem: CGFloat }
    /** Cỡ ô và chỗ đặt mê cung của một màn trong khung hiện tại. Không đụng tới màn đang chơi, nên tính trước được cho màn sắp vào. */
    private func tinhKhung(_ L: Level, _ li: Int, day led: Bool) -> Khung {
        func cx(_ i: Int) -> CGFloat { CGFloat(i % L.W) + 0.5 }
        // khung bàn chơi bản 22/12 (layout của web): lấp gần hết bề ngang, chừa chỗ cho mũ nấm và ống khói phía trên
        // Level 2–5: chừa chỗ dưới mê cung cho bong bóng chữ (hai dòng) đứng trên hàng nút, để không che đom đóm
        let vw = bounds.width, vh = bounds.height - padTop - padBottom - (led && li > 0 ? px(78) : 0), W = CGFloat(L.W), H = CGFloat(L.H), nha = cx(L.front)
        func khungX(_ l: Lamp) -> CGFloat { l.khungX.map { CGFloat($0) } ?? lampFoot(l).x }
        let dx = L.lamps.map(khungX), nen = L.lamps.compactMap { l in l.cho.map { khungX(l) + (l.phia == 0 && $0.dir < 0 ? -0.49 : 0.60 * CGFloat($0.dir)) } }
        let xa = min(L.lamps.contains { $0.han > 0 && lampFoot($0).x < 1 } ? -0.04 : 0.25, (dx.min() ?? 1) - 0.54, (nen.min() ?? 1) - 0.36)
        let xb = max(W - (L.lamps.contains { $0.han > 0 && lampFoot($0).x > W - 1 } ? -0.04 : 0.25), (dx.max() ?? 0) + 0.54, (nen.max() ?? 0) + 0.36)
        var n = min(vw / (xb - xa), vh / (H + 1), dp(62)), nox = (vw - n * (xa + xb)) / 2
        let trai = min(xa < 0 ? xa + 0.1 : 0.90, nha - 1.13, (dx.min() ?? 1) - 0.38, (nen.min() ?? 1) - 0.23)
        let phai = max(xb > W ? xb - 0.1 : W - 0.90, nha + 1.13, (dx.max() ?? 0) + 0.38, (nen.max() ?? 0) + 0.23)
        let san = max(H - 1 + 0.035, (L.lamps.map { lampFoot($0).y + 0.05 }.max() ?? 0)), le = max(5, 0.015 * vw)
        let vua = min((vw - 2 * le) / (phai - trai), vh / (san + 2.05), n * 1.105, dp(68))
        if vua > n { n = vua; nox = (vw - n * (trai + phai)) / 2 }
        // §2.5: trời rộng thì nâng thanh nút dưới lên và hạ ảnh đàn, thanh sao xuống
        let du = max(0, vh - (san + 1.62) * n), nang = min(led ? px(14) : min(0.13 * vw, px(55)), du * 0.27)
        let gian = min(px(26), 0.064 * vw, max(0, du - px(78)) * 0.21)
        let room = vh - nang - san * n, ho = min(max(px(10), 0.34 * n), max(0, room - 1.57 * n))
        let noy = padTop + min(room - ho, max(1.57 * n, 1.12 * n + (room - 1.12 * n) * 0.51 + gian * 0.42))
        return Khung(n: n, ox: nox, oy: noy, nang: nang, gian: gian, dem: min(px(7), max(px(2), (room - 1.55 * n - gian) * 0.09)))
    }

    func layoutBoard() {
        guard L != nil, bounds.width > 10 else { return }
        let k = tinhKhung(L, li, day: led)
        host?.khe(nang: k.nang, gian: k.gian, dem: k.dem)
        let doi = k.n != cs || k.ox != ox || k.oy != oy || lopDay.goc.frame != bounds
        cs = k.n; ox = k.ox; oy = k.oy
        choCT.removeAll()
        for (j, l) in L.lamps.enumerated() where (1...3).contains(where: { f in Engine.MIX[f]![2] == l.c && L.flo.contains(f) }) { choCT[j] = BoTri.congThuc(l, li, cs: cs) }
        if doi { lopDay.khung(bounds); veLaiDay() }
        requestBake()
    }

    // ---------- thao tác ----------
    private func forget() { plan = nil; cue = -1; calc += 1 }

    /** Nút Lùi lại: mỗi lượt chơi được LUI lần (lùi sau khi vướng mạng nhện thì không tính). */
    func lui() {
        yenT = 0
        if !canUndo() { return }
        if !led { luiCon -= 1 }
        luiN += 1
        Do.su("undo_used", ["level": li + 1, "undo_left": led ? nil : luiCon, "taps": taps])
        undo()
        if coDay { daLui() }
        ccLui()
    }

    /** tuDong: đàn vướng mạng tự quay về sau 1,7 s thì mất đốm; người chơi bấm Lùi lại trước đó thì được trả đốm (§2.6). */
    private func undo(tuDong: Bool = false) {
        if stack.isEmpty { return }
        #if DEBUG
        SoatLoi.shared.daoNguoc += 1
        #endif
        let mang = Engine.lost(S)
        var u = stack.removeLast()
        // bỏ qua các bước mà đàn đã chắc chắn bay vào mạng nhện
        while !stack.isEmpty && Engine.lost(Engine.settle(L, u.0.copy(), 1)) { u = stack.removeLast() }
        if tuDong && mang && han > 0 { mat = taps - u.1 }   // tự quay về sau khi vướng mạng: lùi thế cờ nhưng mất lượt
        S = u.0; taps = u.1 + mat
        over = false; stuckT = 0; rest = false; outT = -1; winT = -1; forget(); hintWait = false; hold = nil; nhayLui = false; nhayLai = false
        sfx.play("lui"); host?.haptic("soft"); host?.say(nil, warn: false); host?.hud()
        lop?.lui(danTrenBan())
        for k in foot.indices { foot[k].removeAll() }
        pha.removeAll(); hut.removeAll(); denNha.removeAll(); choChip.removeAll(); congNam = nil
        pressAt = Array(repeating: -99, count: L.lamps.count); chia = nil; congSang = nil; congRung.removeAll(); luiVua = true
        quenCham()
    }

    /** Các đàn còn trên bàn (chưa về nhà, chưa gộp, chưa nở): chỗ đứng và màu. */
    private func danTrenBan() -> [(CGPoint, Int)] {
        S.s.filter { $0.st != St.HOME && $0.st != St.MERGED && $0.st != St.UNBORN }.map { (CGPoint(x: cx($0.c), y: cy($0.c)), $0.q) }
    }

    private func tap(_ j: Int) {
        if over { return }
        if coDay && !choCham(j) { return }
        if ccChan(j) { return }
        if han > 0 && sparks < 1 { return }
        if !Engine.can(L, S, j) { nope(j); if tuLam { chamHong(j) }; return }
        if coDay { host?.tatBao() }
        hienDomAn()   // chạm sớm khi đốm mới chưa kịp nảy ra: cho hiện luôn rồi mới trừ lượt
        stack.append((S.copy(), taps - mat, j)); nhayLui = false; nhayLai = false
        let next: [Int]? = rest && plan?.first == j ? Array(plan!.dropFirst()) : nil
        let cu = L.lamps.indices.filter { Engine.lit(S, $0) }
        let k0 = S.k
        Engine.press(L, S, j)
        if let lop = lop {
            // đèn hẹn giờ vừa hết lượt sau lần chạm này: tắt hẳn, khói bốc lên (fxTat của web)
            if L.hanMax > 0 && S.k != k0 { for (i, l) in L.lamps.enumerated() where l.han > 0 && l.han == S.k && !Engine.lit(S, i) && !cu.contains(i) { lop.den(lampBody(l), l.c, on: false, j: i) } }
            for i in cu where L.lamps[i].nen { lop.den(lampBody(L.lamps[i]), L.lamps[i].c, on: false, j: i) }   // bản 21/12: chỉ đèn nến mới phụt khói khi tắt
            lop.den(lampBody(L.lamps[j]), L.lamps[j].c, on: true, j: j)
        }
        pressAt[j] = time; luiVua = false
        if S.k != k0 { latAt = time }
        // fxLamp của web: đẩy lò xo nhún của đèn (soft64 = .5 khi chơi đêm): đèn bật 4,6·.5, đèn vừa tắt −2·.5
        if !calmV, j < lampSp.count {
            for i in cu where i < lampSp.count { lampSp[i].y = -1 }
            if L.hanMax > 0 && S.k != k0 { for (i, l) in L.lamps.enumerated() where i < lampSp.count && l.han > 0 && l.han == S.k && !Engine.lit(S, i) && !cu.contains(i) { lampSp[i].y = -1 } }
            lampSp[j].y = 2.3
        }
        if j < loe.count { loe[j] = 0.3 }   // DIU.loe của bản 5 map
        if !luotMo { batLuot() }
        if taps == 0 { tap1 = choiS }
        taps += 1; rest = false; forget(); plan = next; hintWait = false
        if !calmV && han > 0 { let b = lampBody(L.lamps[j]); host?.domBay(CGPoint(x: ox + b.x * cs, y: oy + b.y * cs)) }
        sfx.play("on_\(COL[L.lamps[j].c])", pan: pan(L.lamps[j].i))
        host?.haptic("light")
        if !led { host?.say(nil, warn: false) }
        if coDay { daCham(j) }
        host?.hud()
    }

    private func pan(_ cell: Int) -> Float { Float(((CGFloat(cell % L.W) + 0.5) / CGFloat(L.W) * 2 - 1) * 0.7) }

    /** Người chơi bấm nút Gợi ý. */
    func bamGoiY() {
        yenT = 0; lacGY = 0
        if !led { progress.tuBam += 1 }
        if tuLam {
            _ = GameView.dayLanDau("goiy"); tatCanh()
            if nhayLui && !stack.isEmpty { host?.bao(Chu.T("mt_het", ["b": Chu.T("lui")]), 4); return }
        }
        hint()
    }

    /** Gợi ý: đàn còn bay thì đợi dừng hẳn; đứng yên thì tìm đường (luồng riêng) rồi chỉ đèn đầu tiên. */
    func hint() {
        if Engine.won(S) || over && !Engine.lost(S) { return }
        if !rest || over { hintWait = true; return }
        hintWait = false
        if han > 0 && sparks < 1 { return }
        cue = -1
        let k = Engine.key(S)
        let tinh: (@escaping () -> Void) -> Void = { [weak self] xong in
            guard let self = self else { return }
            if self.plan != nil { xong(); return }
            self.calc += 1
            let id = self.calc, Lc = self.L!, st = self.S.copy(), con = self.han > 0 ? self.sparks : 1_000_000_000
            let diThong = self.li == 1   // Level 2: con vàng đi trước, con đỏ đang bị nó chắn
            self.worker.async {
                let r = Engine.goiY(Lc, st, con: con, diThong: diThong)
                DispatchQueue.main.async { if id == self.calc { self.plan = r.path; self.planCho = r.chan; xong() } }
            }
        }
        if !led && !Progress.GY_VOHAN && progress.conGoi(li) < 1 && !progress.daGoiO(li, k) {
            // hết gợi ý: còn đường thì mời đổi hạt sương (hoặc báo hết), hết đường thì nhắc Lùi lại
            tinh { [weak self] in
                guard let self = self, !self.over, self.rest else { return }
                if self.plan?.isEmpty ?? true { self.chiLui() }
                else if self.progress.suong >= Progress.GIA_GY { Do.su("hint_empty", ["level": self.li + 1, "dew_balance": self.progress.suong, "can_afford": true]); self.host?.doiGoiY() }
                else { Do.su("hint_empty", ["level": self.li + 1, "dew_balance": self.progress.suong, "can_afford": false]); self.host?.bao(Chu.T("hety")); self.host?.haptic("rigid") }
            }
            return
        }
        tinh { [weak self] in
            guard let self = self else { return }
            if let p = self.plan, !p.isEmpty {
                self.cue = p[0]; self.idleCue = 0
                if self.planCho { self.host?.bao(Chu.T("choluot")) }
                if !self.led && !Progress.GY_VOHAN {
                    let moi = !self.progress.daGoiO(self.li, k)
                    self.progress.dungGoi(self.li, k)
                    if moi { self.goiN += 1; Do.su("hint_used", ["level": self.li + 1, "pool": "level", "hints_left": max(0, self.goiCon), "taps": self.taps, "after_nudge": self.sauNhac]) }
                }
                if self.led { self.goiN += 1 }
                self.host?.haptic("soft")
            } else { self.chiLui() }
            self.host?.hud()
        }
    }

    /** Hết đường về nhà từ đây: nháy Lùi lại; không lùi được nữa thì nháy Chơi lại. */
    private func chiLui() {
        let lai = han > 0 && (ban.par + mat > han || stack.isEmpty) || !led && luiCon < 1 && !Engine.lost(S)
        host?.bao(Chu.T(lai ? "nenlai" : "luimot")); host?.haptic("rigid")
        nhayLui = !lai && !stack.isEmpty; nhayLai = lai
        host?.hud()
    }

    /** Bản thử cho máy tự chơi (-choiDai) thì không chấm trình độ, để không đổi nhóm của người đang dùng máy. */
    private var chamDiem: Bool {
        #if DEBUG
        return !DoDai.bat
        #else
        return true
        #endif
    }

    /** Vướng mạng nhện hoặc kẹt đủ số lần thì lắc nút Gợi ý (nhóm Đang học: ngay lần đầu). */
    private func laKho(_ ly: String) {
        khoN += 1
        if khoN >= progress.td.khoLac { khoN = 0; lacGY += 1; nhacGoiY(ly) }
    }

    /** Màn có đèn hẹn giờ, nến hay cổng có thể kẹt: đàn vừa dừng thì bộ giải xem thử, hết đường về thì báo ngay (xetKet của bản Android). */
    private func xetKet() {
        guard ban.ket, !led, !over, taps > 0, sparks > 0, !Engine.won(S) else { return }
        calc += 1
        let id = calc, Lc = L!, st = S.copy()
        worker.async { [weak self] in
            let r = Engine.solve(Lc, st, cap: 250000)
            guard r.path == nil, !r.cap else { return }
            DispatchQueue.main.async {
                guard let self = self, id == self.calc, !self.over, self.rest else { return }
                self.ketN += 1; self.laKho("stuck")
                self.host?.say(Chu.T("ket"), warn: true); self.host?.haptic("rigid"); self.sfx.play("off", vol: 0.7)
                let lai = self.luiCon < 1 || self.stack.isEmpty
                self.nhayLui = !lai; self.nhayLai = lai
                self.host?.hud()
            }
        }
    }

    /** Màn dạy luật: tự tìm đường và đặt bàn tay chỉ vào đèn cần chạm. */
    private func tuChi() {
        guard led, !over, rest, cue < 0, !Engine.won(S) else { return }
        calc += 1
        let id = calc, Lc = L!, st = S.copy()
        worker.async { [weak self] in
            let r = Engine.solve(Lc, st, cap: 60000)
            DispatchQueue.main.async {
                guard let self = self, id == self.calc, !self.over, self.rest else { return }
                if let p = r.path, !p.isEmpty { self.plan = p; self.cue = p[0]; self.idleCue = 0 }
            }
        }
    }

    // ---------- màn dạy (day.js của web, bản 21/12) ----------
    /** Một bước của bài dạy: y chiếu một khoảnh khắc (kèm ô của đèn khi cần), cham chạm đúng đèn ở ô (x, y), bay đợi đàn dừng, lui bấm Lùi lại, tu tự chơi. */
    private enum Buoc { case y(String, [Int]?), cham([Int]), bay, lui, tu }
    /**
     5 level đầu "Mật thất" (user chốt 27/12/2026). Level 1 chỉ dạy "chạm đèn, đom đóm bay tới"; Level 2–5 tự chơi,
     mắc ở đâu thì dạy ở đó đúng một lần (nhớ cả khi tắt app). Chữ không chặn tay: chạm đèn là chữ tắt, đom đóm bay ngay.
     Ô ở Level 1 là ô của đèn duy nhất trong levels.json.
     */
    private static let DAY: [[Buoc]] = [[.cham([1, 1]), .bay], [.tu], [.tu], [.tu], [.tu]]
    /** Mỗi khoảnh khắc chiếu bao lâu (giây); chưa hết thì chưa chạm được gì. */
    /// base 6.1 F16 (Android): mỗi khoảnh khắc chiếu dài thêm 1 giây để kịp đọc câu giải thích.
    private static let DAI: [String: Double] = ["muc": 1.1, "toiden": 1.1, "cua": 1.6, "mac": 1.2, "duong": 1.2, "chan": 1.5, "con": 1.0, "cho": 1.2, "pha": 1.3, "thieu": 1.6, "het": 0.9, "sang": 0.5].mapValues { $0 + 1 }
    private static let DOSAI = UIColor(hex: "#ff7063"), XANH = UIColor(hex: "#8bf6b6"), VANG = UIColor(hex: "#ffce61")
    /** Đường bay mẫu của một đèn (tutorialRoute của web): các điểm theo ô, đàn nào bay, đèn nào, kết thúc ra sao. */
    private struct DuongCT { let diem: [CGPoint]; let k: Int; let j: Int; let end: String; let block: Int }
    /** Một khoảnh khắc đang chiếu (d của web). */
    private struct Canh { var y: String; var k = -1, m = -1, j = -1, i = -1, c = -1, k2 = -1; var diem: [CGPoint] = []; var r: DuongCT? = nil }
    /** b: bước đang làm · t: giây đã qua trong bước · han: khoảnh khắc chiếu bao lâu · khoa: tới lúc nào mới nhận chạm · don: số chạm dồn · pha: vừa pha màu. */
    private struct DayS { var b = 0; var t: Double = 0; var han: Double = 0; var khoa: Double = 0; var don = 0; var pha = false; var canh: Canh? = nil
        /** Phần tự chơi. cho: đang đợi đàn dừng · nhac: đã đứng yên 5 giây · sai: số lần chạm hỏng hoặc bị chắn · chieu: đang chiếu lời nhận xét. */
        var cho = false; var nhac = false; var sai = 0; var chieu = false }
    private enum Soi { case k(Int), j(Int), i(Int), nha, diem([CGPoint]), tay(Int) }
    private var D = DayS()
    private let lopDay = LopDay()
    private let bongV = BongView()
    /** Màn đang mở có kịch bản dạy dùng được (đủ đèn ở đúng ô). */
    private var dayOK = false
    private var coDay: Bool { led && dayOK }
    private var dayLui: Bool { if coDay, case .lui? = buoc() { return true }; return false }

    /** Đang ở phần tự chơi của Level 2–5. */
    private var tuLam: Bool { if coDay, case .tu? = buoc() { return true }; return false }

    private func buoc() -> Buoc? { coDay && D.b < GameView.DAY[li].count ? GameView.DAY[li][D.b] : nil }
    private func denO(_ o: [Int]) -> Int { L.lamps.firstIndex { $0.i == o[1] * L.W + o[0] } ?? -1 }
    private func conDan(_ w: Swarm) -> Bool { w.st != St.HOME && w.st != St.MERGED }
    /** Ô của bàn → điểm của view (px của web). */
    private func pv(_ p: CGPoint) -> CGPoint { CGPoint(x: ox + p.x * cs, y: oy + p.y * cs) }
    private func oc(_ i: Int) -> CGPoint { CGPoint(x: cx(i), y: cy(i)) }
    private func tren(_ k: Int) -> CGPoint { let a = anchor(k); return CGPoint(x: a.x, y: a.y - 0.1) }

    /** Vào màn: dựng lại bài dạy (batDay của web). */
    private func batDay() {
        D = DayS(); lopDay.soi(nil, mo: 0); lopDay.xoa()
        dayOK = led && li < GameView.DAY.count && GameView.DAY[li].allSatisfy { b in
            switch b { case let .cham(o): return denO(o) >= 0; case let .y(_, o?): return denO(o) >= 0; default: return true }
        }
        if coDay { vaoBuoc() }
    }
    private func tiepBuoc() {
        if progress.stars(li) == 0 { Do.su("tutorial_step", ["level": li + 1, "step": D.b + 1, "step_sec": Int(choiS - khucT0), "wrong_taps": khucSai]) }
        khucT0 = choiS; khucSai = 0
        D.b += 1; vaoBuoc()
    }
    private func vaoBuoc() {
        D.t = 0; cue = -1
        guard let b = buoc() else { lopDay.soi(nil, mo: 0); lopDay.xoa(); host?.hud(); return }
        switch b {
        case let .y(y, o):
            var d = y == "muc" ? Canh(y: "muc") : y == "duong" || y == "thieu" || y == "cua" ? Canh(y: y) : xet()
            if y == "duong" || y == "thieu", let o = o { d.j = denO(o) }
            if y == "cua" { d.k = S.s.firstIndex { $0.st == St.MAZE && L.nb[L.front].contains($0.c) } ?? S.s.firstIndex { $0.st == St.MAZE } ?? 0 }
            chieu(&d); D.canh = d; D.han = GameView.DAI[y] ?? 1
        case let .cham(o):
            let j = denO(o); cue = j; idleCue = 0; lopDay.xoa(); soi([.tay(j)])
        case .lui, .bay, .tu:
            lopDay.xoa(); soi(nil)
        }
        host?.hud()
    }
    /** Sân đổi cỡ: vẽ lại lớp hướng dẫn của bước đang làm (veLaiDay của web). */
    private func veLaiDay() {
        guard coDay, winT < 0 else { return }
        lopDay.xoa()
        switch buoc() {
        case .y?: if var d = D.canh { tinh(&d) }
        case let .cham(o)?: soi([.tay(denO(o))])
        default: soi(nil)
        }
    }
    /** Mỗi khung hình: hết giờ chiếu thì sang bước sau; đàn dừng hẳn (hoặc vướng mạng) thì xong bước bay. */
    private func stepDay(_ dt: Double) {
        guard coDay, winT < 0, !(host?.coThe() ?? false), let b = buoc() else { return }
        D.t += dt
        let dung = Engine.lost(S) || rest && !dangPha
        switch b {
        case .y: if D.t >= D.han { tiepBuoc() }
        case .bay: if dung && D.t > 0.4 { tiepBuoc() }
        case .tu: buocTu(dung)
        default: break
        }
    }
    // ---------- Level 2–5: tự chơi, mắc đâu dạy đó ----------
    /** Lần đầu gặp điều k thì trả true và ghi nhớ; những lần sau trả false. */
    private static func dayLanDau(_ k: String) -> Bool { if Prefs.has("day_" + k) { return false }; Prefs.set("day_" + k, 1); return true }
    private func buocTu(_ dung: Bool) {
        if D.chieu && time >= chuHet { D.chieu = false; soi(nil); lopDay.xoa() }
        if D.cho && dung && D.t > 0.25 { nhanXet() }
        else if !D.nhac && !D.cho && rest && D.t > 3 && cue < 0 && !nhayLui { D.nhac = true; host?.hud() }
        if li == 1 && taps == 0 && rest && cue < 0 && goi <= 0.01 && !calmV { goi = 1 }   // Level 2, chưa chạm lần nào: các đèn bấm được sáng nhẹ
    }
    /** Tắt lời nhận xét đang chiếu. */
    private func tatCanh() { chuHet = 0; D.chieu = false; D.t = 0; D.nhac = false; soi(nil); lopDay.xoa() }
    private func noi(_ c: Canh) { var d = c; chieu(&d); D.canh = d; D.chieu = true; host?.hud() }
    /** Đàn vừa dừng: hết đường thì chỉ nút Lùi lại; gặp chuyện chưa từng dạy thì dạy một lần. */
    private func nhanXet() {
        D.cho = false; D.t = 0
        if Engine.won(S) { return }
        if !Engine.lost(S) {
            let r = Engine.solve(L, S.copy(), cap: 4000)
            if r.path == nil && !r.cap {
                nhayLui = !stack.isEmpty; ketN += 1
                host?.bao(Chu.T("mt_het", ["b": Chu.T("lui")]), 4); host?.haptic("rigid"); host?.hud(); return
            }
            if S.s.contains(where: { $0.st == St.MAZE && $0.wait == 2 }), GameView.dayLanDau("cong") { host?.bao(Chu.T("mt_cong"), 4); host?.hud(); return }
        }
        var d = xet()
        if d.y == "mac" || d.y == "chan" { D.sai += 1 }
        if !["mac", "chan", "cho"].contains(d.y), let k = S.s.firstIndex(where: { $0.st == St.MAZE && $0.n < 0 && L.nb[L.front].contains($0.c) }) { d = Canh(y: "cua"); d.k = k }
        if ["mac", "chan", "cho", "cua"].contains(d.y), GameView.dayLanDau(d.y) { noi(d) } else { host?.hud() }
    }
    /** Chạm vào đèn không gọi được đom đóm nào. */
    private func chamHong(_ j: Int) {
        if !rest || D.cho { return }
        D.sai += 1; D.t = 0
        if Engine.hong(L, S, j) { host?.bao(Chu.T("mt_tat"), 1.8) }
        else {
            let c = L.lamps[j].c, h = hoaCua(c)
            let y = Engine.lit(S, j) ? "sang" : h.i >= 0 && !S.s.contains(where: { $0.st == St.MAZE && $0.q == c }) ? "thieu" : "het"
            if GameView.dayLanDau(y) { var d = Canh(y: y); d.j = j; noi(d); return }
        }
        host?.hud()
    }
    /** Bước này có được ấn vào đèn không (duocAn của web). */
    private func duocAn() -> Bool { if case .cham? = buoc() { return true }; return tuLam }
    /** Khoá nhịp: chạm sai, hoặc chạm lúc đang chiếu, thì phải ngừng tay một nhịp mới chạm tiếp được; chạm dồn 4 lần thì hiện đồng hồ cát. */
    private func choCham(_ j: Int) -> Bool {
        if winT >= 0 || over { return false }
        if tuLam { return true }
        let khoa = time < D.khoa
        var nhan = false
        if case let .cham(o)? = buoc() { nhan = denO(o) == j }
        if nhan && !khoa { D.don = 0; return true }
        D.khoa = max(D.khoa, time + (khoa ? 0.45 : 0.6)); D.don += 1
        if D.don >= 4 { D.don = 0; host?.dongHo() }
        if duocAn() { shake[j] = 0.6; sfx.play("off", pan: pan(L.lamps[j].i), vol: 0.6); host?.haptic("rigid") }
        return false
    }
    private func daCham(_ j: Int) {
        if tuLam { tatCanh(); D.cho = true } else if case .cham? = buoc() { tiepBuoc() }
    }
    private func daLui() {
        if tuLam { tatCanh(); D.cho = false; host?.tatBao(); return }
        soi(nil); lopDay.xoa(); if dayLui { tiepBuoc() }
    }

    /** Nhìn thế cờ lúc đàn vừa dừng: chuyện gì đã xảy ra (xet của web). */
    private func xet() -> Canh {
        if Engine.lost(S) {
            var d = Canh(y: "mac"); d.k = S.s.firstIndex { $0.st == St.STUCK } ?? 0
            if let u = stack.last, let r = duongCT(u.2, u.0) { d.diem = r.diem }
            return d
        }
        if let k = S.s.indices.first(where: { S.s[$0].st == St.MAZE && S.s[$0].wait > 0 }), let r = Engine.route(L, S, k), r.block > 0, r.block < r.cells.count {
            let o = r.cells[r.block]
            if let m = S.s.indices.first(where: { $0 != k && S.s[$0].st == St.MAZE && S.s[$0].c == o }) {
                var d = Canh(y: "chan"); d.k = k; d.m = m; d.diem = r.cells.map(oc); return d
            }
        }
        if let h = S.s.indices.first(where: { S.s[$0].st == St.HOLD }), let mx = Engine.MIX[L.flo[S.s[h].c]] {
            let w = S.s[h], c = mx[0] == w.q ? mx[1] : mx[0]
            var d = Canh(y: "cho"); d.k = h; d.i = w.c; d.c = c
            d.k2 = S.s.indices.first { S.s[$0].st == St.MAZE && S.s[$0].q == c } ?? -1
            return d
        }
        if D.pha {
            D.pha = false
            let moi = S.s.indices.first { k in S.s[k].st == St.MAZE && S.s[k].q >= 3 && !L.swarms.contains { $0.c == S.s[k].q } }
            if let k1 = moi ?? S.s.indices.first(where: { S.s[$0].st == St.MAZE }) { var d = Canh(y: "pha"); d.k = k1; d.i = S.s[k1].c; return d }
        }
        let k0 = S.s.indices.first { k in S.s[k].st == St.MAZE && L.lamps.indices.contains { Engine.lit(S, $0) && L.lamps[$0].i == S.s[k].c } }
        var d = Canh(y: S.s.contains { $0.st == St.HOME } ? "con" : "toiden")
        d.k = k0 ?? S.s.indices.first { S.s[$0].st == St.MAZE } ?? 0
        return d
    }
    /** Điểm của một đường bay xem trước (tutorialRoute của web). */
    private func diemCT(_ r: BayTruoc) -> [CGPoint] {
        var diem = r.cells.map(oc)
        diem[0] = r.from
        if r.end == "exit" { diem.append(r.to) } else { diem[diem.count - 1] = r.to }
        return diem
    }
    /** Đường bay của đàn sẽ tới đèn j nếu chạm j từ thế A (duongCT của web). */
    private func duongCT(_ j: Int, _ A: GameState? = nil) -> DuongCT? {
        guard j >= 0, let r = bayTruoc(j, A).first(where: { $0.j == j }) else { return nil }
        return DuongCT(diem: diemCT(r), k: r.k, j: r.j, end: r.end, block: r.stop < 0 ? -1 : r.cells.count)
    }
    /** Đường tránh cho đàn đang chắn: đang làm theo thì lấy đúng đèn của bước kế tiếp. */
    private func thoat(_ m: Int) -> DuongCT? {
        if D.b + 1 < GameView.DAY[li].count, case let .cham(o) = GameView.DAY[li][D.b + 1] { return duongCT(denO(o)) }
        var best: DuongCT?
        for (j, l) in L.lamps.enumerated() where l.c == S.s[m].q && Engine.can(L, S, j) {
            if let q = duongCT(j), q.block < 0, q.end != "web", best == nil || q.diem.count < best!.diem.count { best = q }
        }
        return best
    }
    /** Hoa pha ra màu c: ô của hoa và công thức [màu 1, màu 2, màu ra]. */
    private func hoaCua(_ c: Int) -> (i: Int, m: [Int]) {
        guard let f = (1...3).first(where: { Engine.MIX[$0]?[2] == c }), let m = Engine.MIX[f] else { return (-1, []) }
        return (L.flo.firstIndex(of: f) ?? -1, m)
    }

    /** Chiếu sáng đúng chỗ: phủ tối cả bàn, khoét lỗ mờ quanh những gì cần nhìn (soi của web). nil: tắt. */
    private func soi(_ ds: [Soi]?) {
        guard let ds = ds, L != nil else { lopDay.soi(nil, mo: 0); return }
        var lo: [LopDay.Lo] = []
        func tron(_ p: CGPoint, _ r: CGFloat) { lo.append(.tron(pv(p), r * cs)) }
        func loi(_ p: [CGPoint]) { if p.count > 1 { lo.append(.net(p.map(pv), cs * 1.05)) } }
        for o in ds {
            switch o {
            case let .k(k): if k >= 0 { tron(tren(k), 0.95) }
            case let .j(j): if j >= 0 { tron(lampBody(L.lamps[j]), 1) }
            case let .i(i): if i >= 0 { tron(oc(i), 1.1) }
            case .nha: tron(CGPoint(x: home.x, y: home.y - 0.45), 1.5)
            case let .diem(p): loi(p)
            case let .tay(j):   // lampFocus8: đèn, chỗ bàn tay, đường bay và đàn sẽ bay
                guard j >= 0 else { continue }
                let b = lampBody(L.lamps[j]), phai = pv(b).x + cs * 1.6 > bounds.width
                tron(b, 1.05); tron(CGPoint(x: b.x + (phai ? -0.6 : 0.6), y: b.y + 0.95), 0.95)
                for r in bayTruoc(j) { loi(diemCT(r)); tron(anchor(r.k), 0.9) }
            }
        }
        lopDay.soi(lo, mo: cs * 0.11)
    }
    private func nen(_ d: inout Canh) {
        switch d.y {
        case "muc": soi(S.s.indices.filter { conDan(S.s[$0]) }.map { Soi.k($0) } + [.nha])
        case "toiden", "con": soi([.k(d.k), .nha])
        case "cua": soi([.k(d.k), .i(L.front), .nha])
        case "mac": soi([.diem(d.diem), .k(d.k)])
        case "duong":
            if let r = duongCT(d.j) { d.diem = r.diem; soi([.diem(r.diem), .j(d.j), .k(r.k)]) } else { soi([.j(d.j)]) }
        case "chan":
            d.r = thoat(d.m)
            var ds: [Soi] = [.k(d.k), .k(d.m)]
            if let r = d.r { ds += [.diem(r.diem), .j(r.j)] }
            soi(ds)
        case "cho": soi([.i(d.i)] + (d.k2 >= 0 ? [.k(d.k2)] : []))
        case "pha": soi([.i(d.i)])
        case "thieu": soi([.j(d.j), .i(hoaCua(L.lamps[d.j].c).i)] + S.s.indices.filter { conDan(S.s[$0]) }.map { Soi.k($0) })
        default: soi([.j(d.j)])
        }
    }
    private func chieu(_ d: inout Canh) {
        chuY = d; chuHet = time + (GameView.DAI[d.y] ?? 0)
        lopDay.xoa()
        sfx.play(d.y == "mac" || d.y == "chan" || d.y == "het" ? "off" : "go", rate: 1.15, vol: 0.5)
        tinh(&d)
    }
    /** Vẽ một khoảnh khắc: soi sáng, vệt hạt, dấu (tinh của web). */
    private func tinh(_ d: inout Canh) {
        nen(&d)
        switch d.y {
        case "muc": for k in S.s.indices where conDan(S.s[k]) { cungNha(tren(k), 90) }; timCua()
        case "toiden", "con": cungNha(tren(d.k), 90); timCua()
        case "cua":   // đàn đứng cạnh nhà: ✗; vệt xanh từ đàn qua ô trước cửa vào cửa; ✓ ở nhà (Day.kt của Android)
            let a = tren(d.k), f = oc(L.front)
            dauO(.sai, a.x + (a.x < f.x ? -0.7 : 0.7), a.y - 0.5, 120)
            vetO([oc(S.s[d.k].c), f, CGPoint(x: home.x, y: home.y + 0.3)], GameView.XANH, 420, 600)
            dauO(.dung, home.x + 0.75, home.y - 0.5, 1050)
        case "mac":
            vetO(catNet(d.diem, 0, 0.62), GameView.DOSAI)
            if let e = d.diem.last { dauO(.sai, e.x + 0.62, e.y - 0.62, 290) }
        case "duong": vetO(catNet(d.diem), GameView.XANH, 0, 660); dauO(.dung, home.x + 0.75, home.y - 0.5, 510)
        case "chan":
            let a = oc(S.s[d.k].c), b = oc(S.s[d.m].c), g = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
            dauO(.sai, g.x + (g.x > CGFloat(L.W) / 2 ? -0.76 : 0.76), g.y - 0.08, 45)
            if let r = d.r { vetO(catNet(r.diem, 0.55, 0.1), GameView.VANG, 170, 460) }
        case "cho": if d.k2 >= 0 { guideMix(d.k2, d.i, d.c) }
        case "pha": sen[d.i] = 0.28
        case "thieu":
            let h = hoaCua(L.lamps[d.j].c)
            if h.i >= 0 { for m in h.m.prefix(2) { if let k = S.s.firstIndex(where: { $0.q == m && $0.st == St.MAZE }) { guideMix(k, h.i, m) } } }
        default: break
        }
    }
    /** Bớt hai đầu nét cho khỏi đè lên đàn. */
    private func catNet(_ p0: [CGPoint], _ a: CGFloat = 0.42, _ b: CGFloat = 0.5) -> [CGPoint] {
        var p = p0
        guard p.count > 1 else { return p }
        func cat(_ x: inout CGPoint, _ y: CGPoint, _ n: CGFloat) { let l = max(0.0001, hypot(y.x - x.x, y.y - x.y)), t = min(0.9, n / l); x.x += (y.x - x.x) * t; x.y += (y.y - x.y) * t }
        cat(&p[0], p[1], a); cat(&p[p.count - 1], p[p.count - 2], b)
        return p
    }
    /** Vệt hạt sáng chạy dọc đường cong qua các điểm p (lessonTrail8 của web). */
    private func vetO(_ p: [CGPoint], _ mau: UIColor, _ tre: Double = 0, _ ms: Double = 480) {
        guard p.count > 1 else { return }
        let cg = Cong(p)
        guard cg.T > 0 else { return }
        let n = min(90, max(3, Int((cg.T * cs / 10).rounded())))
        let diem = (0..<n).map { i in pv(cg.at((CGFloat(i) + 0.5) / CGFloat(n) * cg.T)) }
        lopDay.vet(diem, mau: mau, tre: tre, ms: ms, co: min(1.17, max(0.84, cs / 54)), calm: calmV)
    }
    /** Vệt cong từ đàn về cửa nhà (cungNha của web). */
    private func cungNha(_ A: CGPoint, _ tre: Double) {
        let x = A.x, y = A.y - 0.47, dx = cx(L.front) - x, dy = doorY() - y
        let bend = (dx >= 0 ? -1 : 1) * min(1.38, abs(dy) * 0.17)
        let pts = (0...20).map { i -> CGPoint in let t = CGFloat(i) / 20; return CGPoint(x: x + dx * t + bend * 4 * t * (1 - t), y: y + dy * t) }
        vetO(pts, GameView.VANG, tre, 470)
    }
    private func timCua() { dauO(.tim, cx(L.front), doorY() - 0.6 - 0.25, 230) }
    private func dauO(_ d: LopDay.Dau, _ x: CGFloat, _ y: CGFloat, _ tre: Double) {
        lopDay.dau(d, pv(CGPoint(x: x, y: y)), s: max(25, min(40, cs * (d == .tim ? 0.64 : 0.58))), tre: tre / 1000, calm: calmV)
    }
    /** Hạt chỉ đường pha màu: từ đàn k tới hoa i, cong nhẹ, nhấp nháy màu c (guideMix8 của web). */
    private func guideMix(_ k: Int, _ i: Int, _ c: Int) {
        let a = oc(S.s[k].c), b = oc(i), dx = b.x - a.x, dy = b.y - a.y, len = hypot(dx, dy)
        if len < 0.1 { return }
        let pad = min(0.52, 0.28 * len), end = min(0.38, 0.24 * len)
        let n = max(4, min(12, Int(((len - pad - end) * cs / 9).rounded())))
        let hat = (0..<n).map { q -> (p: CGPoint, r: CGFloat, sao: Bool, tre: Double) in
            let t = (CGFloat(q) + 0.5) / CGFloat(n), h = (pad + (len - pad - end) * t) / len, arc = sin(t * .pi) * 0.105
            return (pv(CGPoint(x: a.x + dx * h, y: a.y + dy * h - arc)), min(2.5, cs * 0.038) * (0.75 + 0.32 * sin(t * 3.14)), q % 4 == 2, Double((510 * t - 710).rounded()) / 1000)
        }
        lopDay.pha(hat, mau: UIColor(hex: GameView.HEXD[c]), calm: calmV)
    }

    // ---------- base 6.1 F16 (Day.kt của Android): bong bóng chữ cạnh thứ đang được nói tới ----------
    /** Câu và chỗ đứng của bong bóng: vi 0 = trên điểm neo, 1 = dưới, 2 = giữa trên cùng, 3 = trên nút Lùi lại, 4 = giữa dưới cùng, 5 = trên nút Gợi ý. Toạ độ theo ô. */
    struct BongD { var text = NSAttributedString(); var x: CGFloat = 0; var y: CGFloat = 0; var vi = 2; var tay = false; var lech = false }
    private var chuY: Canh?
    private var chuHet: Double = 0
    /** Câu của từng bước theo màn ('-': lúc đàn đang bay thì ẩn chữ). */
    private static let CAU_BUOC: [[String]] = [
        ["cham", "bay"],
    ]
    private static let HEXB: [UIColor] = ["#FF5A5E", "#5FE08A", "#5CA9FF", "#FFDC5A", "#FF9A35", "#C98BFF"].map { UIColor(hex: $0) }
    private static var day5: [String: Any] { Chu.raw("day5") as? [String: Any] ?? [:] }
    private static let chuThuong: [NSAttributedString.Key: Any] = [.foregroundColor: UIColor(hex: "#FFF3C9")]
    private static func mauChu(_ sb: NSMutableAttributedString, _ c: Int, _ dam: Bool) {
        guard let ds = day5[dam ? "mauD" : "mau"] as? [String], c >= 0, c < ds.count else { return }
        sb.append(NSAttributedString(string: ds[c].replacingOccurrences(of: " ", with: "\u{00A0}"), attributes: [.foregroundColor: HEXB[c], .daMau: true]))
    }
    private static func phep(_ sb: NSMutableAttributedString, _ f: [Int]) {
        mauChu(sb, f[0], false); sb.append(NSAttributedString(string: "\u{00A0}+\u{00A0}", attributes: chuThuong)); mauChu(sb, f[1], false)
        if f.count > 2 { sb.append(NSAttributedString(string: "\u{00A0}=\u{00A0}", attributes: chuThuong)); mauChu(sb, f[2], false) }
    }
    /** cauDay của Android: {m} tên màu đậm có màu, {f} phép pha màu, {n} số, {n|một|nhiều}, {b} tên nút Lùi lại. */
    func cauDay(_ k: String, m: Int = -1, n: Int = 1, f: [Int]? = nil) -> NSAttributedString {
        var t = GameView.day5[k] as? String ?? ""
        if t.isEmpty { return NSAttributedString() }
        if let re = try? NSRegularExpression(pattern: "\\{n\\|([^|}]*)\\|([^}]*)\\}") {
            t = re.stringByReplacingMatches(in: t, range: NSRange(t.startIndex..., in: t), withTemplate: n == 1 ? "$1" : "$2")
        }
        t = t.replacingOccurrences(of: "{n}", with: "\(n)").replacingOccurrences(of: "{b}", with: Chu.T("lui"))
        t = t.replacingOccurrences(of: "đom đóm {m}", with: "đom\u{00A0}đóm\u{00A0}{m}")
        let sb = NSMutableAttributedString(); var buf = ""
        func xa() { if !buf.isEmpty { sb.append(NSAttributedString(string: buf, attributes: GameView.chuThuong)); buf = "" } }
        var i = t.startIndex
        while i < t.endIndex {
            let r = t[i...]
            if r.hasPrefix("{m}") && m >= 0 { xa(); GameView.mauChu(sb, m, true); i = t.index(i, offsetBy: 3) }
            else if r.hasPrefix("{f}"), let f = f, f.count >= 2 { xa(); GameView.phep(sb, f); i = t.index(i, offsetBy: 3) }
            else { buf.append(t[i]); i = t.index(after: i) }
        }
        xa()
        return sb
    }
    /** F17: "Hoa tách màu: (gốc →) a + b". */
    private func cauTach(_ goc: Int, _ a: Int, _ b: Int) -> NSAttributedString {
        let t = GameView.day5["tach"] as? String ?? ""
        guard let r = t.range(of: "{f}") else { return NSAttributedString(string: t, attributes: GameView.chuThuong) }
        let sb = NSMutableAttributedString(string: String(t[..<r.lowerBound]), attributes: GameView.chuThuong)
        if goc >= 0 { GameView.mauChu(sb, goc, false); sb.append(NSAttributedString(string: "\u{00A0}→\u{00A0}", attributes: GameView.chuThuong)) }
        GameView.phep(sb, [a, b]); sb.append(NSAttributedString(string: String(t[r.upperBound...]), attributes: GameView.chuThuong))
        return sb
    }
    private func cauKhac(_ d: Canh?) -> NSAttributedString {
        guard let d = d else { return NSAttributedString() }
        switch d.y {
        case "thieu": let c = L.lamps[d.j].c; let h = hoaCua(c); return cauDay("thieu", m: c, f: h.m.isEmpty ? nil : h.m)
        case "pha":
            guard d.k >= 0, d.k < S.s.count, let f = (1...3).first(where: { Engine.MIX[$0]?[2] == S.s[d.k].q }), let mx = Engine.MIX[f] else { return NSAttributedString() }
            return cauDay("pha", f: mx)
        case "con": return cauDay("con", n: S.s.filter { conDan($0) && $0.st != St.UNBORN }.count)
        case "het", "sang", "cua", "mac", "chan", "cho", "duong", "muc": return cauDay(d.y)
        default: return NSAttributedString()
        }
    }
    private func neo(_ k: String?, _ s: Buoc?) -> BongD? {
        func den(_ j: Int) -> BongD? { guard j >= 0, j < L.lamps.count else { return nil }; let b = lampBody(L.lamps[j]); return BongD(x: b.x, y: b.y - 0.62, vi: 0, tay: true) }
        func dan(_ i: Int) -> BongD? { guard i >= 0, i < S.s.count else { return nil }; let p = oc(S.s[i].c); return BongD(x: p.x, y: p.y - 0.45, vi: 0) }
        func o(_ i: Int) -> BongD { let p = oc(i); return BongD(x: p.x, y: p.y - 0.45, vi: 0) }
        var d: Canh? = nil
        if let c = chuY, time < chuHet { d = c } else if case .y? = s { d = chuY }
        if let d = d, cauKhac(d).length > 0 {
            switch d.y {
            case "cua": let p = oc(L.front); return BongD(x: p.x, y: p.y + 0.5, vi: 1)
            case "muc": return BongD(x: home.x, y: home.y - 1.5, vi: 0)
            case "thieu", "het", "sang", "duong": return d.j >= 0 ? den(d.j) : nil
            case "cho", "pha": return d.i >= 0 ? o(d.i) : nil
            case "chan", "con":
                // đứng trên con cao hơn trong hai con, để không che con đang chắn
                var n = dan(d.k); let m = d.y == "chan" && d.m >= 0 ? dan(d.m) : nil
                if let n0 = n, let m = m, m.y < n0.y { n = m }
                return n.map { BongD(x: $0.x, y: $0.y - 0.4, vi: 0, lech: true) }
            case "mac": return dan(d.k)
            default: return nil
            }
        }
        switch s {
        case let .cham(o)?: return den(denO(o))
        case .lui?: return BongD(vi: 3)
        case .bay?:
            if k == "vaonha" { let p = oc(L.front); return BongD(x: p.x, y: p.y + 0.5, vi: 1) }
            return stack.last.flatMap { den($0.2) }
        default: return nil
        }
    }
    /** Câu và chỗ đứng của bong bóng lúc này; nil = không có gì để nói (bong() của Day.kt). */
    private func bongDay() -> BongD? {
        if winT >= 0 { return nil }
        let s = buoc(), k: String? = li < GameView.CAU_BUOC.count && D.b < GameView.CAU_BUOC[li].count ? GameView.CAU_BUOC[li][D.b] : nil
        var h = chuY != nil && time < chuHet ? cauKhac(chuY) : NSAttributedString()
        if h.length == 0, tuLam {
            if hintPulse() && !bietGoiY { return BongD(text: NSAttributedString(string: Chu.T("mt_goiy"), attributes: GameView.chuThuong), vi: 5) }
            if cue >= 0 && rest { let b = lampBody(L.lamps[cue]); return BongD(text: cauDay("cham", m: L.lamps[cue].c), x: b.x, y: b.y - 0.62, vi: 0, tay: true) }
            return nil   // Level 2–5 tự chơi: không hiện câu nhắc, chỉ còn bong bóng giới thiệu Gợi ý (user 27/12)
        }
        if h.length == 0 {
            switch s {
            case let .cham(o)?: let j = denO(o); h = j >= 0 ? cauDay(k ?? "cham", m: L.lamps[j].c) : NSAttributedString()
            case .y?: h = cauKhac(chuY)
            case .lui?: h = cauDay("lui")
            case .bay?: h = k == "-" ? NSAttributedString() : cauDay(k ?? "bay")
            default: break
            }
        }
        if h.length == 0 { return nil }
        guard var n = neo(k, s) else { return BongD(text: h) }
        n.text = h
        return n
    }
    /** ccBong của Android: câu ở màn đầu gặp cơ chế mới. */
    private func ccBong() -> BongD? {
        guard let c = cc, winT < 0, !(host?.coThe() ?? false) else { return nil }
        if ccDangSu() {
            switch c.su {
            case "congmo": if let i = L.cong.firstIndex(of: true) { return BongD(text: cauDay("congmo"), x: cx(i), y: cy(i) - 0.5, vi: 0) }
            case "vong": if c.ra >= 0 { return BongD(text: cauDay("vong"), x: cx(c.ra), y: cy(c.ra) - 0.5, vi: 0) }
            case "qcvao": return BongD(text: cauDay("qcvao"), x: cx(L.front), y: cy(L.front) - 0.5, vi: 0)
            case "muichan": if c.ra >= 0 { return BongD(text: cauDay("muichan"), x: cx(c.ra), y: cy(c.ra) - 0.5, vi: 0) }
            case "giovoi":
                if let g = L.lamps.firstIndex(where: { $0.han > 0 }) { let b = lampBody(L.lamps[g]); return BongD(text: cauDay("giovoi", n: Engine.conGio(L, S, g)), x: b.x, y: b.y - 0.62, vi: 0) }
            case "tach":
                if c.k >= 0, c.k < S.s.count, c.m >= 0, c.m < S.s.count {
                    let a = S.s[c.k], goc = Engine.tachRa(L.flo[a.c])?[2] ?? -1
                    return BongD(text: cauTach(goc, a.q, S.s[c.m].q), x: cx(a.c), y: cy(a.c) - 0.6, vi: 0)
                }
            default: break
            }
            return nil
        }
        guard c.b < c.path.count else { return nil }
        let j = c.path[c.b]
        if !rest || cue != j { return nil }
        let k = c.goc ? GameView.CC_MAN[li]?[c.b] ?? "cham" : "cham", p = lampBody(L.lamps[j])
        return BongD(text: cauDay(k, m: L.lamps[j].c), x: p.x, y: p.y - 0.62, vi: 0, tay: true)
    }
    /** Mỗi khung hình: đặt câu cho bong bóng (veBong của Android). */
    private func capBong(_ dt: Double) {
        guard L != nil else { return }
        let b = led ? (coDay ? bongDay() : nil) : ccBong()
        var neoPx = CGPoint(x: bounds.width / 2, y: 0)
        if let b = b {
            if b.vi == 5 { neoPx = host?.nutGoiY() ?? CGPoint(x: bounds.width / 2, y: bounds.height - padBottom) }
            else if b.vi == 3 { neoPx = host?.nutLui() ?? CGPoint(x: bounds.width / 2, y: bounds.height - padBottom) }
            else if b.vi != 2 && b.vi != 4 { neoPx = CGPoint(x: ox + b.x * cs, y: oy + b.y * cs) }
        }
        bongV.cap(b, neo: neoPx, tren: padTop, duoi: bounds.height - padBottom, cs: cs, dt: dt)
    }

    /** Hàng chấm tiến độ của phần dạy: mỗi màn dạy một chấm (0 xong / 1 đang làm / 2 chưa tới). */
    func tutorialDots() -> [Int] { (0..<GameView.DAY.count).map { $0 < li ? 0 : $0 == li ? 1 : 2 } }

    // ---------- base 6.1 F17 (Android): dẫn tay ở màn đầu gặp cổng, đồng hồ cát, vòng nấm, hoa tách, mũi tên, nến ----------
    /** path: lời giải còn lại; b: chạm thứ mấy; goc: còn theo lời giải gốc; su: chuyện đang chiếu (sân tối lại, chưa chạm được). */
    private final class CC { var path: [Int]; var b = 0; var goc = true; var su: String?; var suHet: Double = 0; var k = -1, m = -1, ra = -1; init(_ p: [Int]) { path = p } }
    private var cc: CC?
    private var ccMo = false
    private var ccSoi: [CGPoint3]?
    private var ccSoiA: CGFloat = 0
    struct CGPoint3 { let x: CGFloat, y: CGFloat, r: CGFloat }
    private static let CC_MAN: [Int: [Int: String]] = [50: [0: "cong1", 1: "cong2"], 30: [0: "gio1", 2: "gio2"], 60: [1: "vong1", 2: "qc1", 3: "qc2"], 70: [0: "tach1"], 40: [0: "mui1", 2: "mui2"], 80: [2: "nen1", 3: "nen2"]]
    private static let CC_SU = 2.3
    private func ccDangSu() -> Bool { guard let c = cc, c.su != nil else { return false }; return time < c.suHet }
    /** Chỉ khi chưa thắng màn này lần nào. Lời giải tìm ở luồng riêng. */
    private func ccVao() {
        cc = nil; ccSoi = nil; ccMo = false
        if led || GameView.CC_MAN[li] == nil || progress.stars(li) > 0 { return }
        let id = loadId, Lc = L!, st = S.copy()
        ccMo = Engine.moCong(L, S)
        worker.async { [weak self] in
            let r = Engine.solve(Lc, st, cap: 400000)
            DispatchQueue.main.async { guard let self = self, id == self.loadId, let p = r.path, !p.isEmpty else { return }; self.cc = CC(p) }
        }
    }
    /** Lùi lại: tìm lại lời giải từ thế đang đứng, bàn tay dẫn tiếp; từ đó chỉ còn câu "Chạm vào đèn …". */
    private func ccLui() {
        guard let c = cc else { return }
        c.su = nil; ccSoi = nil; ccMo = Engine.moCong(L, S)
        let id = loadId, Lc = L!, st = S.copy()
        worker.async { [weak self] in
            let r = Engine.solve(Lc, st, cap: 400000)
            DispatchQueue.main.async {
                guard let self = self, id == self.loadId, self.cc === c else { return }
                if let p = r.path, !p.isEmpty { c.path = p; c.b = 0; c.goc = false } else { self.cc = nil }
            }
        }
    }
    /** true = chặn lần chạm này: chỉ đèn được chỉ mới bật; chạm đèn khác thì đèn lắc, không mất đốm. */
    private func ccChan(_ j: Int) -> Bool {
        guard let c = cc, !led else { return false }
        if rest && !ccDangSu() && c.b < c.path.count && c.path[c.b] == j && Engine.can(L, S, j) {
            c.b += 1
            if li == 30 && c.goc && c.b == 1 { after(0.25) { [weak self] in self?.ccSu("giovoi") } }   // F47
            if li == 40 && c.goc && c.b == 3 { let mc = L.lamps[j].c; after(0.25) { [weak self] in self?.ccSu("muichan", m: mc) } }   // F48
            return false
        }
        if j < shake.count { shake[j] = 0.6 }
        sfx.play("off", pan: pan(L.lamps[j].i), vol: 0.6); host?.haptic("rigid")
        return true
    }
    private func ccSu(_ y: String, k: Int = -1, m: Int = -1, ra: Int = -1) {
        guard let c = cc, !led, winT < 0 else { return }
        c.su = y; c.suHet = time + GameView.CC_SU; c.k = k; c.m = m; c.ra = ra; cue = -1
        var o: [CGPoint3] = []
        switch y {
        case "congmo": for i in 0..<L.N where L.cong[i] || L.nut[i] { o.append(CGPoint3(x: cx(i), y: cy(i), r: 1.05)) }
        case "vong": for i in L.vong { o.append(CGPoint3(x: cx(i), y: cy(i), r: 1.15)) }
        case "tach": if k >= 0 && k < S.s.count { o.append(CGPoint3(x: cx(S.s[k].c), y: cy(S.s[k].c), r: 1.3)) }
        case "giovoi": if let g = L.lamps.firstIndex(where: { $0.han > 0 }) { let b = lampBody(L.lamps[g]); o.append(CGPoint3(x: b.x, y: b.y, r: 1.05)) }
        case "muichan":
            let kk = S.s.firstIndex { $0.st == St.MAZE && $0.q == m }
            let tren = Set(kk.flatMap { Engine.route(L, S, $0)?.cells } ?? [])
            c.ra = (0..<L.N).first { L.mui[$0] >= 0 && !tren.contains($0) } ?? -1
            if c.ra >= 0 { o.append(CGPoint3(x: cx(c.ra), y: cy(c.ra), r: 1.05)) }
        default: break
        }
        ccSoi = o.isEmpty ? nil : o
    }
    private func ccBuoc() {
        guard let c = cc else { return }
        if c.su != nil && !ccDangSu() { c.su = nil; ccSoi = nil }
        if over || winT >= 0 || ccDangSu() { return }
        guard c.b < c.path.count else { return }
        let j = c.path[c.b]
        if rest && Engine.can(L, S, j) && cue != j { cue = j; idleCue = 0 }
    }
    /** Lúc cơ chế xảy ra: sân tối đi, chỉ sáng chỗ đó (veSoiCC của Android). Vẽ theo ô. */
    private func veSoiCC(_ g: CGContext) {
        let dang = ccDangSu() && ccSoi != nil
        ccSoiA = dang ? min(1, ccSoiA + 0.08) : max(0, ccSoiA - 0.08)
        guard ccSoiA > 0, let o = ccSoi else { return }
        let p = CGMutablePath()
        p.addRect(CGRect(x: -ox / cs - 1, y: -oy / cs - 1, width: bounds.width / cs + 2, height: bounds.height / cs + 2))
        for q in o { p.addEllipse(in: CGRect(x: q.x - q.r, y: q.y - q.r, width: 2 * q.r, height: 2 * q.r)) }
        g.addPath(p); g.setFillColor(UIColor(5, 8, 26, Int(150 * ccSoiA)).cgColor); g.fillPath(using: .evenOdd)
        g.setLineWidth(0.06); g.setStrokeColor(UIColor(255, 226, 160, Int(120 * ccSoiA)).cgColor)
        for q in o { g.strokeEllipse(in: CGRect(x: q.x - q.r, y: q.y - q.r, width: 2 * q.r, height: 2 * q.r)) }
    }


    /** Ngồi yên 15 giây (nhóm Đang học: 8 giây) ở màn thường: lắc nút Gợi ý để mời bấm. */
    private func demYen(_ dt: Double) {
        if led || !rest || over || winT >= 0 || hold != nil || (host?.coThe() ?? false) { yenT = 0; return }
        yenT += dt
        if yenT >= progress.td.yenLac { yenT = 0; lacGY += 1; nhacGoiY("idle"); host?.hud() }
    }

    /** Có đàn sẽ bay thẳng vào mạng nhện nếu bật đèn j không. */
    private func duongXau(_ j: Int) -> Bool {
        let T = S.copy(); if !Engine.press(L, T, j) { return false }
        let c = L.lamps[j].c
        return T.s.indices.contains { k in T.s[k].st == St.MAZE && T.s[k].q == c && Engine.route(L, T, k)?.end == "web" }
    }

    // ---------- vòng lặp ----------
    func resume() {
        if running { return }
        running = true; lastTs = 0; yenLau = 0; khung30 = false
        let l = CADisplayLink(target: self, selector: #selector(frame(_:)))
        l.add(to: .main, forMode: .common); link = l
    }
    /**
     Tối ưu nhiệt (21/12): người chơi ngồi nghĩ (đàn đã dừng, không chạm, không hiệu ứng nào đang chạy) quá 1,5 giây
     thì vẽ 30 khung/giây; vừa chạm hay có gì chuyển động là về 60 ngay. Lúc yên chỉ còn nhịp trang trí chậm (đom đóm thở, đèn loé),
     30 khung/giây nhìn không khác mà máy bớt nửa việc vẽ.
     */
    private var yenLau: Double = 0, khung30 = false
    private func nhipVe(_ dt: Double) {
        let yen = rest && !over && winT < 0 && outT < 0 && hold == nil && pha.isEmpty && hut.isEmpty && rip.isEmpty && denNha.isEmpty && fadeVao >= 1
        yenLau = yen ? yenLau + dt : 0
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "goNhip"), Int(time * 2) != Int((time - dt) * 2) { print("nhipVe rest", rest, "over", over, "winT", winT, "outT", outT, "hold", hold != nil, "pha", pha.count, "hut", hut.count, "rip", rip.count, "denNha", denNha.count, "fade", fadeVao, "khung30", khung30) }
        if UserDefaults.standard.bool(forKey: "khong30") { return }   // -khong30 1: tắt để đo so sánh
        #endif
        datNhip(yenLau > 1.5)
    }
    private func datNhip(_ ba: Bool) {
        guard ba != khung30, let l = link else { return }
        khung30 = ba
        l.preferredFrameRateRange = ba ? CAFrameRateRange(minimum: 30, maximum: 30, preferred: 30) : .default
    }
    func pause() { running = false; link?.invalidate(); link = nil }

    /** Bản thử tìm phần nặng (-tatBan bit): 1 bỏ cả lớp dong, 2 bỏ hai lớp quầng, 4 bỏ ảnh đèn/gạch/đàn, 8 bỏ bóng mờ, 16 bỏ quầng vẽ ngay trên dong, 32 bỏ lượt ánh sáng. */
    #if DEBUG
    private let tatBan = UserDefaults.standard.integer(forKey: "tatBan")
    #else
    private let tatBan = 0
    #endif
    #if DEBUG
    /** Đo khung hình bàn chơi khi mở bằng -doBan 1: 6 giây sau 2 giây đầu, ghi Documents/fps-ban.txt. */
    private var doN = 0, doT0: CFTimeInterval = 0, doMax: CFTimeInterval = 0, doXong = false, doBD: CFTimeInterval = 0
    /** -doThang 1: đo riêng quãng cảnh thắng trên bàn chơi (từ lúc đàn cuối về nhà tới lúc thẻ hiện). */
    private var thT0: Double = 0, thN = 0, thMax: Double = 0, thVe = 0, thBo = 0, thXong = false, thCham: [String] = []
    private func doThang(_ l: CADisplayLink) {
        guard !thXong, UserDefaults.standard.bool(forKey: "doThang"), lastTs > 0, winT >= 0 else { return }
        if thT0 == 0 { thT0 = l.timestamp; thVe = lop?.daVe ?? 0; thBo = lop?.boQua ?? 0; return }
        thN += 1; thMax = max(thMax, l.timestamp - lastTs)
        if l.timestamp - lastTs > 0.024 { thCham.append(String(format: "%.2f:%.0f", winT, (l.timestamp - lastTs) * 1000)) }
        guard winT >= 2.5 else { return }
        thXong = true
        let fps = Double(thN) / (l.timestamp - thT0)
        let dongGhi = String(format: "%@ | màn %d | cảnh thắng trên bàn | %.1f khung/giây | khung chậm nhất %.1f ms | hạt: vẽ %d bỏ %d nhiều nhất %d | khung chậm (giây:ms) %@\n", ISO8601DateFormatter().string(from: Date()), li + 1, fps, thMax * 1000, (lop?.daVe ?? 0) - thVe, (lop?.boQua ?? 0) - thBo, lop?.nhieuNhat ?? -1, thCham.joined(separator: " "))
        print(dongGhi)
        if let d = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?.appendingPathComponent("fps-ban.txt") {
            if let h = try? FileHandle(forWritingTo: d) { h.seekToEndOfFile(); h.write(dongGhi.data(using: .utf8)!); h.closeFile() } else { try? dongGhi.write(to: d, atomically: true, encoding: .utf8) }
        }
    }
    private func doKhung(_ l: CADisplayLink) {
        doThang(l)
        guard !doXong, UserDefaults.standard.bool(forKey: "doBan"), lastTs > 0 else { return }
        if doBD == 0 { doBD = l.timestamp }
        if l.timestamp - doBD < 2 { return }
        if doT0 == 0 { doT0 = l.timestamp; return }
        doN += 1; doMax = max(doMax, l.timestamp - lastTs)
        guard l.timestamp - doT0 >= 6 else { return }
        doXong = true
        let fps = Double(doN) / (l.timestamp - doT0)
        let dongGhi = String(format: "%@ | màn %d | bàn chơi | %.1f khung/giây | khung chậm nhất %.1f ms | tỉ lệ dong %.1f quầng %.1f | ảnh sẵn %d | tắt %d | hạt: vẽ %d bỏ %d nhiều nhất %d\n", ISO8601DateFormatter().string(from: Date()), li + 1, fps, doMax * 1000, dong.contentScaleFactor, quangD.contentScaleFactor, coSan.count, tatBan, lop?.daVe ?? -1, lop?.boQua ?? -1, lop?.nhieuNhat ?? -1)
        print(dongGhi)
        if let d = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?.appendingPathComponent("fps-ban.txt") {
            if let h = try? FileHandle(forWritingTo: d) { h.seekToEndOfFile(); h.write(dongGhi.data(using: .utf8)!); h.closeFile() } else { try? dongGhi.write(to: d, atomically: true, encoding: .utf8) }
        }
    }
    #endif

    #if DEBUG
    /** -thuLop 1: cứ 1,2 giây bật một đèn (như nút thử "chạm" của web); -thuLop 2: lần lượt bật đèn, lùi, tách, vướng, hết đốm. */
    private var thuT: Double = 0, thuN = 0
    /** -choiDai 1: tự chơi lâu để đo máy. Màn dạy làm theo bài dạy; màn thường tìm lời giải ở luồng riêng rồi chạm, mỗi lượt cách ~0,9 s. */
    fileprivate var daiT: Double = 0, daiTim = false
    private func tuChoiDai(_ dt: Double) {
        if host?.coThe() ?? false { daiT = 0; return }
        if UserDefaults.standard.integer(forKey: "choiDai") == 3 && !coDay { choiNguoi(dt); return }
        if UserDefaults.standard.integer(forKey: "choiDai") == 2 { return }   // -choiDai 2: chỉ ghi số đo, không tự chơi
        daiT += dt
        if coDay && !tuLam {
            if case let .cham(o)? = buoc(), D.t > 1.0, rest { tap(denO(o)) }
            else if dayLui, D.t > 1.4 { lui(); host?.hud() }
            return
        }
        // -nghi <giây>: thời gian "nghĩ" giữa hai lượt chạm (mặc định 0,9 s)
        let nghi = max(0.9, UserDefaults.standard.double(forKey: "nghi"))
        guard daiT > nghi, !daiTim, rest, !over, hold == nil, !dangPha, winT < 0, !Engine.won(S) else { return }
        daiT = 0; daiTim = true
        let id = loadId, n = taps, Lc = L!, st = S.copy()
        worker.async { [weak self] in
            let j = Engine.solve(Lc, st, cap: 60000).path?.first
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.daiTim = false
                if let j = j, id == self.loadId, n == self.taps, self.rest, !self.over { self.tap(j) }
            }
        }
    }
    /** -quay: tự chơi cho máy quay video Luật chơi (QuayLuat). */
    private var quayT: Double = -1.6, quayN = 0, quayXong = false
    private var nguoiCho = 1.0
    private func tuQuay(_ dt: Double) {
        quayT += dt
        cc = nil; bongV.isHidden = true
        if quayT < 0 { return }
        QuayLuat.che.isHidden = winT < 1.02
        if winT >= 1.02 && !quayXong { quayXong = true; DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { print("QUAY-XONG"); fflush(stdout) } }
        if winT >= 0 { return }
        if let m = QuayLuat.mini {
            guard quayN < m.cham.count, rest, !over, !dangPha else { if quayN > 0 { quayT = 0 }; return }
            if quayT > 0.15 && cue != m.cham[quayN] { cue = m.cham[quayN]; idleCue = 0 }
            if quayT > 1.1 { cue = -1; quayN += 1; quayT = 0; tap(m.cham[quayN - 1]) }
        } else if coDay {
            if case let .cham(o)? = buoc(), D.t > 0.95, rest { tap(denO(o)) } else if dayLui, D.t > 1.2 { lui(); host?.hud() }
        }
    }
    private var thuVao = 0.0
    private func thuLop(_ lop: Lop, _ dt: Double) {
        let m = UserDefaults.standard.integer(forKey: "thuLop")
        guard m > 0, !L.lamps.isEmpty else { return }
        thuT += dt
        if m == 5 {   // thử chạm nhà một lần sau 1,5 giây (frame() đứng hình khi nhịp gọi còn 0,7)
            if thuT > 1.5 && thuN == 0 { thuN = 1; chamNha() }
            return
        }
        if m == 6 {   // -thuLop 6 -chamO <ô>: chạm một lần, sau 1,2 giây, cái đèn đứng ở ô đó (đánh số ô như web)
            let o = UserDefaults.standard.integer(forKey: "chamO")
            if thuT > 1.2 && thuN == 0, let j = L.lamps.firstIndex(where: { $0.i == o }) { thuN = 1; tap(j) }
            // -chamLai 1: chạm lại đúng đèn đó ở giây 2,8 (đèn đã sáng → vòng trắng quanh đàn màu đó)
            if thuT > 2.8 && thuN == 1 && UserDefaults.standard.bool(forKey: "chamLai"), let j = L.lamps.firstIndex(where: { $0.i == o }) { thuN = 2; tap(j) }
            return
        }
        if m == 12 {   // -thuLop 12 -thuThua LMLL: 3 giây sau khi vào màn thì tiêu gần hết lượt rồi chạm một đèn không thắng, để thua nhanh (kèm -khongLuu 1)
            if !rest || over || winT >= 0 || time - thuVao < 3 { thuT = 0; return }
            if thuT < 0.3 || han < 1 { return }
            thuT = 0
            let ds = L.lamps.indices.filter { j in
                if !Engine.can(L, S, j) { return false }
                let s2 = S.copy(); Engine.press(L, s2, j)
                var n = 0; while Engine.step(L, s2, K, { _, _, _ in }) && n < 4000 { n += 1 }
                return !Engine.won(s2) && !Engine.lost(s2)
            }
            if let j = ds.randomElement() { taps = max(taps, han - 1); tap(j) }
            return
        }
        if m == 11 {   // -thuLop 11 -chamD 0,3,2: chạm lần lượt các đèn theo số thứ tự, như "--es cham" của bản Android (để so hai máy ảo cùng thế cờ)
            let ds = (UserDefaults.standard.string(forKey: "chamD") ?? "").split(separator: ",").compactMap { Int($0) }
            if !rest || over || thuN >= ds.count { thuT = 0 } else if thuT > 0.6 { thuT = 0; let j = ds[thuN]; thuN += 1; if j < L.lamps.count { tap(j) } }
            return
        }
        if m == 7 {   // thử chạm vào đàn 0 mỗi 2 giây: đèn cùng màu sáng lên
            if thuT > 1.2 { thuT = -0.8; khop = (S.s[0].q, time) }
            return
        }
        if m == 8 {   // -thuLop 8: sau 1,2 giây hiện bàn tay gợi ý theo lời giải (không trừ lượt gợi ý)
            if thuT > 1.2 && thuN == 0 && rest, let j = Engine.solve(L, S.copy(), cap: 60000).path?.first { thuN = 1; cue = j }
            return
        }
        if m == 9 {   // -thuLop 9 -giuO <ô>: sau 1,2 giây giữ ngón tay trên đèn ở ô đó (xem trước đường bay)
            let o = UserDefaults.standard.integer(forKey: "giuO")
            if thuT > 1.2 && thuN == 0 && rest, let j = L.lamps.firstIndex(where: { $0.i == o }) { thuN = 1; hold = Hold(j: j, t0: now() - 1, show: true) }
            return
        }
        if m == 13 {   // -thuLop 13 -bamO 38,15: chạm lần lượt đèn ở các ô đó, mỗi lượt cách 3 giây (số âm: bấm Lùi lại; 0: bấm Gợi ý)
            let ds = (UserDefaults.standard.string(forKey: "bamO") ?? "").split(separator: ",").compactMap { Int($0) }
            if thuT > 3, thuN < ds.count { let o = ds[thuN]; thuT = 0; thuN += 1; if o < 0 { lui(); host?.hud() } else if o == 0 { bamGoiY() } else if let j = L.lamps.firstIndex(where: { $0.i == o }) { tap(j) } }
            return
        }
        if m == 10 {   // -thuLop 10: tự làm theo bài dạy: bước chạm thì 1 giây sau chạm đúng đèn, bước Lùi lại thì 1,4 giây sau bấm
            if host?.coThe() ?? false { return }
            if case let .cham(o)? = buoc(), D.t > 1.0, rest { tap(denO(o)) }
            else if dayLui, D.t > 1.4 { lui(); host?.hud() }
            return
        }
        if m == 4 {   // thử lớp xám hết đốm một lần sau 1,5 giây
            if thuT > 1.5 && thuN == 0 { thuN = 1; lop.hetDom(danTrenBan(), rong: L.W) }
            return
        }
        if m == 3 {   // tự chơi theo lời giải, mỗi lượt khi đàn đã dừng
            if thuT > 0.8 && rest && !over && hold == nil && !dangPha, let j = Engine.solve(L, S.copy(), cap: 60000).path?.first { thuT = 0; tap(j) }
            return
        }
        if thuT < 1.2 { return }
        thuT = 0; thuN += 1
        let j = thuN % L.lamps.count, l = L.lamps[j]
        if thuN == 1 { print("LOP ok:", lop.ok, "hạt:", lop.soHat) }
        switch m == 2 ? thuN % 5 : 0 {
        case 1: lop.lui(danTrenBan())
        case 2: let w = S.s[0]; lop.tach(CGPoint(x: cx(w.c), y: cy(w.c)), 0, 2)
        case 3: let w = S.s[0]; lop.mang(CGPoint(x: cx(w.c), y: cy(w.c)), w.q)
        case 4: lop.thang(nha: home, rong: L.W, cao: L.H, den: L.lamps.map { (lampBody($0), $0.c) })
        default: lop.den(lampBody(l), l.c, on: true, j: j)
        }
    }
    #endif

    @objc private func frame(_ l: CADisplayLink) {
        #if DEBUG
        doKhung(l)
        let kd = CACurrentMediaTime(); defer { DoKhuc.nang("khung bàn", kd) }
        #endif
        var dt = lastTs == 0 ? 0 : min(0.05, l.timestamp - lastTs)
        #if DEBUG
        // -dungThang b: đứng hình khi cảnh thắng tới mốc b (đồng hồ web) để chụp so với bản web
        let dungB = UserDefaults.standard.double(forKey: "dungThang")
        if dungB > 0 && Double(winB) >= dungB { dt = 0 }
        // -dungPha p: đứng hình khi cảnh pha màu đi được p (1 = lúc chạm nhau) để chụp
        let dungP = UserDefaults.standard.double(forKey: "dungPha")
        if dungP > 0, let o = pha.first, Double(o.t / XOAY) >= dungP { dt = 0 }
        // -dungHut u: đứng hình khi đàn đầu tiên bị hút qua cửa được u (1 = lọt hẳn; 1,3 ≈ lúc khen và bung tia)
        let dungH = UserDefaults.standard.double(forKey: "dungHut")
        if dungH > 0, let h = hut.values.first, (time - h.t) / (DD * 0.9) >= dungH { dt = 0 }
        if UserDefaults.standard.integer(forKey: "thuLop") == 5 && thuN == 1 && goi <= 0.7 { dt = 0 }
        // -dungCong p: đứng hình khi cú nhảy qua vòng nấm đi được p (0,5 = đổi sang vòng ra)
        let dungC = UserDefaults.standard.double(forKey: "dungCong")
        if dungC > 0, let o = congNam, Double(o.p) >= dungC { dt = 0 }
        #endif
        lastTs = l.timestamp
        if bg == nil { dt = 0 }   // nền màn mới chưa xong: màn còn che kín, đồng hồ đứng chờ để hiệu ứng vào màn không chạy mất
        #if DEBUG
        if L != nil && SoatLoi.tocDo > 1 { for _ in 1..<SoatLoi.tocDo { update(dt) } }
        #endif
        if L != nil { update(dt); nhipVe(dt) }
        if let anh = anh, L != nil, tatBan & 32 == 0 {
            let t: CGFloat = calmV ? GameView.T_CALM : CGFloat(time)
            anh.ve(bounds.size, bg?.scale ?? Net.sc, cs, ox, oy, t) { [unowned self] g in self.veAnh(g, t) }
        }
        if L != nil {
            datChinh(winT >= GameView.WIN_DOOR ? min(1, max(0, winB)) : 0)
            khongKhi(calmV ? GameView.T_CALM : CGFloat(time))
        }
        if let lop = lop, L != nil {
            if winT >= GameView.WIN_DOOR && !daThang { daThang = true; lop.thang(nha: home, rong: L.W, cao: L.H, den: L.lamps.map { (lampBody($0), $0.c) }) }
            lop.nang = winT >= GameView.WIN_DOOR ? Float(winB) : 0
            let ld = Float(winT >= GameView.WIN_DOOR ? min(0.18, CGFloat(dt) * winR) : CGFloat(dt))
            // dải đuôi sau đàn: bản 22/12 chỉ còn ở cảnh thắng
            let thangD = winT >= GameView.WIN_DOOR
            lop.duoi(ld, dau.indices.compactMap { k in
                guard k < S.s.count else { return nil }
                let w = S.s[lead(k)]
                let song = w.st != St.MERGED && w.st != St.UNBORN && dau[k].z > 0.05 && (w.st != St.HOME || thangD)
                return (k, CGPoint(x: dau[k].x, y: dau[k].y), song, w.q, w.n >= 0 || w.st == St.EXIT || thangD)
            })
            lop.buoc(ld, rong: L.W, cao: L.H, den: L.lamps.enumerated().map { (lampBody($1), $1.c, glow[safe: $0] ?? 0) })
            #if DEBUG
            thuLop(lop, dt)
            #endif
            lop.ve(cs: cs, ox: ox, oy: oy)
            let xa = CGFloat(lop.xam) * 0.75
            if abs(xamV.alpha - xa) > 0.004 { xamV.alpha = xa }
            // lớp làm xám (saturationBlendMode) phủ cả màn: không dùng thì ẩn hẳn để bộ ghép hình khỏi trộn nó mỗi khung
            let anXam = xamV.alpha < 0.004
            if xamV.isHidden != anXam { xamV.isHidden = anXam }
        }
        let mo = 1 - 0.62 * toi   // lúc vào màn cả cảnh đã có lớp che cheL
        if abs(quangT.alpha - mo) > 0.004 { quangT.alpha = mo }
        setNeedsDisplay()
    }

    private func events(_ e: String, _ k: Int, _ m: Int) {
        switch e {
        case "stuck":
            let w = S.s[k]; let x = cx(w.c), y = cy(w.c)
            for _ in 0..<16 { let a = CGFloat.random(in: 0...6.283); spark(x + cos(a) * 0.35, y + sin(a) * 0.35, cos(a) * 0.8, sin(a) * 0.8, 0.8, -1) }
            lop?.mang(CGPoint(x: x, y: y), w.q)
            mangN += 1
            laKho("web")
            over = true; stuckT = led ? 0 : 1.7
            sfx.play("mac", pan: pan(w.c)); host?.haptic("mang"); host?.say(Chu.T("mang"), warn: true); host?.hud()
            if !led && !Prefs.has("lm_mang") {
                Prefs.set("lm_mang", 1); let id = loadId
                after(2.1) { [weak self] in if let s = self, s.loadId == id, !s.over, !(s.host?.coThe() ?? false) { s.host?.bao(Chu.T("lm_mang"), 3.6) } }
            }
        case "exit":   // tới ô trước cửa: cửa bắt đầu hút (pullThroughDoor)
            hut[k] = Hut(t: time)
            if li == 60, let c = cc, c.goc, c.b == 3 { ccSu("qcvao") }   // F43
        case "home":   // fxHome: xếp hàng "về tới nhà", lúc đàn lọt hẳn qua cửa mới khen, nảy nhà, sáng chip
            let idx = veNhom[k] ?? { let n = veNhom.count % 5; veNhom[k] = n; return n }()
            let at = max(max(time + 0.08, (hut[k]?.t ?? time) + DD * 0.9), (denNha.last?.at ?? -1) + 0.225)
            denNha.append(VeNha(k: k, idx: idx, at: at)); choChip.insert(k)
            host?.hud()
            if Engine.won(S) {
                ketLuot("win")
                if chamDiem { progress.td.thang(ban, cham: taps, goi: goiN) }
                over = true; winT = 0; cue = -1
                CanhThang.hamNong(kit: kit, li: li)
                #if DEBUG
                DoKhuc.batDau(li)
                #endif
                host?.say(Chu.T("vehet"), warn: false)
                let i = li, id = loadId
                after(0.55) { [weak self] in if self?.li == i && self?.loadId == id { self?.sfx.play("thang") } }
                // bản 21/12: thẻ thắng hiện 1,4 giây sau khi đàn cuối về nhà (WIN_CARD_MS), đúng lúc lớp sáng che kín màn hình (update → nangVao → baoThang).
                // Dự phòng khi nhịp hình đang dừng (vd: vừa mở bảng khác) nên lớp sáng không chạy.
                after(GameView.WIN_THE + 1.2) { [weak self] in if self?.li == i && self?.loadId == id { self?.baoThang() } }
            }
        case "hold":
            let w = S.s[k]
            sfx.play("dau", pan: pan(w.c))
            lop?.dau(CGPoint(x: cx(w.c), y: cy(w.c)), w.q)
            sen[w.c] = 0.45
            for _ in 0..<14 { let a = CGFloat.random(in: 0...6.283); spark(cx(w.c) + cos(a) * 0.3, cy(w.c) - 0.1 + sin(a) * 0.22, cos(a) * 0.5, sin(a) * 0.4 - 0.5, CGFloat.random(in: 0.6...1.3), w.q) }
        case "mix":   // k: đàn đang đậu (đã mang màu mới), m: đàn vừa bay tới nhập vào (onMix + phaBatDau của web)
            let w = S.s[k]
            D.pha = true
            sfx.play(calmV ? "ghep0" : "ghep1", pan: pan(w.c) * 0.62, vol: 1); host?.haptic("soft"); host?.hud()
            if m >= 0 && m < S.s.count, let mx = Engine.MIX[L.flo[w.c]] {
                let cb = S.s[m].q, ca = mx[0] == cb ? mx[1] : mx[0]
                let vt: (Int) -> CGPoint = { j in self.dau[safe: j].map { CGPoint(x: $0.x, y: $0.y) } ?? CGPoint(x: self.cx(w.c), y: self.cy(w.c)) }
                pha.append(Pha(i: w.c, m: k, k: m, a: ca, b: cb, q: w.q, from: [vt(k), vt(m)]))
            }
        case "tach":
            sfx.play("pha", pan: pan(S.s[k].c), rate: 1.15); host?.haptic("medium"); host?.hud()
            // onTach bản 21/12: bỏ gợn sáng, chùm tia và lớp hạt; thay bằng cảnh tách theo nhịp bàn chơi (startSplit8)
            let a = S.s[k]
            sen[a.c] = 0.9
            batChia(a.c, k, m)
            ccSu("tach", k: k, m: m)
        default: break
        }
    }

    private func spark(_ x: CGFloat, _ y: CGFloat, _ vx: CGFloat, _ vy: CGFloat, _ life: CGFloat, _ c: Int) {
        if let lop = lop, lop.ok { lop.spark(x, y, vx, vy, life, c); return }
        if hat.count > 300 { return }
        hat.append(Hat(x: x, y: y, vx: vx, vy: vy, life: life, max: life, r: CGFloat.random(in: 0.05...0.13), c: c))
    }

    private func baoThang() {
        if daBaoThang { return }
        #if DEBUG
        if UserDefaults.standard.double(forKey: "dungThang") > 0 || UserDefaults.standard.double(forKey: "dungHut") > 0 { return }   // đang đứng hình để chụp
        #endif
        daBaoThang = true; host?.won(stars())
    }

    /** Các đốm vừa mua / vừa được tặng nảy ra ở cuối thanh lượt (baoDom của bản Android). */
    private func hienDomAn() {
        if domAn < 1 { return }
        domAn = 0
        host?.hud(); sfx.play("suong"); host?.haptic("medium")
        if them > 0 { host?.bao(Chu.T("congdom", ["n": them])) }
    }

    private func update(_ dt: Double) {
        time += dt
        if luotMo && !over { choiS += dt }
        if !over || S.s.contains(where: { $0.st == St.EXIT }) {
            // đàn nhảy qua vòng nấm có số nhịp riêng (nhipNhay), đàn khác vẫn bay bình thường. Riêng màn nhipCu thì cả ván chậm lại; đổi nhịp giữa chừng thì quy đổi phần dư
            var r = nhipCong()
            acc += dt * r * (winT < 0 && r >= 1 ? GameView.NHIP_BAY : 1)   // PLAY_FLIGHT_RATE: chậm 7% khi không nhảy vòng
            while acc >= TICK {
                acc -= TICK
                let truoc = cc != nil && L.vong.count == 2 ? S.s.map { $0.c } : nil
                let mv = Engine.step(L, S, K, nhay: nhipNhay) { [weak self] e, k, m in self?.events(e, k, m) }
                if let truoc = truoc { for k in S.s.indices where k < truoc.count { let a = truoc[k], b2 = S.s[k].c; if a != b2 && L.vong.contains(a) && L.vong.contains(b2) { ccSu("vong", ra: b2) } } }
                if cc != nil && L.cong.contains(true) { let mo = Engine.moCong(L, S); if mo && !ccMo { ccSu("congmo") }; ccMo = mo }
                if !mv && !rest { rest = true; if hintWait { hint() } else if led && !coDay { tuChi() } else { xetKet() }; host?.hud() }
                if mv { rest = false }
                if L.vong.count == 2 { let nx = nhipCong(); acc *= nx / r; r = nx }
            }
        }
        theoCong(dt)
        stepDay(dt)
        ccBuoc()
        capBong(dt)
        #if DEBUG
        if DoDai.bat { tuChoiDai(dt) }
        if QuayLuat.bat { tuQuay(dt) }
        if SoatLoi.bat { soat(dt) }
        #endif
        // hết đốm sáng mà chưa về hết: mời chơi lại
        if rest && !over && han > 0 && sparks < 1 && !Engine.won(S) {
            over = true; outT = 0; sfx.play("lui", rate: 0.62); host?.haptic("rigid"); forget(); host?.hud()
            lop?.hetDom(danTrenBan(), rong: L.W)
            let mau = conLai()
            // chấm trước (nhóm có thể vừa đổi) rồi mới xét quà theo nhóm: gợi ý mỗi 2 lần thua, thêm 2 lượt từ lần thua thứ 3 (Đang học: mỗi lần, từ lần 2)
            if chamDiem { progress.td.thua(ban) }
            let ph = progress.phuM(li); ph.put("t", ph.optInt("t") + 1)
            let tang = ph.optInt("t") % progress.td.moiGoi == 0 && !Progress.GY_VOHAN && progress.tangGoi(li)
            progress.save()
            let tangDom = tang2 == 0 && ph.optInt("t") >= progress.td.thuaTang   // chỉ báo ở lần đầu được tặng
            if tangDom { tangMoiLi = li }
            calc += 1
            let id = calc, Lc = L!, st = S.copy()
            worker.async { [weak self] in
                let r = Engine.solve(Lc, st, cap: 250000)
                let n = r.path?.count ?? 0
                let thieu = n >= 1 && n <= Progress.THEM ? n : 0
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) {
                    guard let self = self, id == self.calc, self.over, self.outT >= 0 else { return }
                    self.ketLuot("lose", thieu: thieu, tang: tang)
                    self.host?.outOfTaps(mau, thieu, tang, tangDom)
                }
            }
        }
        if stuckT > 0 { stuckT -= dt; if stuckT <= 0 { undo(tuDong: true) } }
        if var h = hold {
            if over { hold = nil }
            else if !h.show && !h.out && now() - h.t0 > 0.2 && Engine.can(L, S, h.j) {
                h.show = true; hold = h; xemN += 1; host?.haptic(!led && duongXau(h.j) ? "canh" : "soft")
            }
        }
        idleCue += dt
        demYen(dt)
        if winT >= 0 { winT += dt }
        if winT >= GameView.WIN_DOOR {
            let e: (CGFloat) -> CGFloat = { 1 - pow(1 - min(1, max(0, $0)), 3) }
            winR = (2.48 + 0.54 * e(winB / 0.57) + 1.26 * e((winB - 1.3) / 1.1)) * GameView.WIN_BAY
            winB += min(0.18, CGFloat(dt) * winR)
        } else { winB = 0; winR = 1 }
        if outT >= 0 { outT += dt }
        exitFlash = max(0, exitFlash - CGFloat(dt) * 1.1)
        nhaRung = max(0, nhaRung - CGFloat(dt) * 2.2)
        buocNha(CGFloat(dt))
        let fd = CGFloat(dt)
        for j in L.lamps.indices {
            let t: CGFloat = Engine.lit(S, j) ? 1 : 0
            glow[j] += (t - glow[j]) * min(1, fd * (t > 0 ? 14 : 7))
            if j < lampLight.count { lampLight[j] += (t - lampLight[j]) * (1 - exp(-fd * (t > lampLight[j] ? 16 : 8))) }
            shake[j] = max(0, shake[j] - fd)
        }
        buocSang(fd)
        buocCham(fd)
        updateDau(fd)
        bayNhac(fd)
        diCong()
        buocCong(fd)
        phanHoa(dt)
        if winT >= GameView.WIN_DOOR { buocThang(min(0.18, fd * winR), that: fd) }
        if winT >= GameView.WIN_THE - GameView.WIN_SANG_VAO && !daNang && dt > 0 {
            daNang = true
            let id = loadId
            host?.nangVao(CGPoint(x: ox + home.x * cs, y: oy + home.y * cs)) { [weak self] in if self?.loadId == id { self?.baoThang() } }
        }
        if domAn > 0 { domCho += dt; if domCho >= 1 { hienDomAn() } }
        for i in hat.indices.reversed() {
            hat[i].x += hat[i].vx * fd; hat[i].y += hat[i].vy * fd
            hat[i].vx *= 1 - 1.6 * fd; hat[i].vy = hat[i].vy * (1 - 1.6 * fd) + 0.4 * fd
            hat[i].life -= fd
            if hat[i].life <= 0 { hat.remove(at: i) }
        }
        if outT >= 0 { toi = min(1, toi + fd * 1.1) } else { toi = 0 }
        if fadeVao < 1 { fadeVao = min(1, fadeVao + fd * 2.6); datChe() }
    }

    // ---------- đàn đom đóm ----------
    private func lead(_ k: Int) -> Int { S.s[k].st == St.MERGED ? S.s[k].into : k }

    // ---------- pha màu: hai dải bện, hút vào tâm rồi loé ----------
    /** Đàn k đang trong cảnh bện của lần pha nào, ở dải nào, màu cũ là gì (muaCu của web). */
    private func muaCu(_ k: Int) -> (o: Pha, c: Int, s: Int)? {
        for o in pha where o.t < XOAY { if o.m == k { return (o, o.a, 0) }; if o.k == k { return (o, o.b, 1) } }
        return nil
    }
    private var dangPha: Bool { pha.contains { $0.t < XOAY + 0.25 } }
    /** Chỗ trên dải bện s (dayBen bản 22/12): mở ra quanh tâm trong 34% đầu, xoay thêm 2,78 rad, giữ vòng .52 ô tới 59% rồi mới khép vào tâm. tre: chậm sau đầu dải bao nhiêu góc. */
    private func dayBen(_ o: Pha, _ s: Int, _ tre: CGFloat, _ p: CGFloat) -> CGPoint {
        let x = cx(o.i), y = cy(o.i), st = o.from[s]
        let mo = ease(p / 0.34), dong_ = ease((p - 0.3) / 0.7)
        let th = (s == 1 ? 0 : CGFloat.pi) + (calmV ? 0 : 0.22 + 2.78 * dong_) - tre * 0.22
        let r = calmV ? 0.34 * (1 - dong_) : 0.52 * (1 - ease((p - 0.59) / 0.41))
        return CGPoint(x: x + (st.x - x) * (1 - mo) + mo * cos(th) * r, y: y + (st.y - y) * (1 - mo) + mo * (sin(th) * r * 0.85 - 0.05))
    }
    private func buocPha(_ dt: CGFloat) {
        for n in pha.indices {
            pha[n].t += dt
            let w = S.s[pha[n].m]
            if w.n >= 0 || w.st != St.MAZE { pha[n].t = max(pha[n].t, XOAY) }   // đàn mới bay đi luôn thì bỏ cảnh bện
            if pha[n].t >= XOAY && !pha[n].no {
                pha[n].no = true
                if let d = dau[safe: pha[n].m] { d.vx = 0; d.vy = 0; d.z = 0.76 }
                sfx.play("ghep2", pan: pan(pha[n].i) * 0.62, vol: 1)
                if w.st == St.MAZE && w.n < 0 { sen[pha[n].i] = 0.32; host?.haptic("soft") }   // fxMix
            }
        }
        pha.removeAll { $0.t >= XOAY + 0.5 }
    }
    /** mergeFold8: đoạn cuối trước khi chạm, hai đom đóm gập lại thành hai giọt sáng. mergeLift8: đàn mới phồng lên và nhảy nhẹ trong .46 s sau khi chạm. */
    private func gapLai(_ p: CGFloat) -> CGFloat { ease((p - 0.735) / 0.235) }
    private func nhayLen(_ t: CGFloat) -> CGFloat { t <= 0 || t >= 0.46 ? 0 : ease(t < 0.13 ? t / 0.13 : 1 - (t - 0.13) / 0.33) }

    /** drawMix8 bản 22/12: quầng màu mới lớn dần ở tâm, hai dải lụa màu bám sau hai đầu đàn (mergeRibbon8),
        lúc chạm thì loé (colorContact8) rồi sáu cánh hoa bung ra (mergePetals8). Vẽ dưới đàn để mặt và cánh luôn rõ. */
    private func vePha(_ g: CGContext) {
        for o in pha {
            let x = cx(o.i), y = cy(o.i), p = min(1, o.t / XOAY), out = max(0, (o.t - XOAY) / 0.5)
            if out >= 1 { continue }
            blit(g, sangs[o.q], x, y, 0.94, 0.64 * p * p * (1 - out), lop: 1)
            if calmV { continue }
            if p < 1 { daiLua(g, o, 0, p); daiLua(g, o, 1, p) }
            chamMau(g, x, y, GameView.GP2[o.q], o.t - XOAY)
            if out > 0 { canhBung(g, x, y, o, out) }
        }
        veChia(g)
    }
    /** mergeRibbon8: dải lụa mười đoạn thuôn dần, lõi kem, hai tia loé; gần chạm thì đầu dải tụ thành giọt sáng. */
    private func daiLua(_ g: CGContext, _ o: Pha, _ side: Int, _ p: CGFloat) {
        let c = side == 1 ? o.b : o.a, fade = min(1, p / 0.21, (1 - p) / 0.105)
        if fade <= 0 { return }
        let q: [CGPoint] = (0...10).map { let a = dayBen(o, side, 0, max(0, p - 0.024 * CGFloat($0))); return CGPoint(x: a.x, y: a.y + 0.074) }
        let mau = DuongTG.hx(GameView.GP2[c]), loi = DuongTG.hx("#fffadc")
        g.saveGState(); g.setLineCap(.round)
        for i in stride(from: 10, to: 0, by: -1) {
            let k = 1 - CGFloat(i) / 11
            blit(g, sangs[c], q[i].x, q[i].y, 0.07 + 0.16 * k, 0.45 * fade * k)
            g.setAlpha(0.87 * fade * k)
            for (m, w) in [(mau, 0.018 + 0.094 * k), (loi, 0.008 + 0.031 * k)] {
                g.move(to: q[i]); g.addLine(to: q[i - 1]); g.setStrokeColor(m); g.setLineWidth(w); g.strokePath()
            }
            g.setAlpha(1)
            if i == 4 || i == 9 { glintV(g, q[i].x, q[i].y, 0.084 * fade, "#ffffec") }
        }
        let fold = gapLai(p)
        if fold > 0 {
            let X = q[0].x, Y = q[0].y - 0.076
            blit(g, sangs[c], X, Y, 0.38, 0.95 * fold)
            let gr = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [DuongTG.hx("#fffde0"), DuongTG.hx("#fffde0"), mau] as CFArray, locations: [0, 0.5, 1])!
            g.setAlpha(fold); g.addEllipse(in: CGRect(x: X - 0.113, y: Y - 0.113, width: 0.226, height: 0.226)); g.clip()
            g.drawRadialGradient(gr, startCenter: CGPoint(x: X, y: Y), startRadius: 0, endCenter: CGPoint(x: X, y: Y), endRadius: 0.113, options: [])
        }
        g.restoreGState()
    }
    private func bau(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ c: CGColor) {
        g.setFillColor(c); g.fillEllipse(in: CGRect(x: x - rx, y: y - ry, width: 2 * rx, height: 2 * ry))
    }
    /** mergePetals8: sáu cánh xoè hai bên, bên trái mang màu a, bên phải màu b, bay ra thì ngả sang màu mới; xen giữa là sáu tia sáng. */
    private func canhBung(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ o: Pha, _ p: CGFloat) {
        let moi = DuongTG.hx(GameView.GP2[o.q]), vien = DuongTG.hx("#fff3be"), sang = DuongTG.hx("#fffce2")
        blit(g, sangs[o.q], x, y - 0.09, 1.15, 0.54 * nhayLen(p * 0.5), lop: 1)
        for i in 0..<6 {
            let le = CGFloat(i % 2), a = (CGFloat(i) + 0.5) * .pi / 3 - 0.16, u = max(0, (p - le * 0.075) / (1 - le * 0.075))
            if u <= 0 { continue }
            let k = 1 - (1 - u) * (1 - u), al = sin(.pi * pow(min(1, u), 0.72)), r = 0.30 + (0.61 + 0.12 * le) * k
            let X = x + cos(a) * r, Y = y + sin(a) * r * 0.83 - 0.13 * k, goc = cos(a) < 0 ? o.a : o.b
            blit(g, sangs[u < 0.52 ? goc : o.q], X, Y, 0.28, 0.79 * al)
            if al > 0.01 {
                g.saveGState(); g.translateBy(x: X, y: Y); g.rotate(by: a + 0.52 * k); let z = 0.65 + 0.35 * al; g.scaleBy(x: z, y: z)
                g.setAlpha(al); bau(g, 0, 0, 0.141, 0.071, DuongTG.hx(GameView.GP2[goc]))
                g.setStrokeColor(vien); g.setLineWidth(0.014); g.strokeEllipse(in: CGRect(x: -0.141, y: -0.071, width: 0.282, height: 0.142))
                g.setAlpha(al * ease((u - 0.24) / 0.53)); bau(g, 0, 0, 0.136, 0.066, moi)
                g.setAlpha(0.94 * al); bau(g, 0.025, -0.014, 0.071, 0.023, sang)
                g.restoreGState()
            }
            let b = a + .pi / 6, d = 0.46 + 0.56 * k, sx = x + cos(b) * d, sy = y + sin(b) * d * 0.84 - 0.09 * k, tia = pow(max(0, sin(.pi * min(1, u))), 0.75)
            blit(g, sangs[o.q], sx, sy, 0.25, 0.88 * tia)
            glintV(g, sx, sy, (i % 2 == 1 ? 0.123 : 0.165) * tia, "#fff7ca")
        }
    }
    /** colorContact8: chớp sáng lúc hai màu chạm nhau, t tính từ lúc chạm (−.115 … .24 s). */
    private func chamMau(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ mau: String, _ t: CGFloat) {
        if t <= -0.115 || t >= 0.24 { return }
        let c = cos(.pi * 0.5 * t / (t < 0 ? 0.115 : 0.24)), peak = c * c
        blit(g, sangH(mau), x, y, 1.02, 0.64 * peak)
        blit(g, sangH("#fff0bb"), x, y, 0.54, 0.58 * peak)
    }
    /** drawMergeBloom8 (chỉ còn dùng khi tách màu): 8 tia nở ra ngoài cánh hoa, hai nhóm so le; pair: trái màu 0, phải màu 1, kéo ngang 1,29. */
    private func noHoa(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ mau: String, _ out: CGFloat, pair: [Int]? = nil) {
        for j in 0..<8 {
            let lag = CGFloat(j % 3) * 0.064, u = (out - lag) / (1 - lag)
            if u <= 0 || u >= 1 { continue }
            let a = (CGFloat(j) + 0.5) * .pi / 4, r = 0.39 + (0.39 + 0.11 * CGFloat(j % 2)) * ease(u)
            let dx = r * cos(a) * (pair != nil ? 1.29 : 1), dy = r * sin(a)
            let f = sin(.pi * pow(u, 0.74)), c = pair.map { GameView.GP2[min(5, max(0, $0[dx < 0 ? 0 : 1]))] } ?? mau
            let X = x + dx, Y = y + dy - 0.12 * u
            blit(g, sangH(c), X, Y, 0.24, 0.93 * f, lop: 2)
            blit(g, sangH(c), X - dx * 0.16, Y - dy * 0.16, 0.11, 0.64 * f, lop: 2)
            glintV(g, X, Y, (j % 2 == 1 ? 0.136 : 0.092) * f, "#fff8cc")
        }
    }

    // ---------- tách màu (startSplit8, stepSplit8, drawSplit8 của bản 21/12) ----------
    /** Đàn k bay tới hoa i (.16 s, vẫn màu gộp), chạm thì hai đàn bật ra hai bên theo splitPath8 rồi đứng ở ±.39, cỡ .86. */
    private struct Chia { let i: Int; let x, y: CGFloat; let k, m: Int; let mau: [Int]; let contact: Double; var held: Bool; let from: CGPoint; let fromZ, goc: CGFloat }
    private var chia: Chia?
    private static let CHIA_DEN = 0.16, CHIA_XA: CGFloat = 0.39, CHIA_CO: CGFloat = 0.86
    private func batChia(_ i: Int, _ k: Int, _ m: Int) {
        guard let mau = Engine.tachRa(L.flo[i]), k >= 0, k < dau.count else { chia = nil; return }
        let d = dau[k], a = d.air
        chia = Chia(i: i, x: cx(i), y: cy(i), k: k, m: m, mau: mau, contact: time + GameView.CHIA_DEN, held: !calmV && m >= 0 && m < dau.count,
                    from: CGPoint(x: d.x + (a?.dx ?? 0), y: d.y + (a?.dy ?? 0)), fromZ: d.z, goc: a?.roll ?? 0)
    }
    private func duongChia(_ t: CGFloat, _ side: CGFloat) -> CGPoint {
        let p = clamp01(t / 0.40), arc = sin(.pi * p)
        return CGPoint(x: side * (GameView.CHIA_XA * ease(p) + 0.13 * arc * arc), y: -0.05 * (1 - p) - 0.225 * arc * arc)
    }
    private func buocChia() {
        guard var s = chia else { return }
        let t = CGFloat(time - s.contact)
        if t >= 0.54 || winT >= 0 { chia = nil; return }
        if !s.held { return }
        if t >= 0.40 || [s.k, s.m].contains(where: { k in let w = S.s[k]; return w.c != s.i || w.st != St.MAZE || w.n >= 0 || muaCu(k) != nil }) {
            s.held = false; chia = s; return
        }
        for k in [s.k, s.m] {
            let d = dau[k], side: CGFloat = k == s.k ? -1 : 1
            d.vx = 0; d.vy = 0; d.air = nil
            if t < 0 {
                let p = max(0, 1 + t / CGFloat(GameView.CHIA_DEN)), u = 1 - (1 - p) * (1 - p)
                d.x = s.x + (s.from.x - s.x) * (1 - u); d.y = s.y - 0.05 + (s.from.y - s.y + 0.05) * (1 - u)
                d.z = k == s.m ? 0 : s.fromZ + (0.45 - s.fromZ) * p * p
            } else {
                let q = duongChia(t, side)
                d.x = s.x + q.x; d.y = s.y + q.y
                d.z = 0.45 + (GameView.CHIA_CO - 0.45) * ease(t / 0.26) + 0.055 * sin(.pi * t / 0.4)
                if k == s.m { d.z *= ease(t / 0.095) }
            }
        }
    }
    /** drawSplit8: chớp màu gộp lúc chạm, hai vệt màu bám đường bật ra, 8 tia nở hai màu. */
    private func veChia(_ g: CGContext) {
        guard let s = chia, !calmV else { return }
        let t = CGFloat(time - s.contact), gop = GameView.GP2[min(5, max(0, s.mau[2]))]
        chamMau(g, s.x, s.y, gop, t)
        guard t > 0 && t < 0.5 else { return }
        let p = t / 0.5, manh = sin(p * .pi)
        for side in 0..<2 {
            let c = s.mau[side], dir: CGFloat = side == 1 ? 1 : -1, q = duongChia(t, dir)
            blit(g, sangs[c], s.x + q.x, s.y + q.y + 0.10, 0.59, 0.63 * manh, lop: 2)
            for n in 1...6 {
                let u = t - CGFloat(n) * 0.031
                if u < 0 { break }
                let a = duongChia(u, dir), k = 1 - CGFloat(n) / 7
                blit(g, sangs[c], s.x + a.x, s.y + a.y + 0.10, 0.095 + 0.088 * k, k * manh, lop: 2)
                if n % 2 == 0 { glintV(g, s.x + a.x, s.y + a.y + 0.10, (0.034 + 0.062 * k) * manh, "#fff5c3") }
            }
        }
        noHoa(g, s.x, s.y, gop, p, pair: s.mau)
    }

    /** Tâm đàn k lúc này (đơn vị ô), nội suy giữa hai ô khi đang bay. */
    private func anchor(_ k: Int) -> CGPoint {
        let w = S.s[lead(k)]
        if w.st == St.HOLD { return CGPoint(x: cx(w.c), y: cy(w.c) - 0.12) }
        if w.st == St.HOME { return home }
        let ax = cx(w.c), ay = cy(w.c)
        let n = w.st == St.EXIT ? -2 : w.n
        if n == -1 {
            // vừa tách: hai đàn đứng hai bên hoa tách (±.39, bản 21/12)
            if w.st == St.MAZE && L.flo[w.c] > 3, let m = S.s.indices.first(where: { $0 != lead(k) && S.s[$0].st == St.MAZE && S.s[$0].n == -1 && S.s[$0].c == w.c }) {
                return CGPoint(x: ax + (m < lead(k) ? 1 : -1) * GameView.CHIA_XA, y: ay)
            }
            return CGPoint(x: ax, y: ay)
        }
        let bx = n == -2 ? home.x : cx(n)
        let by = n == -2 ? home.y + 0.45 : cy(n)
        let t = CGFloat(min(1, (Double(w.t) + (over && w.st != St.EXIT ? 0 : acc / TICK)) / Double(nhipO(w))))
        if n == -2 {
            // 34% đầu thời gian bay tới đúng ô trước cửa, rồi xoắn ốc lên cửa
            let fx0 = cx(L.front), fy0 = cy(L.front)
            if t < 0.34 { let u = t / 0.34; return CGPoint(x: ax + (fx0 - ax) * u, y: ay + (fy0 - ay) * u) }
            let u = (t - 0.34) / 0.66, q = u * 6.283 * 1.15, r = 0.34 * (1 - u)
            return CGPoint(x: fx0 + (bx - fx0) * u + cos(q) * r, y: fy0 + (by - fy0) * u + sin(q) * r * 0.6)
        }
        if abs(bx - ax) + abs(by - ay) > 1.01 { return t < 0.5 ? CGPoint(x: ax, y: ay) : CGPoint(x: bx, y: by) }   // vòng nấm
        return CGPoint(x: ax + (bx - ax) * t, y: ay + (by - ay) * t)
    }

    private func ease(_ t: CGFloat) -> CGFloat { let x = t.clamped(0, 1); return x * x * (3 - 2 * x) }

    private func updateDau(_ dt: CGFloat) {
        guard dt > 0 else { return }
        for k in dau.indices {
            let d = dau[k]
            if let mx = muaCu(k) {   // đang bện: đầu đàn đi đúng dải, không trễ
                let p = mx.o.t / XOAY, A = dayBen(mx.o, mx.s, 0, p), zt = calmV ? 0.78 - 0.34 * p * p * p * p : 0.73 - 0.32 * p * p
                d.vx = (A.x - d.x) / dt * 0.5; d.vy = (A.y - d.y) / dt * 0.5; d.x = A.x; d.y = A.y
                d.z += (zt - d.z) * min(1, dt * (zt > d.z ? 9 : 7)); d.moving = false
                continue
            }
            if var h = hut[k] {   // cửa đang hút: đầu đàn đi đúng đường xoắn vào cửa, nhỏ dần
                if h.d == nil {
                    h.d = CGPoint(x: d.x + (d.air?.dx ?? 0), y: d.y - 0.06 + (d.air?.dy ?? 0))
                    let F = cx(L.front)
                    h.side = abs(d.x - F) > 0.12 ? (F > d.x ? 1 : -1) : (k % 2 == 1 ? -1 : 1)
                    hut[k] = h
                }
                let u = CGFloat((time - h.t) / (DD * 0.9))
                if u < 1 {
                    let p = cuaPos(h, u)
                    d.vx = (p.x - d.x) / dt * 0.5; d.vy = (p.y - d.y) / dt * 0.5; d.x = p.x; d.y = p.y
                    d.z = 1 - 0.93 * pow(u, 1.85)
                } else { d.z = 0 }
                d.moving = true
                continue
            }
            let w = S.s[lead(k)]
            var A = anchor(k)
            if let B = huc[lead(k)] { A.x += B.x; A.y += B.y }   // đàn bị chặn lao vào, đàn chắn rung (fx.bump)
            if w.st == St.UNBORN { d.x = A.x; d.y = A.y; d.vx = 0; d.vy = 0; d.z = 0; continue }
            let tt = CGFloat(time)
            var dauDen = false   // restSpot100: đậu cạnh kính đèn, không che kính và chỗ chạm
            if w.st == St.MAZE && w.n < 0 {
                if let l = L.lamps.first(where: { $0.i == w.c }) { let q = choDau(l); A.x += q.x; A.y += q.y; dauDen = true }
                if !calmV { A.y += 0.035 * sin(tt * 2.55 + CGFloat(k) * 1.7) }
            }
            if winT >= 0 {   // thắng: lượn một vòng rồi bay vút lên
                let T = CGFloat(winT), u = ease(T / 1.1), q = T * 3.4 * (k % 2 == 1 ? 1 : -1) + CGFloat(k), v = max(0, T - 1.5)
                let R = 0.6 + u * (1.1 + 0.35 * CGFloat(k))
                A = CGPoint(x: home.x + (CGFloat(L.W) / 2 - home.x) * u + cos(q) * R, y: home.y + (CGFloat(L.H) * 0.45 - home.y) * u + sin(q) * R * 0.9 - v * v * 6)
            }
            let k2: CGFloat = w.st == St.STUCK ? 60 : 38, dm: CGFloat = w.st == St.STUCK ? 13 : 8.5
            d.vx += ((A.x - d.x) * k2 - d.vx * dm) * dt; d.vy += ((A.y - d.y) * k2 - d.vy * dm) * dt
            d.x += d.vx * dt; d.y += d.vy * dt
            var zt: CGFloat = w.st == St.HOME && winT < 0 ? 0 : w.st == St.HOLD ? 0.7 : w.st == St.STUCK ? 0.86 : 1
            if dauDen { zt = 0.89 }
            else if w.st == St.MAZE && w.n < 0 && L.flo[w.c] > 3 && abs(A.x - cx(w.c)) > 0.2 { zt = GameView.CHIA_CO }   // splitSize8
            d.z += (zt - d.z) * min(1, dt * 6)
            let move = w.n >= 0 || w.st == St.EXIT || winT >= 0
            if d.moving && !move { d.landed = time }
            d.moving = move
        }
        buocChia()
    }

    // ---------- cảnh thắng trên bàn chơi (frame + stepFx + resetFx của web) ----------
    /** Chỗ cho bông sáng: hai bên mỗi ô cỏ, xa cửa ra và thân đèn; tối đa 12 bông (24 × 0,5 như web), cách nhau ≥ 0,85 ô. */
    private func datBong() {
        bong.removeAll()
        var r = Rnd(li * 97 + 13)
        let ex = CGPoint(x: CGFloat(L.exit % L.W) + 0.5, y: 0.2)
        var spots: [CGPoint] = []
        for i in 0..<L.N where L.wall[i] {
            for s: CGFloat in [-1, 1] {
                let x = CGFloat(i % L.W) + 0.5 + s * 0.22 + (r.f() - 0.5) * 0.16
                let y = CGFloat(i / L.W) + 0.5 - 0.24 + s * (r.f() < 0.5 ? 0.14 : -0.14) + (r.f() - 0.5) * 0.1
                if hypot(x - ex.x, y - ex.y) > 1.3 && y > 0.05 && L.lamps.allSatisfy({ let b = lampBody($0); return hypot(b.x - x, b.y - y) > 0.62 }) {
                    spots.append(CGPoint(x: x, y: y))
                }
            }
        }
        for i in stride(from: spots.count - 1, to: 0, by: -1) { spots.swapAt(i, Int(r.f() * CGFloat(i + 1)) % (i + 1)) }
        var cols: [Int] = []
        for c in L.swarms.map({ $0.c }) + L.lamps.map({ $0.c }) where !cols.contains(c) { cols.append(c) }
        if cols.isEmpty { return }
        for p in spots where bong.count < 12 {
            if bong.allSatisfy({ hypot($0.x - p.x, $0.y - p.y) > 0.85 }) {
                bong.append(Bong(x: p.x, y: p.y, s: 0.36 + r.f() * 0.22, c: cols[bong.count % cols.count], p: r.f() * 9))
            }
        }
    }

    /** b = giây kể từ lúc cảnh thắng bắt đầu (fx.win của web). */
    private func buocThang(_ dt: CGFloat, that: CGFloat) {
        let b = winB
        // đèn bật dần khi sóng sáng lan tới chân đèn
        for (j, l) in L.lamps.enumerated() where j < glow.count {
            let f = lampFoot(l)
            glow[j] = max(glow[j], min(1, max(0, (b * 9 - hypot(f.x - home.x, f.y - home.y)) / 1.6)))
        }
        // sóng nắng: nhân màu vàng kem lên nền đêm (vành sáng ấm chạy ra nằm trong lượt ánh sáng, veAnh)
        let bw = max(1, bounds.width), bh = max(1, bounds.height), hx = ox + home.x * cs, hy = oy + home.y * cs
        let o1 = 0.3 + b * 9 + 1
        CATransaction.begin(); CATransaction.setDisableActions(true)
        songL.isHidden = false
        songL.startPoint = CGPoint(x: hx / bw, y: hy / bh); songL.endPoint = CGPoint(x: (hx + o1 * cs) / bw, y: (hy + o1 * cs) / bh)
        let kem = UIColor(255, 224, 176).cgColor
        songL.colors = [kem, kem, UIColor.white.cgColor]
        songL.locations = [0, NSNumber(value: Double(max(0, 1 - 2.6 / o1))), 1]
        CATransaction.commit()
        // bông sáng nở kiểu lò xo khi sóng chạm tới
        let R = b * 9, steps = dt > 0.05 ? Int(ceil(dt / 0.04)) : 1, h = dt / CGFloat(steps)
        for i in bong.indices {
            var f = bong[i]
            let on = b > 0 && hypot(f.x - home.x, f.y - home.y) < R, g: CGFloat = on ? 1 : 0
            for _ in 0..<steps { f.v += ((g - f.o) * (on ? 46 : 30) - f.v * (on ? 7.5 : 11)) * h; f.o = max(0, f.o + f.v * h) }
            if on && !f.done && f.o > 0.75 {
                f.done = true
                spark(f.x + .random(in: -0.1...0.1), f.y - 0.05, .random(in: -0.3...0.3), .random(in: -0.7 ... -0.2), .random(in: 0.7...1.5), f.c)   // bản 21/12: 1 hạt mỗi bông
            } else if f.o > 0.8 && CGFloat.random(in: 0..<1) < dt * 0.10 {
                spark(f.x + .random(in: -0.12...0.12), f.y - 0.05, .random(in: -0.1...0.1), .random(in: -0.35 ... -0.12), .random(in: 1...2), f.c)
            }
            bong[i] = f
        }
        guard let lop = lop, lop.ok else { return }
        // pháo tia màu bắn lên từ nhà trong 1,3 giây đầu (2 hạt mỗi khung 60 hình/giây)
        if b > 0 && b < 1.3 {
            phaoT += that * 120
            while phaoT > 1 {
                phaoT -= 1
                let q = -CGFloat.pi / 2 + .random(in: -1...1), v = CGFloat.random(in: 2...6.5)
                lop.spark(home.x + .random(in: -0.5...0.5), home.y - 0.4, cos(q) * v, sin(q) * v, .random(in: 1...2.4), Int.random(in: 0...6), lap: Double.random(in: 0..<1) < 0.4)
            }
        }
        // lấp lánh rơi nhẹ khắp sân
        if b > 0.8 && CGFloat.random(in: 0..<1) < dt * 0.5 * 14 {
            lop.spark(.random(in: -0.3...(CGFloat(L.W) + 0.3)), .random(in: -0.5...(CGFloat(L.H) * 0.9)), .random(in: -0.1...0.1), .random(in: 0.1...0.4),
                      .random(in: 1.2...2.6), Int.random(in: 0...6), lap: Double.random(in: 0..<1) < 0.55)
        }
    }

    /** Bông sáng lúc thắng (cảnh đêm của web không có cây hoa: thay bằng đốm sáng và sao bốn cánh). */
    private func veBong(_ g: CGContext, _ t: CGFloat) {
        for f in bong where f.o >= 0.03 {
            let o = min(1, f.o), s = f.s * (1.1 + 0.25 * sin(t * 2.4 + f.p * 3)) * f.o
            blit(g, dots[f.c], f.x, f.y, s * 1.5, 0.55 * o, lop: 1)
            blit(g, glints[f.c], f.x, f.y, s, o)
        }
    }
    /** fxGlint của web: chữ thập loé mảnh (vệt ngang, vệt dọc) và lõi tròn, trắng ở tâm rồi ngả màu c. */
    static func glint(_ c: UIColor) -> UIImage {
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.preferredRange = .standard
        return UIGraphicsImageRenderer(size: CGSize(width: 72, height: 72), format: f).image { r in
            let g = r.cgContext
            var cr: CGFloat = 0, cg: CGFloat = 0, cb: CGFloat = 0, ca: CGFloat = 0
            c.getRed(&cr, green: &cg, blue: &cb, alpha: &ca)
            g.setBlendMode(.plusLighter); g.translateBy(x: 36, y: 36)
            for (a, b, w) in [(CGFloat(1), CGFloat(0.06), CGFloat(1)), (0.06, 1, 1), (0.30, 0.30, 0.6)] {
                g.saveGState(); g.scaleBy(x: a, y: b)
                let cols = [UIColor(white: 1, alpha: w).cgColor, UIColor(red: cr, green: cg, blue: cb, alpha: 0.8 * w).cgColor, UIColor(red: cr, green: cg, blue: cb, alpha: 0).cgColor]
                if let gr = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: cols as CFArray, locations: [0, 0.25, 1]) {
                    g.drawRadialGradient(gr, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: 36, options: [])
                }
                g.restoreGState()
            }
        }
    }

    /** Đàn đang nhảy qua vòng nấm (bay tắt qua hai ô không liền nhau). */
    private func dangNhay(_ w: Swarm) -> Bool { Engine.dangNhay(L, w) }

    /** stepFlight8 của web: thân nhún theo nhịp cánh, đi qua ô và chỗ rẽ vẫn liền mạch. */
    private func bayNhac(_ dt: CGFloat) {
        guard dt > 0 else { return }
        let sm: (CGFloat) -> CGFloat = { $0 * $0 * (3 - 2 * $0) }
        for (k, d) in dau.enumerated() {
            let w = S.s[k]
            if w.st == St.EXIT { continue }   // cửa kéo đàn đi từ chỗ đang thấy
            if w.st != St.MAZE || winT >= 0 || dangNhay(w) || muaCu(k) != nil { d.air = nil; continue }
            let a = d.air ?? Bay(k, time); d.air = a
            let bay = w.n >= 0, t = CGFloat(time)
            a.rise = max(0, min(1, a.rise + dt * (bay ? 3.85 : -2.65)))
            let l = sm(a.rise); a.lift = l
            a.phase += dt * (3.68 + 0.28 * sin(t * 2.1 + CGFloat(k)))
            a.beat += dt * (13 + 31 * l + 4 * l * cos(a.phase))
            a.wing = 0.51 + (0.40 + 0.078 * l) * sin(a.beat)
            let sp = hypot(d.vx, d.vy), nx = d.vx / max(1.45, sp), ny = d.vy / max(1.45, sp)
            let rac = lai(a, d, w, dt, l, nx, ny)
            while let f = a.bui.first, time - f.t > 0.61 { a.bui.removeFirst() }
            if calmV || !rac || l <= 0.12 || sp <= 0.32 || time < a.at { continue }
            // bụi sáng rơi ở chóp bụng
            let z = d.z * (1 + 0.09 * l), tay = 0.0109 * 25.44 * GameView.CO_DOM * z
            var p = CGPoint(x: d.x + a.dx, y: d.y + a.dy - 0.06)
            if coVatTranh { p = tranhNhan(p.x, p.y, z * GameView.CO_DOM) }
            a.seed += 1
            let sd = a.seed * 2.399963, ux = cos(sd), uy = sin(sd)
            a.at = time + Double(0.033 + 0.008 * sin(sd * 1.7))
            a.bui.append(Bui(x: p.x - tay * sin(a.roll) + 0.057 * ux, y: p.y + tay * cos(a.roll) + 0.05 * uy, t: time, c: w.q, seed: sd, vx: ux * 0.34, vy: uy * 0.23, song: 0.51 + 0.09 * cos(2.7 * sd), sao: sin(sd * 1.8) > 0.48))
        }
    }
    /** steerFlight8: đầu đàn quay theo đường đang bay (góc tính từ hướng lên, theo chiều kim đồng hồ), đáp xuống thì từ từ đứng thẳng lại.
        Trả về true khi bụng đang thật sự kéo theo sau, để vệt bụi không vẽ thành móc lúc xoay tại chỗ. */
    private func lai(_ a: Bay, _ d: Dau, _ w: Swarm, _ dt: CGFloat, _ l: CGFloat, _ nx: CGFloat, _ ny: CGFloat) -> Bool {
        let bay = w.n >= 0, xuong = bay && w.n == w.c + L.W, ez = 1 - exp(-dt * 10)
        let arc = 0.225 * sin(a.phase) + 0.047 * sin(a.phase * 1.86)
        if bay && !a.dangBay {
            if a.rise < 0.45 { a.xuong = xuong }
            a.noi = a.rise >= 0.45; a.luc = time
        }
        a.sway = a.sway * (1 - ez) + ez * (-ny * arc)
        a.dx = l * a.sway
        a.dy = l * (a.xuong ? 0 : 1) * (-0.57 + 0.11 * cos(a.phase * 1.48) + 0.70 * nx * arc)
        if xuong && (a.xuong || time - a.luc < 0.19) { a.dy = max(a.dy, (a.truoc?.y ?? d.y - d.vy * dt) - d.y) }
        let x = d.x + a.dx, y = d.y + a.dy
        let vx = a.truoc.map { (x - $0.x) / dt } ?? d.vx, vy = a.truoc.map { (y - $0.y) / dt } ?? d.vy, sp = hypot(vx, vy)
        a.truoc = CGPoint(x: x, y: y)
        if bay {
            let W = L.W, duong = atan2(CGFloat(w.n % W - w.c % W), CGFloat(w.c / W - w.n / W))
            let dich = sp < 0.65 || !a.noi && time - a.luc < 0.105 ? duong : atan2(vx, -vy)
            let lech = atan2(sin(dich - a.roll), cos(dich - a.roll))
            a.roll += lech * min(1 - exp(-dt * 28), dt * 26 / max(0.001, abs(lech)))
            a.roll = atan2(sin(a.roll), cos(a.roll))
        } else {
            if a.dangBay { a.goc = a.roll }
            let u = min(1, a.rise / 0.77)
            a.roll = a.goc * u * u * (3 - 2 * u)
        }
        a.dangBay = bay
        return bay && sp > 0.45 && sin(a.roll) * vx - cos(a.roll) * vy > 0.9 * sp || !bay && a.rise > 0.77 && sp > 0.45
    }

    /** Phấn sáng rơi sau đàn đang bay (52 hạt/giây ở web, bàn chơi dịu một nửa); đàn đứng yên thỉnh thoảng rắc một hạt. */
    private func phanHoa(_ dt: Double) {
        guard let lop = lop, lop.ok else { return }
        phan += dt * 0.5 * 52
        while phan > 1 {
            phan -= 1
            for (k, d) in dau.enumerated() {
                let w = S.s[lead(k)]
                let bay = w.n >= 0 || w.st == St.EXIT, len = winT > 0 && winT < 3
                if S.s[k].st == St.MERGED || w.st == St.UNBORN || d.z < 0.05 { continue }
                if !(bay || len) && Double.random(in: 0..<1) > 0.05 { continue }
                if w.st == St.HOME && !len { continue }
                let x = d.x + (d.air?.dx ?? 0) + CGFloat.random(in: -0.26...0.26)
                let y = d.y + (d.air?.dy ?? 0) + CGFloat.random(in: -0.05...0.32)
                lop.spark(x, y, CGFloat.random(in: -0.16...0.16) + d.vx * 0.06, CGFloat.random(in: -0.12...0.12) + d.vy * 0.06,
                          CGFloat.random(in: 0.6...1.7), Double.random(in: 0..<1) < 0.2 ? -1 : w.q, lap: Double.random(in: 0..<1) < 0.16)
            }
        }
    }

    // ---------- nhà và cửa ----------
    private static let HEXD = ["#FF5A5E", "#5FE08A", "#5CA9FF", "#FFDC5A", "#FF9A35", "#C98BFF"]
    /** Chữ khen khi đàn về tới nhà (praiseLines8 của web). */
    private static let KHEN: [String: [String]] = [
        "vi": ["Giỏi lắm!", "Tuyệt lắm!", "Khéo quá!", "Hay lắm!", "Xuất sắc!"],
        "en": ["Well done!", "Great job!", "Nice move!", "Way to go!", "Fantastic!"],
        "es": ["¡Muy bien!", "¡Genial!", "¡Bien hecho!", "¡Bravo!", "¡Excelente!"],
        "fr": ["Bravo !", "Super !", "Bien joué !", "Génial !", "Magnifique !"],
        "hi": ["शाबाश!", "बहुत बढ़िया!", "क्या बात है!", "वाह!", "कमाल!"]]
    /** Ảnh nhà các thế giới sau: tâm cổng và chân bậc thấp nhất (dx, dy), hai cửa sổ (±wx, -wy), theo điểm ảnh (portalAnchors của web). */
    static let NEO: [Int: (CGFloat, CGFloat, CGFloat, CGFloat)] = [2: (320, 608, 147, 165), 4: (309, 608, 152, 155), 6: (317, 611, 146, 167), 8: (304, 611, 160, 157)]
    /** Vòng xoáy của cổng: ba nhánh sáng cuộn vào tâm (xoay của web, 240 điểm ảnh). */
    static let XOAYC: UIImage = {
        let n = 240, h = Double(n) / 2
        var px = [UInt8](repeating: 0, count: n * n * 4)
        for y in 0..<n { for x in 0..<n {
            let u = (Double(x) - h) / h, v = (Double(y) - h) / h, r = hypot(u, v)
            if r >= 1 { continue }
            let w = 0.5 + 0.5 * cos(3 * atan2(v, u) + 7.5 * log(r + 0.06))
            let a = pow(w, 2.4) * min(1, r * 3.2) * (1 - r * r * r), o = (y * n + x) * 4
            px[o] = UInt8(255 * a); px[o + 1] = UInt8(232 * a); px[o + 2] = UInt8(176 * a); px[o + 3] = UInt8(255 * a)
        } }
        let cg: CGImage = px.withUnsafeMutableBytes { b in
            CGContext(data: b.baseAddress, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!.makeImage()!
        }
        return UIImage(cgImage: cg)
    }()
    /** Lòng cửa: tâm sáng kem, ra ngoài cam rồi tím sẫm (longCua của web). */
    static let LONGCUA: UIImage = {
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.preferredRange = .standard
        return UIGraphicsImageRenderer(size: CGSize(width: 200, height: 200), format: f).image { ctx in
            let st: [(CGFloat, String)] = [(0, "#FFFDF2"), (0.16, "#FFEFC0"), (0.38, "#FFC765"), (0.64, "#E2872F"), (0.86, "#8A3E3A"), (1, "#4A2240")]
            let gr = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: st.map { DuongTG.hx($0.1) } as CFArray, locations: st.map { $0.0 })!
            ctx.cgContext.drawRadialGradient(gr, startCenter: CGPoint(x: 100, y: 100), startRadius: 0, endCenter: CGPoint(x: 100, y: 100), endRadius: 100, options: [.drawsAfterEndLocation])
        }
    }()

    /** Quầng cộng sáng màu h (GP2.shine của web). */
    private func sangH(_ h: String) -> UIImage {
        if let i = sangHC[h] { return i }
        let i = GameView.radial(UIColor(cgColor: DuongTG.hx(h)), 96, al: [0.75, 0.27, 0], loc: [0, 0.5, 1]); sangHC[h] = i; return i
    }
    /** Như blit nhưng vào khung chữ nhật (quầng bẹt). */
    private func blitR(_ g: CGContext, _ img: UIImage, _ r: CGRect, _ a: CGFloat, lop: Int = 0) {
        if a <= 0.01 { return }
        if lop > 0 { let e = (img, r, min(1, a)); if lop == 1 { hangD.append(e) } else { hangT.append(e) }; return }
        if tatBan & 16 != 0 { return }
        img.veO(g, r, .plusLighter, min(1, a))
    }
    /** Tia lấp lánh bốn cánh (glint62 của web), bán kính r ô. */
    private func glintV(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ h: String, _ a: CGFloat = 1) {
        if r <= 0.002 || a <= 0.01 { return }
        g.saveGState(); g.setFillColor(DuongTG.hx(h)); g.setAlpha(min(1, a)); g.translateBy(x: x, y: y); g.scaleBy(x: r, y: r)
        g.addPath(CanhThang.GLINT); g.fillPath(); g.restoreGState()
    }
    private var sangNhaV: CGFloat { winT >= 0 ? 1 : min(1, max(0, (hutM - 0.12) / 0.45)) }

    /** Đường đầu đàn bị hút vào cửa, t 0..1: giữ hướng bay tới, lượn hẹp dần, lên nhanh dần (pullThroughDoor của web). */
    private func cuaPos(_ h: Hut, _ t: CGFloat) -> CGPoint {
        // bản 21/12: đường Bézier bậc hai, không còn lượn ngang
        let F = CGPoint(x: cx(L.front), y: cy(L.front)), d = h.d ?? F
        let a = 1 - t, b = a * a
        return CGPoint(x: F.x + (d.x - F.x) * b, y: d.y * b + 2 * a * t * min(F.y, d.y) + home.y * t * t)
    }

    /** Lò xo nhà và đèn, dọn đàn đã lọt qua cửa, hàng chờ về nhà (advanceHome62 của web). */
    private func buocNha(_ dt: CGFloat) {
        guard L != nil, dt > 0 else { return }
        goi = max(0, goi - dt * 0.75)
        let n = dt > 0.05 ? Int(ceil(dt / 0.04)) : 1, h = dt / CGFloat(n)
        for _ in 0..<n { hv += (-260 * hs - 9 * hv) * h; hs += hv * h }
        for j in lampSp.indices { var p = lampSp[j]; p.y += (-430 * p.x - 13 * p.y) * dt; p.x += p.y * dt; lampSp[j] = p }
        for (k, h) in hut {
            let st = S.s[safe: k]?.st ?? -1
            if (st != St.EXIT && st != St.HOME) || (time - h.t) / (DD * 0.9) > 1.3 { hut[k] = nil }
        }
        for i in denNha.indices {
            let a = denNha[i], t = time - a.at
            if t < 0 { continue }
            if !a.started {
                denNha[i].started = true
                hv = 1.65; exitFlash = 0.86
                sfx.play("cua", pan: pan(L.exit), rate: 1 + Float(a.idx) * 0.04); host?.haptic("soft")
                khenNha(i)
            }
            if !a.lit && t >= 0.39 { denNha[i].lit = true; choChip.remove(a.k); host?.hud(); host?.haptic("light") }
        }
        denNha.removeAll { $0.lit && time - $0.at > 0.9 }   // giữ tới hết quạt sao của đàn cuối (.83 s)
    }

    /** Chữ khen "Giỏi lắm!" (thêm ×N khi nhiều đàn về sát nhau), praiseHome8 của web. */
    private func khenNha(_ i: Int) {
        let a = denNha[i]
        let list = GameView.KHEN[Chu.ngu] ?? GameView.KHEN["en"]!
        let first = li == 3 ? 3 : li == 4 ? 1 : li
        let near = denNha.filter { $0.started && $0.at <= a.at && a.at - $0.at < 0.52 }.count
        host?.khen(list[(first + a.idx) % list.count] + (near > 1 ? " ×\(near)" : ""), theo: near > 1)
    }

    /** Vùng của nhà: bấm vào đây không bao giờ bật nhầm đèn treo sát bên (trongNha của web). */
    private func trongNha(_ p: CGPoint) -> Bool {
        let a = abs(p.x - cx(L.front)), b = doorY() - p.y
        return b > -0.08 && b < 2.35 && (b > 1 ? a < 1.05 : a < 0.62)
    }
    /** Lỡ bấm vào nhà: không mất lượt. Nhà lắc như có người gõ cửa, các đèn bấm được cùng nhún và hiện vòng gọi (chamNha của web). */
    private func chamNha() {
        nhaRung = 1; goi = 1
        sfx.play("off", pan: pan(L.exit), vol: 0.55); host?.haptic("soft")
        for j in L.lamps.indices where j < lampSp.count && Engine.can(L, S, j) { lampSp[j].y = 2.4 }
    }

    /** drawLampRipple của bản 21/12: vòng sáng vàng lan ra từ đèn vừa chạm, p 0..1 trong 0,56 s. */
    private func vongCham(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ p: CGFloat) {
        let r = 0.31 + 0.79 * (1 - (1 - p) * (1 - p)), w = 0.10 - 0.04 * p, a = 0.94 * (1 - p * p)
        g.saveGState()
        g.setStrokeColor(UIColor(255, 218, 144).withAlphaComponent(0.56 * a * 0.6).cgColor); g.setLineWidth(2 * w)
        g.strokeEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
        g.setStrokeColor(DuongTG.hx("#fff3c9")); g.setAlpha(a); g.setLineWidth(max(1.15 / cs, 0.042 - 0.022 * p))
        g.strokeEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
        g.restoreGState()
    }

    /** Nhà ở cửa ra (drawGate + drawHouse + veNha của web): quầng ấm, khói ống khói, nhà sáng dần khi cửa hút và khi đàn về, nén giãn lò xo, cổng xoáy; cửa còn tối thì có ánh ấm mời và tia ấm bay lên. */
    private func veNhaCua(_ g: CGContext, _ t: CGFloat) {
        let qx = cx(L.front), day = doorY(), my = home.y, w0 = Theme.so(li)
        let nhip = 0.5 + 0.5 * sin(t * 2.6), m = hutM, sg = sangNhaV
        let lac = nhaRung > 0 ? sin(t * 46) * 0.03 * nhaRung : 0
        let lit = min(1, CGFloat(S.s.filter { $0.st == St.HOME }.count) / CGFloat(max(1, L.swarms.count)))
        let R = 1.05 + 0.2 * m
        blitR(g, warm, CGRect(x: qx - R, y: day - R * 0.75, width: 2 * R, height: 1.9 * R), ((winT >= 0 ? 0.25 : 0.36) + 0.10 * nhip + 0.16 * m) * (0.56 + 0.44 * sg), lop: 1)
        blit(g, warm, qx, day - 0.9, 1.7, min(1, (0.2 + 0.3 * lit) * (0.35 + 0.65 * sg) + exitFlash * 0.14), lop: 1)
        chonTach(g, CGRect(x: qx - 0.95, y: day - 2.3, width: 1.9, height: 2.25))
        defer { tach = false }
        let lopAm = tach ? 2 : 0   // quầng ấm cộng sáng lên nhà: nhà đã tách lớp thì phải nằm ở lớp quầng trên
        if w0 == 0 {   // khói ống khói nhà nấm
            for i in 0..<4 {
                let u = (t * 0.16 + CGFloat(i) / 4).truncatingRemainder(dividingBy: 1), r = 0.07 + 0.2 * u
                let x = qx + 0.674 + 0.16 * u + 0.05 * sin(u * 7 + CGFloat(i)), y = day - 2.36 - 0.6 * u
                let ok = CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r), ak = 0.42 * min(1, u * 6) * (1 - u)
                if tach, let q = khoi.cgImage { vat(g, q, ok, ak) } else { khoi.veO(g, ok, .normal, ak) }
            }
        }
        let sang = min(1, 0.25 + sg * 0.46 + 0.29 * lit + exitFlash * 0.16)
        g.saveGState()
        g.translateBy(x: qx + lac, y: day); g.scaleBy(x: 1 - hs * 0.5, y: 1 + hs * 0.8 - 0.018 * m * sin(t * 13))
        let nk = Theme.nha(w0)
        if w0 == 0 {
            let H = NR / kit.ratio(nk)
            stand(nk, 0, 0.01, H)   // bản Android: nhà nấm giữ màu gốc, không nhuộm đêm
            let wa = (0.14 + 0.49 * sang) * (0.9 + 0.1 * nhip)
            for x: CGFloat in [-0.706, 0.706] { blitN(g, warm, x, -0.85, 0.46, wa, lopAm) }
            congXoay(g, sang, m, nhip)
        } else if let A = GameView.NEO[w0] {
            let k: CGFloat = 0.00387, sz = kit.px(nk)
            let r = CGRect(x: -A.0 * k, y: -A.1 * k, width: sz.width * k, height: sz.height * k)
            if let i = tinted(nk, [0.56, 0.57, 0.73]) { veKhit(khoa(nk, i), i, r, 1) }
            let sang = min(1, sg * 0.8 + 0.35 * lit + exitFlash * 0.4)   // nhaChuDe của bản Android
            if let i = tinted(nk, [0.97, 0.95, 1]) { veKhit(khoa(nk, i), i, r, sang) }
            let wa = (0.28 + 0.45 * sang) * (0.92 + 0.08 * nhip)
            for x in [-A.2, A.2] { blitN(g, warm, x * k, -A.3 * k, 112 * k, wa, lopAm) }
            g.saveGState(); g.translateBy(x: 0, y: 0.09); g.scaleBy(x: 0.765, y: 0.9); congXoay(g, sang, m, nhip); g.restoreGState()
        }
        blitN(g, warm, 0, -0.6, 0.65, (0.21 + 0.09 * nhip + 0.08 * m) * (0.76 + 0.24 * sg), lopAm)
        g.restoreGState()
        if winT < 0 {
            let warmth = 1 - sg
            blit(g, sangH("#ffc34e"), qx, my, 0.82 + 0.065 * nhip, warmth * (0.49 + 0.15 * nhip), lop: 2)
            blitR(g, sangH("#ffc057"), CGRect(x: qx - 0.85, y: day - 0.03 - 0.85 * 0.32, width: 1.7, height: 1.7 * 0.32), warmth * 0.38, lop: 2)
            if warmth > 0.25 {
                for i in 0..<3 {
                    let u = (t * 0.44 + CGFloat(i) / 3).truncatingRemainder(dividingBy: 1), s = sin(.pi * u)
                    glintV(g, qx + (i == 1 ? 1 : -1) * (0.28 + 0.085 * sin(CGFloat(i) + t * 1.65)), day - 0.13 - 0.73 * u, 0.036 * s * warmth, "#ffe794")
                }
            }
        }
    }

    /** Cổng xoáy trong khung cửa: lòng cửa, hai lớp xoáy ngược nhau, 3 vòng hút vào, lõi sáng; nhà còn tối thì cửa sẫm lại (paintPortal của web). Toạ độ: gốc ở chân bậc cửa. */
    private func congXoay(_ g: CGContext, _ sang: CGFloat, _ hut: CGFloat, _ nhip: CGFloat) {
        let cr: CGFloat = 0.328, c0: CGFloat = 0.31, c1: CGFloat = 0.63, c2: CGFloat = 0.95
        g.saveGState()
        let p = CGMutablePath()
        p.move(to: CGPoint(x: -cr, y: -c0)); p.addLine(to: CGPoint(x: -cr, y: -c1))
        for i in 1...24 { let a = .pi + .pi * CGFloat(i) / 24; p.addLine(to: CGPoint(x: cr * cos(a), y: -c1 + (c2 - c1) * sin(a))) }
        p.addLine(to: CGPoint(x: cr, y: -c0)); p.closeSubpath()
        g.addPath(p); g.clip()
        let my = -(c0 + c2) / 2, r: CGFloat = 0.52
        GameView.LONGCUA.veO(g, CGRect(x: -r, y: my - r * 1.05, width: 2 * r, height: 2.1 * r))
        for (z, v, a) in [(CGFloat(1.12), CGFloat(1), CGFloat(0.8)), (0.78, 1.7, 0.5)] {
            g.saveGState(); g.translateBy(x: 0, y: my); g.rotate(by: calmV ? 0.6 : -hutP * 5.2 * v)
            GameView.XOAYC.veO(g, CGRect(x: -r * z, y: -r * z, width: 2 * r * z, height: 2 * r * z), .plusLighter, a * (0.62 + 0.38 * hut))
            g.restoreGState()
        }
        g.setBlendMode(.plusLighter); g.setStrokeColor(DuongTG.hx("#FFF3CF"))
        for i in 0..<(calmV ? 0 : 3) {
            let u = (hutP * 1.15 + CGFloat(i) / 3).truncatingRemainder(dividingBy: 1), s = pow(1 - u, 1.25)
            g.setAlpha(min(1, u * 4) * (1 - u * 0.4) * (0.4 + 0.4 * hut)); g.setLineWidth(0.008 + 0.024 * s)
            g.strokeEllipse(in: CGRect(x: -r * 0.74 * s, y: my - r * 0.8 * s, width: 2 * r * 0.74 * s, height: 2 * r * 0.8 * s))
        }
        g.setAlpha(1)
        let k0 = 0.15 * (1 + 0.35 * hut)
        white.veO(g, CGRect(x: -k0, y: my - k0, width: 2 * k0, height: 2 * k0), .plusLighter, 0.6 + 0.25 * nhip)
        if sang < 1 {
            g.setBlendMode(.multiply); g.setAlpha((1 - sang) * 0.65); g.setFillColor(DuongTG.hx("#925d5a"))
            g.fill(CGRect(x: -r, y: my - r * 1.2, width: 2 * r, height: 2.4 * r))
        }
        g.restoreGState()
    }

    /** Luồng sáng trên lối vào cửa: 22 hạt trôi, cong về phía mi cửa rồi tan trước cổng; đàn tới gần thì sáng hơn và nhuốm màu đàn (doorCurrent của web). */
    private func veLuongCua(_ g: CGContext, _ t: CGFloat) {
        var st: CGFloat = 0, co = "#ffcf72"
        for k in S.s.indices {
            let w = S.s[k]; var pw: CGFloat = 0
            if w.st == St.MAZE && w.n == L.front { pw = CGFloat((Double(w.t) + acc / TICK) / Double(K)) }
            else if let h = hut[k], w.st == St.EXIT || w.st == St.HOME { pw = min(1, max(0, (1.02 - CGFloat((time - h.t) / DD)) / 0.46)) }
            if pw > st { st = min(1, pw); co = GameView.GP2[min(5, max(0, w.q))] }
        }
        if over && st < 0.01 { return }
        let fx0 = cx(L.front), fy = cy(L.front), rise = fy - home.y, pulse = 0.5 + 0.5 * sin(t * 2.2)
        blitR(g, sangH("#ffb253"), CGRect(x: fx0 - 0.77, y: fy - 0.08 * 0.48 - 0.77 * 0.48, width: 1.54, height: 1.54 * 0.48), 0.22 + 0.06 * pulse + 0.18 * st, lop: 2)
        blitR(g, sangH("#ffd68e"), CGRect(x: fx0 - 0.73 * 0.47, y: fy - rise * 0.52 - 0.73, width: 1.46 * 0.47, height: 1.46), 0.17 + 0.18 * st, lop: 2)
        let cam = sangH("#ffb34f"), mau = sangH(co), kem = sangH("#ffde8f")
        for i in 0..<22 {
            let seed = CGFloat(i) * 2.39996, side: CGFloat = i % 2 == 1 ? 1 : -1
            let u = (t * (0.47 + 0.16 * (0.5 + 0.5 * sin(seed))) + CGFloat(i) * 0.618034).truncatingRemainder(dividingBy: 1)
            let e = u * u * (0.82 + 0.18 * u), r = (1 - u) * (0.36 + 0.23 * cos(seed * 2)), a = seed + t * 0.76 + 3 * u
            let x = fx0 + side * r * (0.73 + 0.42 * sin(a)) + 0.095 * sin(a + 4 * u) * (1 - e)
            let y = fy + (0.13 + 0.16 * cos(seed)) * (1 - u) - rise * e + 0.055 * sin(a * 1.3)
            let al = pow(max(0, sin(.pi * u)), 0.85) * (0.67 + 0.33 * sin(4 * t + seed))
            let sz = (0.011 + 0.014 * (0.5 + 0.5 * cos(seed * 3))) * (1 + 0.22 * st)
            blit(g, i % 4 != 0 ? cam : mau, x, y, sz * 6, al * (0.53 + 0.25 * st), lop: 2)
            blit(g, kem, x, y, sz * 2.8, al * 0.68, lop: 2)
            if i % 7 == 0 { glintV(g, x, y, sz * 2.65, "#fffbdb", al * 0.94) }
            else if al > 0.01 { g.setFillColor(UIColor(255, 253, 230).withAlphaComponent(min(1, al * 0.94)).cgColor); g.fillEllipse(in: CGRect(x: x - sz, y: y - sz, width: 2 * sz, height: 2 * sz)) }
        }
    }

    /** Đàn đang bị hút qua cửa: 8 bóng mờ nối đuôi, đầu đàn nhỏ dần và xoay, chạm cửa thì cửa loé và vòng sáng lan (pullThroughDoor của web). */
    private func veHut(_ g: CGContext, _ t: CGFloat) {
        for (k, h) in hut {
            guard h.d != nil, let w = S.s[safe: k] else { continue }
            let u = CGFloat((time - h.t) / (DD * 0.9))
            if u > 1.24 { continue }
            let c = w.q, co = sangs[min(5, max(0, c))], kem = sangH("#ffe4a3")
            for i in stride(from: 8, to: 0, by: -1) {
                let tt = u - CGFloat(i) * 0.031
                if tt <= 0 || tt >= 1 { continue }
                let p = cuaPos(h, tt), al = (1 - CGFloat(i) / 9) * min(1, (1 - tt) * 6)
                blit(g, co, p.x, p.y, 0.29, 0.34 * al)
                blit(g, kem, p.x, p.y, 0.095, 0.54 * al)
            }
            if u < 1 {
                let p = cuaPos(h, u), s = 1 - 0.93 * pow(u, 1.85), a = min(1, (1 - u) * 8)
                blit(g, co, p.x, p.y + 0.1 * s, 0.54 * s, 0.46)
                if a < 0.999 { g.saveGState(); g.setAlpha(a); g.beginTransparencyLayer(auxiliaryInfo: nil) }
                Dom61.veDau(g, c, p.x, p.y, s * GameView.CO_DOM, t, 1, 0.52 + 0.45 * sin(44 * t), h.side * 0.19 * (1 - u))
                if a < 0.999 { g.endTransparencyLayer(); g.restoreGState() }
            }
            if u > 0.78 {
                let q = (u - 0.78) / 0.46, pp = sin(q * .pi)
                blit(g, co, home.x, home.y, 0.78, 0.52 * pp, lop: 2)
                glintV(g, home.x, home.y, 0.225 * pp, "#fffde4")
                g.saveGState(); g.setAlpha(0.32 * pp); g.setStrokeColor(DuongTG.hx("#fff2b3")); g.setLineWidth(0.013)
                let rr = 0.18 + 0.25 * q; g.strokeEllipse(in: CGRect(x: home.x - rr, y: home.y - rr, width: 2 * rr, height: 2 * rr)); g.restoreGState()
            }
        }
    }

    /** Lúc đàn lọt hẳn vào nhà (arrivals61 bản 21/12): quầng ấm ở cửa, 6 tia vàng bung ra rồi bay lên; đàn cuối lúc thắng loé to hơn.
        Thêm homeCheer8: mỗi đàn về, sao vàng bắn thành hình quạt hai bên cửa (đàn cuối 3 tia mỗi bên, rộng và cao hơn). */
    private func veDenNha(_ g: CGContext) {
        if calmV { return }
        let e: (CGFloat) -> CGFloat = { 1 - pow(1 - min(1, max(0, $0)), 3) }
        let vang = sangH("#ffc457")
        veCheer(g)
        for (n, a) in denNha.enumerated() {
            let t = CGFloat((time - a.at) / 0.66)
            if t <= 0 || t >= 1 { continue }
            let finish = winT >= 0 && n == denNha.count - 1
            let p = sin(t * .pi), ox = home.x, oy = home.y + 0.16
            blit(g, vang, ox, oy, finish ? 0.81 : 0.62, (finish ? 0.61 : 0.40) * p, lop: 2)
            for i in 0..<6 {
                let an = 0.18 + CGFloat(i) * 1.0472 + 0.36 * t, d = 0.17 + (0.47 + 0.21 * CGFloat(i % 2)) * e(t)
                let x = ox + d * cos(an), y = oy + d * sin(an) - 0.34 * t
                blit(g, vang, x, y, 0.16 * p, 0.65, lop: 2)
                glintV(g, x, y, (i % 2 == 1 ? 0.055 : 0.081) * p * (finish ? 1.36 : 1.12), "#fff2b3")
            }
        }
    }
    /** homeCheer8: chạy theo giờ thật của bàn; vẽ đàn mới nhất và đàn trước đó (mờ đi trong .16 s khi đàn mới bắt đầu). */
    private func veCheer(_ g: CGContext) {
        guard let last = denNha.lastIndex(where: { $0.started }) else { return }
        let x = home.x, y = home.y + 0.06
        let headroom = clamp01((y + oy / cs - 0.24) / 1.9)
        let leftSpace = x + ox / cs, rightSpace = bounds.width / cs - leftSpace
        for i in max(0, last - 1)...last {
            let a = denNha[i], age = CGFloat(time - a.at)
            let final = winT >= 0 && i == denNha.count - 1, duration: CGFloat = final ? 0.83 : 0.59
            let fade: CGFloat = i == last ? 1 : max(0, 1 - CGFloat(time - denNha[last].at) / 0.16)
            if age < 0 || age >= duration || fade <= 0 { continue }
            let hue = GameView.GP2[safe: S.s[safe: a.k]?.q ?? -1] ?? "#ffce63"
            let n = final ? 3 : 2
            for side: CGFloat in [-1, 1] { for j in 0..<n {
                let delay = CGFloat(j) * 0.051 + (side == 1 ? 0.022 : 0), u = (age - delay) / (duration - delay)
                if u <= 0 || u >= 1 { continue }
                let progress = 1 - (1 - u) * (1 - u), light = sin(.pi * pow(u, 0.72)) * fade
                let span: CGFloat = final ? 1.44 : 1.05, space = max(0, (side < 0 ? leftSpace : rightSpace) - 0.32)
                let reach = min(space, span) * (1 - CGFloat(j) * 0.34 / span)
                let rise = (0.68 + CGFloat(j) * 0.46 + (final ? 0.18 : 0)) * headroom
                let dx = side * (0.13 + reach * progress), dy = -rise * (3 * u - 2.2 * u * u)
                let r = (j == 1 ? 0.15 : 0.112) * (final ? 1 : 0.82) * light
                let tone = j == 1 ? hue : "#ffb52f"
                for m in 1...2 {
                    let v = u - 0.065 * CGFloat(m)
                    if v <= 0 { continue }
                    let px = x + side * (0.13 + reach * v * (2 - v)), py = y - rise * (3 * v - 2.2 * v * v)
                    blit(g, sangH(tone), px, py, 0.13, 0.60 * light, lop: 2)
                    chamTron(g, px, py, r * 0.24, UIColor(hex: "#ffe898"), 1)
                }
                blit(g, sangH(tone), x + dx, y + dy, 0.29, 0.96 * light, lop: 2)
                glintV(g, x + dx, y + dy, r * 1.14, "#ffbb43")
                glintV(g, x + dx, y + dy, r * 0.76, "#fffbe1")
            } }
        }
    }

    // ---------- vòng nấm (PortalFX của web) ----------
    // Luật vẫn đi qua hai ô như cũ; chỉ phần hiển thị cú nhảy được kéo dài 2,08 s (cả nhịp chơi chậm lại trong lúc nhảy, như web).
    // Đầu đàn: hạ xuống tâm vòng vào và thu nhỏ, cầu sao chổi bay sang vòng kia, rồi nhô lên từ vòng ra, mang đà về ô kế tiếp.
    private struct CongNam {
        let k: Int, a: Int, b: Int
        let dx: CGFloat, dy: CGFloat, vx: CGFloat, vy: CGFloat, ex: CGFloat, ey: CGFloat, z: CGFloat, roll: CGFloat, beat: CGFloat
        let c: Int
        let bay: Bay
        var p: CGFloat = 0
    }
    private var congNam: CongNam?
    /** Vòng đàn sắp vào (hoặc đang vào); vòng còn lại là vòng ra. */
    private var vaoVong = -1
    private var calmV: Bool { UIAccessibility.isReduceMotionEnabled }
    /** Thời điểm cố định cho nhịp trang trí khi bật Giảm chuyển động (chọn để không đàn nào đang chớp mắt). */
    static let T_CALM: CGFloat = 2.2
    private var nhayGiay: Double { calmV ? 0.5 : 2.08 }
    private static let CYAN = "#70f5ff", ICE = "#deffff", LILAC = "#c2aaff"
    private func clamp01(_ u: CGFloat) -> CGFloat { min(1, max(0, u)) }
    private func rampV(_ a: CGFloat, _ b: CGFloat, _ v: CGFloat) -> CGFloat { let u = clamp01((v - a) / (b - a)); return u * u * (3 - 2 * u) }
    private func curveV(_ a: CGFloat, _ b: CGFloat, _ c: CGFloat, _ p: CGFloat) -> CGFloat { rampV(a, b, p) * (1 - rampV(b, c, p)) }

    /** Màn 63 và 65: vài thế cờ đổi kết quả khi các đàn bay lệch nhịp, nên giữ cách cũ là cả ván chậm lại lúc có đàn nhảy. */
    private static let MAN_NHIP_CU: Set<Int> = [62, 64]
    private var nhipCu = false
    /** Số nhịp của cú nhảy qua vòng nấm: đủ dài cho hiệu ứng 2,08 s. 0 là dùng K như ô thường. */
    private var nhipNhay: Int { nhipCu ? 0 : max(K, Int((nhayGiay * GameView.NHIP_BAY / TICK).rounded())) }
    private func nhipO(_ w: Swarm) -> Int { !nhipCu && dangNhay(w) ? nhipNhay : K }

    /** Hệ số nhịp chơi ở màn nhipCu: đang có đàn nhảy qua vòng thì K tick kéo dài thành 2,08 s. */
    private func nhipCong() -> Double {
        guard nhipCu, L.vong.count == 2, S.s.contains(where: { dangNhay($0) }) else { return 1 }
        return Double(K) * TICK / nhayGiay
    }

    /** track của web: giữ cú nhảy đang diễn ra, chụp vị trí đang thấy của đầu đàn lúc bắt đầu. */
    private func theoCong(_ dt: Double) {
        guard L.vong.count == 2 else { congNam = nil; return }
        guard let k = S.s.indices.first(where: { dangNhay(S.s[$0]) }) else {
            congNam = nil
            if let w = S.s.first(where: { $0.st == St.MAZE && $0.n >= 0 && L.vong.contains($0.n) }) { vaoVong = w.n }
            return
        }
        let w = S.s[k]; vaoVong = w.c
        let p = clamp01(CGFloat((Double(w.t) + acc / TICK) / Double(nhipO(w))))
        if congNam == nil || congNam!.k != k || congNam!.a != w.c {
            guard k < dau.count else { return }
            let d = dau[k], air = d.air
            let ax = cx(w.c), ay = cy(w.c), bx = cx(w.n), by = cy(w.n)
            let next = Engine.target(L, S, k), ra = next < 0 ? -1 : Engine.oToi(L, S, k, next, w.n)
            let tx = ra >= 0 ? cx(ra) : bx, ty = ra >= 0 ? cy(ra) : by
            let lead = CGFloat(max(0, dt - Double(p) * nhayGiay))
            let bay = Bay(k, time)
            if let a = air { bay.bui = a.bui }
            congNam = CongNam(k: k, a: w.c, b: w.n,
                              dx: d.x - ax + (air?.dx ?? 0) + d.vx * lead, dy: d.y - ay + (air?.dy ?? 0) + d.vy * lead,
                              vx: d.vx, vy: d.vy, ex: tx - bx, ey: ty - by, z: d.z, roll: air?.roll ?? 0,
                              beat: air?.beat ?? CGFloat(time) * 38, c: w.q, bay: bay)
        }
        congNam!.p = p
    }

    /** pose của web: nửa đầu hạ xuống tâm vòng vào (đường Hermite, xoáy nhẹ) và thu nhỏ; nửa sau nhô lên từ vòng ra. */
    private func congPose(_ o: CongNam) -> (CGFloat, CGFloat, CGFloat) {
        let p = o.p, G = CGFloat(nhayGiay)
        if p < 0.5 {
            let u = clamp01(p / 0.292), v = 1 - u, k = v * v * (1 + 2 * u)
            let h = u * v * v * 0.292 * G / (1 + u * 2.3), r = 0.14 * 16 * u * u * v * v
            return (o.dx * k + o.vx * h + r * sin(4.4 * u), o.dy * k + o.vy * h + r * cos(4.4 * u), o.z * (1 - rampV(0.008, 0.292, p)))
        }
        let u = clamp01((p - 0.64) / 0.36), lift = u * u * (3 - 2 * u), push = pow(u, 6) * 0.18
        return (0.145 * sin(.pi * lift) + push * o.ex, -0.46 * lift - 0.09 * sin(.pi * lift) + push * o.ey,
                rampV(0.64, 0.92, p) + 0.062 * curveV(0.76, 0.91, 1, p))
    }

    /** move của web: đặt đầu đàn theo cú nhảy (sau lò xo và dáng bay thường, nên ghi đè lên chúng). */
    private func diCong() {
        guard L.vong.count == 2, let o = congNam, o.k < dau.count else { return }
        let d = dau[o.k]
        let base = o.p < 0.5 ? o.a : o.b
        let (dx, dy, z) = congPose(o)
        let p = o.p, r = rampV(0.64, 1, p), calm = calmV
        let lift: CGFloat = calm ? 0 : 1
        if calm { d.air = nil } else {
            let a = o.bay, beat = o.beat + p * CGFloat(nhayGiay) * 39
            a.rise = 1; a.lift = lift; a.dy = -0.46 * r; a.dx = 0; a.phase = 0; a.beat = beat
            a.roll = o.roll * (1 - rampV(0, 0.28, p)) + 0.24 * sin(5.9 * rampV(0, 0.3, p)) * (1 - rampV(0.24, 0.3, p)) + 0.285 * o.ex * r
            a.wing = 0.51 + 0.45 * sin(beat); a.seed = 43 * CGFloat(o.k); a.at = time
            while let f = a.bui.first, time - f.t > 0.46 { a.bui.removeFirst() }
            d.air = a
        }
        let speed = 1.08 / (0.36 * CGFloat(nhayGiay)) * pow(clamp01((p - 0.64) / 0.36), 5)
        d.x = cx(base) + dx; d.y = cy(base) + dy + 0.46 * r * lift; d.z = z
        d.vx = speed * o.ex; d.vy = speed * o.ey; d.moving = true
    }

    // công cụ vẽ của PortalFX, đơn vị ô
    private var congQC = [String: UIImage]()
    /** glow của web: quầng màu h, đục 1 / .72 / .26 / 0 ở tâm / .22 / .55 / mép. */
    private func congQ(_ h: String) -> UIImage {
        if let i = congQC[h] { return i }
        let i = GameView.radial(UIColor(cgColor: DuongTG.hx(h)), 128, al: [1, 0xb7 / 255, 0x42 / 255, 0], loc: [0, 0.22, 0.55, 1]); congQC[h] = i; return i
    }
    /** Quầng hoà trộn thường (sau g.restore của web, nét vẽ quay về source-over). */
    private func quangN(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ h: String, _ a: CGFloat) {
        if a <= 0.005 || r <= 0 { return }
        congQ(h).veO(g, CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r), .normal, min(1, a))
    }
    private func diemV(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ h: String, _ a: CGFloat, cong: Bool = false) {
        if r <= 0 || a <= 0.005 { return }
        g.saveGState(); if cong { g.setBlendMode(.plusLighter) }
        g.setFillColor(DuongTG.hx(h)); g.setAlpha(min(1, a)); g.fillEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
        g.restoreGState()
    }
    /** star của web: sao bốn cánh, cánh ngang ngắn hơn (0,8). */
    private func saoC(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ h: String, _ a: CGFloat, cong: Bool = false) {
        if r <= 0 || a <= 0.005 { return }
        g.saveGState(); if cong { g.setBlendMode(.plusLighter) }
        g.setFillColor(DuongTG.hx(h)); g.setAlpha(min(1, a))
        g.move(to: CGPoint(x: x, y: y - r))
        for (u, v): (CGFloat, CGFloat) in [(1, -1), (1, 1), (-1, 1), (-1, -1)] {
            g.addQuadCurve(to: CGPoint(x: x + (u == v ? 0 : u * r * 0.8), y: y + (u == v ? v * r : 0)), control: CGPoint(x: x + u * r * 0.14, y: y + v * r * 0.14))
        }
        g.fillPath(); g.restoreGState()
    }
    /** ring của web: cung tròn tâm (0, 0) bán kính r, nét w. */
    private func vongC(_ g: CGContext, _ r: CGFloat, _ w: CGFloat, _ h: String, _ a: CGFloat, _ s: CGFloat = 0, _ len: CGFloat = 2 * .pi, cong: Bool = false) {
        if a <= 0.005 || r <= 0 || w <= 0 { return }
        g.saveGState(); if cong { g.setBlendMode(.plusLighter) }
        g.setStrokeColor(DuongTG.hx(h)); g.setAlpha(min(1, a)); g.setLineWidth(w); g.setLineCap(.round)
        g.addArc(center: .zero, radius: r, startAngle: s, endAngle: s + len, clockwise: false)
        g.strokePath(); g.restoreGState()
    }

    /** makeWell của web: đĩa xanh tím với 3 dải xoắn vào tâm, vẽ một lần; mỗi khung chỉ quay cả đĩa. */
    private static let gieng: UIImage = {
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = false; f.preferredRange = .standard
        func gr(_ st: [(CGFloat, String)]) -> CGGradient {
            CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: st.map { DuongTG.hx($0.1) } as CFArray, locations: st.map { $0.0 })!
        }
        return UIGraphicsImageRenderer(size: CGSize(width: 224, height: 224), format: f).image { ctx in
            let g = ctx.cgContext
            g.translateBy(x: 112, y: 112); g.scaleBy(x: 224 / 0.68, y: 224 / 0.68)
            g.saveGState(); g.addEllipse(in: CGRect(x: -0.317, y: -0.317, width: 0.634, height: 0.634)); g.clip()
            g.drawRadialGradient(gr([(0, "#030d38"), (0.37, "#111458"), (0.67, "#3824ad"), (0.88, "#216afa"), (1, "#64eeff")]),
                                 startCenter: .zero, startRadius: 0.028, endCenter: .zero, endRadius: 0.312, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            g.restoreGState()
            g.setBlendMode(.plusLighter)
            let dai = gr([(0, "#956dff59"), (0.42, "#638dff"), (0.84, "#83dcff"), (1, "#90f9ff")])
            for j in 0..<3 {
                g.saveGState(); g.rotate(by: 2 * .pi * CGFloat(j) / 3)
                let p = CGMutablePath()
                for n in 0...48 {
                    let v = CGFloat(n) / 48, r = 0.048 + 0.248 * pow(v, 1.8), a = 4.65 * (v - 1), q = CGPoint(x: cos(a) * r, y: sin(a) * r)
                    if n == 0 { p.move(to: q) } else { p.addLine(to: q) }
                }
                for n in stride(from: 47, through: 0, by: -1) {
                    let v = CGFloat(n) / 48, r = 0.048 + 0.248 * pow(v, 1.8) - 0.055 * sin(.pi * v) * v, a = 4.65 * (v - 1) + 0.34 * sin(.pi * v)
                    p.addLine(to: CGPoint(x: cos(a) * r, y: sin(a) * r))
                }
                p.closeSubpath()
                g.saveGState(); g.addPath(p); g.clip(); g.setAlpha(0.88)
                g.drawRadialGradient(dai, startCenter: .zero, startRadius: 0.03, endCenter: .zero, endRadius: 0.30, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
                g.restoreGState()
                g.setStrokeColor(DuongTG.hx(GameView.LILAC)); g.setAlpha(0.57); g.setLineWidth(0.012); g.setLineCap(.round)
                g.addArc(center: .zero, radius: 0.256, startAngle: 0.17, endAngle: 0.17 + 0.89, clockwise: false); g.strokePath()
                g.restoreGState()
            }
        }
    }()

    /** paint của web: một vòng nấm. Vòng vào hút sợi sáng xoắn vào trong, vòng ra đẩy sợi bay lên; lúc có đàn nhảy thì sáng màu đàn. */
    private func veVong(_ g: CGContext, _ i: Int, _ t0: CGFloat) {
        let calm = calmV, t: CGFloat = calm ? 0 : t0
        let entry = i == (vaoVong >= 0 && L.vong.contains(vaoVong) ? vaoVong : L.vong[1])
        let o = congNam, p: CGFloat = o?.p ?? -1, dir: CGFloat = entry ? 1 : -1
        let energy = entry ? curveV(0, 0.22, 0.56, p) : curveV(0.02, 0.65, 1, p)
        let surge = entry ? curveV(0, 0.255, 0.43, p) : curveV(0.46, 0.65, 0.93, p)
        let color = o.map { GameView.GP2[$0.c % 6] } ?? GameView.CYAN
        let pulse = 0.5 + 0.5 * sin(3.2 * t)
        let theta = dir * (t * 2.1 + (calm ? 0 : 2 * .pi * rampV(entry ? 0 : 0.43, entry ? 0.35 : 0.93, p)))
        let x = cx(i), y = cy(i), sy: CGFloat = 0.94
        let CY = GameView.CYAN, ICE = GameView.ICE
        // quầng cộng sáng dưới ảnh vòng: lớp quangD (toạ độ bàn chơi, không theo phép biến đổi)
        func Q(_ r: CGFloat, _ h: String, _ a: CGFloat) { blitR(g, congQ(h), CGRect(x: x - r, y: y - r * sy, width: 2 * r, height: 2 * r * sy), a, lop: 1) }
        g.saveGState(); g.translateBy(x: x, y: y); g.scaleBy(x: 1, y: sy)
        diemV(g, 0, 0.044, 0.505, "#0c1755", 0.73)
        Q(0.87 + 0.22 * energy, "#255bff", 0.54 + 0.12 * pulse)
        Q(0.79, CY, 0.18 * (1 - energy))
        Q(0.79 + surge * 0.39, color, 0.7 * energy)
        vongC(g, 0.46 + 0.02 * pulse, 0.027, "#4b94ff", 0.62, cong: true)
        let z = 1.105 + 0.12 * energy
        imgAt("vongnam", -0.46 * z, -0.535 * z, z * 0.92, z * 1.07)
        g.saveGState()
        let size = 1 + 0.035 * pulse + energy * 0.2
        g.scaleBy(x: size, y: size)
        g.saveGState(); g.rotate(by: theta); GameView.gieng.veO(g, CGRect(x: -0.34, y: -0.34, width: 0.68, height: 0.68), .normal, 1); g.restoreGState()
        vongC(g, 0.301, 0.048, "#2467ff", 0.84, cong: true)
        vongC(g, 0.303, 0.021, CY, 0.96, cong: true)
        vongC(g, 0.323, 0.01, ICE, 0.7, cong: true)
        for j in 0..<2 { vongC(g, 0.305, 0.034, ICE, 0.91, theta + CGFloat(j) * .pi, 0.8, cong: true) }
        if !entry {
            blit(g, congQ(CY), 0, 0, 0.22, 0.26 * (1 - energy)); blit(g, congQ(color), 0, 0, 0.22, 0.96 * energy)
            saoC(g, 0, 0, 0.061 + 0.04 * energy, ICE, 0.93, cong: true)
        } else { diemV(g, 0, 0, 0.069, "#210f54", 0.25, cong: true) }
        g.restoreGState()
        // sợi sáng: xoắn vào ở vòng vào, bay lên ở vòng ra
        for j in 0..<16 {
            let fj = CGFloat(j)
            let f = (t * (0.46 + 0.07 * CGFloat(j % 3)) + fj * 0.61803).truncatingRemainder(dividingBy: 1), u = entry ? 1 - f : f
            let a = 2 * .pi * (fj * 0.382 + dir * f * 0.51) + dir * (t * 0.38 + 0.86 * energy), r = 0.112 + u * (0.55 + 0.14 * energy)
            let X = r * cos(a), Y = r * sin(a) - (entry ? 0 : 0.165 * f)
            let v = sin(.pi * f), b = 0.01 + 0.016 * v
            quangN(g, X, Y, 0.096, j % 2 == 1 ? CY : GameView.LILAC, 0.65 * v)
            if j % 4 != 0 { diemV(g, X, Y, b, ICE, v) } else { saoC(g, X, Y, b * 2.7, ICE, v) }
        }
        // 3 sao quay quanh vành
        for j in 0..<3 {
            let a = dir * (t * 1.09 + 1.42 * energy) + 2 * .pi * CGFloat(j) / 3, r = 0.53 + 0.018 * sin(2 * t + CGFloat(j))
            vongC(g, r, 0.012, CY, 0.47, a - 0.86, 0.91)
            let X = r * cos(a), Y = r * sin(a)
            quangN(g, X, Y, 0.115, CY, 0.85); saoC(g, X, Y, 0.063 + 0.015 * pulse, ICE, 1)
        }
        if energy > 0 {
            // vòng năng lượng thu vào (vòng vào) / lan ra (vòng ra), 24 hạt bung, sao giữa
            for j in 0..<2 {
                let u = clamp01((p - (entry ? 0.01 : 0.55) - 0.072 * CGFloat(j)) / (entry ? 0.31 : 0.345))
                let r = entry ? 0.78 - 0.63 * u : 0.2 + 0.68 * (1 - (1 - u) * (1 - u)), v = sin(.pi * u)
                vongC(g, r, 0.053 * (1 - 0.52 * u), color, 0.48 * v)
                vongC(g, r + 0.018, 0.014, ICE, 0.94 * v)
            }
            for j in 0..<24 {
                let u = clamp01((p - (entry ? 0.012 : 0.59) - 0.018 * CGFloat(j % 6)) / (entry ? 0.226 : 0.29))
                let v = sin(.pi * u)
                if v <= 0.005 { continue }
                let f = entry ? 1 - u : 1 - (1 - u) * (1 - u)
                let a = CGFloat(j) * 2.4 + dir * u * 1.65, r = 0.12 + (0.47 + 0.32 * CGFloat((j * 7) % 13) / 13) * f
                let X = cos(a) * r, Y = sin(a) * r - (entry ? 0 : 0.29 * u * u)
                quangN(g, X, Y, 0.11, color, v * 0.81)
                if j % 3 != 0 { diemV(g, X, Y, 0.024, color, v) } else { saoC(g, X, Y, 0.073, ICE, v) }
            }
            quangN(g, 0, 0, 0.44, color, surge * 0.95)
            saoC(g, 0, 0, 0.205, color, surge); saoC(g, 0, 0, 0.118, "#fffce2", surge)
        }
        g.restoreGState()
    }

    /** bridge của web: cầu chấm cong nối hai vòng, sao chổi bay dọc cầu kéo đuôi 25 hạt (vẽ trước đàn). */
    private func veCau(_ g: CGContext) {
        guard L.vong.count == 2, let o = congNam, !calmV else { return }
        let p = o.p, u = clamp01((p - 0.243) / 0.446), a = curveV(0.04, 0.3, 0.82, p)
        if a <= 0 { return }
        let A = CGPoint(x: cx(o.a), y: cy(o.a)), B = CGPoint(x: cx(o.b), y: cy(o.b))
        let dx = B.x - A.x, dy = B.y - A.y
        // đường dọc thì cong vào giữa bàn, tránh mép máy
        let doc = abs(dx) < 2, bow = min(1.15, hypot(dx, dy) * 0.18)
        let bx = doc ? (A.x + B.x > CGFloat(L.W) ? -bow : bow) : 0, by = doc ? 0 : -bow
        func pos(_ v: CGFloat) -> CGPoint { CGPoint(x: A.x + dx * v + 4 * bx * v * (1 - v), y: A.y + dy * v + 4 * by * v * (1 - v)) }
        let color = GameView.GP2[o.c % 6], CY = GameView.CYAN, ICE = GameView.ICE
        let n = Int(ceil(hypot(dx, dy) * 5.5))
        if n >= 2 { for j in 1..<n { let q = pos(CGFloat(j) / CGFloat(n)); diemV(g, q.x, q.y, 0.018, CY, 0.48 * a, cong: true) } }
        guard u > 0 && u < 1 else { return }
        func adv(_ t: CGFloat) -> CGFloat { t - sin(2 * .pi * t) / (2 * .pi) * 0.61 }
        let v = adv(u), b = rampV(0, 0.13, u) * (1 - rampV(0.85, 1, u))
        for j in stride(from: 24, through: 0, by: -1) {
            let f = CGFloat(j) / 25, h = (1 - f) * rampV(0, 0.11, u - f * 0.18)
            if h * b <= 0.005 { continue }
            var q = pos(adv(clamp01(u - f * 0.155))); q.y += sin(f * 9) * 0.042 * f
            blit(g, congQ(color), q.x, q.y, 0.13 * h + 0.048, 0.29 * b * h)
            diemV(g, q.x, q.y, 0.044 * h, ICE, 0.65 * b * h, cong: true)
            if j % 5 == 0 { saoC(g, q.x, q.y + 0.155 * f * cos(CGFloat(j) * 5), 0.045, color, h * b, cong: true) }
        }
        let q = pos(v)
        blit(g, congQ(color), q.x, q.y, 0.48, b); blit(g, congQ(CY), q.x, q.y, 0.25, 0.7 * b)
        diemV(g, q.x, q.y, 0.092, "#fffde1", b, cong: true); saoC(g, q.x, q.y, 0.185, ICE, 0.91 * b, cong: true)
    }

    // ---------- phản hồi khi chạm (nope, fx.match, fx.look, fx.miss, fx.beam, stepBump, drawJam, khoanhCong, blinkers của web) ----------
    /** Vừa chạm vào một đàn: màu và lúc chạm. */
    private var khop: (c: Int, at: Double)?
    /** Chạm đèn đã sáng: vòng trắng quanh đàn màu đó, còn t giây. */
    private var nhin: (k: Int, t: CGFloat)?
    /** Chạm sai đèn mà hoa pha i còn cần: hoa nhịp, đèn các màu của hoa có vòng, còn t giây. */
    private var truot: (i: Int, t: CGFloat)?
    /** Chuỗi đốm sáng chạy từ đèn tới hoa (chạy 0,9 s, nghỉ 0,25 s, chạy thêm một lần). */
    private struct Chuoi { let a, b: CGPoint; let c: Int; var t: CGFloat; var n: Int }
    private var chuoi: [Chuoi] = []
    /** Đàn bị chặn: lúc bắt đầu chờ, nhịp huých đã kêu, độ lệch đang lao, cổng rung tới lúc nào. */
    private var jam = [Int: Double](), dap = [Int: Int](), huc = [Int: CGPoint](), congRung = [Int: Double]()

    private func quenCham() { khop = nil; nhin = nil; truot = nil; chuoi.removeAll(); jam.removeAll(); dap.removeAll(); huc.removeAll(); congRung.removeAll() }
    private func ngau(_ a: CGFloat, _ b: CGFloat) -> CGFloat { CGFloat.random(in: a...b) }

    /** Chạm vào đèn chưa dùng được: đèn lắc, rồi chỉ cho thấy cần làm gì trước. */
    private func nope(_ j: Int) {
        let c = L.lamps[j].c
        shake[j] = 0.7; sfx.play("off", pan: pan(L.lamps[j].i)); host?.haptic("rigid")
        saiN0 += 1; khucSai += 1
        if Engine.lit(S, j) { if let k = S.s.firstIndex(where: { $0.st == St.MAZE && $0.q == c }) { nhin = (k, 1.6) }; return }
        if Engine.hong(L, S, j) { return }   // hết giờ / nến đã cháy: đồng hồ cát, cây nến tự cho thấy lý do
        let b = lampBody(L.lamps[j])
        let coDan = S.s.contains { $0.st == St.MAZE && $0.q == c }
        for i in 0..<L.N where L.flo[i] > 3 {
            guard let m = Engine.tachRa(L.flo[i]), m[0] == c || m[1] == c, !coDan,
                  S.s.indices.contains(where: { S.s[$0].st == St.UNBORN && L.swarms[$0].i == i }) else { continue }
            sen[i] = 0.8; chuoi.append(Chuoi(a: b, b: CGPoint(x: cx(i), y: cy(i)), c: c, t: 0, n: 0)); return
        }
        for i in 0..<L.N where L.flo[i] >= 1 && L.flo[i] <= 3 {
            guard let M = Engine.MIX[L.flo[i]], S.s.contains(where: { ($0.st == St.MAZE || $0.st == St.HOLD) && ($0.q == M[0] || $0.q == M[1]) }) else { continue }
            if M[2] == c || S.s.contains(where: { $0.st == St.HOLD && $0.c == i && $0.q == c }) {
                truot = (i, 3.8); chuoi.append(Chuoi(a: b, b: CGPoint(x: cx(i), y: cy(i)), c: c, t: 0, n: 0)); return
            }
        }
    }

    /** Có trúng thẳng thân một đèn không (0,39 ô): trúng thì ưu tiên đèn. */
    private func trungDen(_ p: CGPoint) -> Bool { L.lamps.contains { let b = lampBody($0); return hypot(p.x - b.x, p.y - b.y) < 0.39 } }
    /** Đàn đang đứng có đầu ở chỗ chạm. */
    private func danTai(_ p: CGPoint) -> Int? {
        S.s.indices.first { k in
            let w = S.s[k]
            guard w.st == St.MAZE, w.n < 0, k < dau.count else { return false }
            let d = dau[k]
            return hypot((p.x - d.x) / 0.32, (p.y - d.y + 0.045) / 0.55) < 1 || hypot((p.x - d.x) / 0.57, (p.y - d.y + 0.14) / 0.235) < 1
        }
    }
    /** Đàn đang chắn đường của đàn k (đứng ở ô kế tiếp hoặc đang bay vào đó). */
    private func chanBoi(_ k: Int) -> Int {
        let w = S.s[k], j = Engine.target(L, S, k)
        if j < 0 { return -1 }
        let n = Engine.oToi(L, S, k, j, w.c)
        return S.s.indices.first { m in m != k && S.s[m].st < 2 && (S.s[m].c == n || S.s[m].n == n) } ?? -1
    }

    /** Mỗi khung: hẹn giờ các vòng chỉ, chuỗi tia tới hoa, đàn bị chặn lao vào đàn chắn / huých cổng. */
    private func buocCham(_ fd: CGFloat) {
        if var n = nhin { n.t -= fd; nhin = n.t > 0 && n.k < S.s.count ? n : nil }
        if var m = truot { m.t -= fd; truot = m.t > 0 ? m : nil }
        for n in chuoi.indices {
            chuoi[n].t += fd
            let q = chuoi[n]
            if q.t < 0 { continue }
            let u = min(1, q.t / 0.9), e = u * u * (3 - 2 * u)
            let x = q.a.x + (q.b.x - q.a.x) * e, y = q.a.y + (q.b.y - q.a.y) * e - sin(.pi * e) * 0.35
            for _ in 0..<3 { spark(x + ngau(-0.06, 0.06), y + ngau(-0.06, 0.06), ngau(-0.2, 0.2), ngau(-0.2, 0.2), ngau(0.4, 0.9), CGFloat.random(in: 0...1) < 0.25 ? 7 : q.c) }
            if q.t > 0.9 && q.n < 1 { chuoi[n].n += 1; chuoi[n].t = -0.25 }
        }
        chuoi.removeAll { $0.t >= 0.9 }
        huc.removeAll(keepingCapacity: true)
        if over { return }
        let tt = time
        for k in S.s.indices {
            let w = S.s[k]
            if w.wait == 0 || w.st != St.MAZE || w.n >= 0 { jam[k] = nil; continue }
            if jam[k] == nil { jam[k] = tt }
            let j0 = jam[k]!, j = Engine.target(L, S, k)
            if j < 0 { continue }
            let n = Engine.oToi(L, S, k, j, w.c), a = CGPoint(x: cx(w.c), y: cy(w.c)), b = CGPoint(x: cx(n), y: cy(n))
            if w.wait == 2 {   // chờ trước cổng đóng: nhích tới chạm cổng, cổng rung nhẹ
                let t = (tt - j0).truncatingRemainder(dividingBy: 1.8), u = t < 0.45 ? CGFloat(sin(.pi * t / 0.45)) : 0
                huc[k] = CGPoint(x: (b.x - a.x) * 0.42 * u, y: (b.y - a.y) * 0.42 * u)
                let v = Int((tt - j0) / 1.8)
                if t > 0.2 && dap[k] != v { dap[k] = v; congRung[n] = tt + 0.28; if v < 2 { sfx.play("off", pan: pan(w.c), vol: 0.8); host?.haptic("rigid") } }
                continue
            }
            let m = chanBoi(k)
            if m < 0 { continue }
            let t = (tt - j0).truncatingRemainder(dividingBy: 2.1), u = t < 0.5 ? CGFloat(sin(.pi * t / 0.5)) : 0
            huc[k] = CGPoint(x: (b.x - a.x) * 0.62 * u, y: (b.y - a.y) * 0.62 * u)
            let v = Int((tt - j0) / 2.1)
            if t > 0.25 && dap[k] != v {
                dap[k] = v
                let x = a.x + (b.x - a.x) * 0.62, y = a.y + (b.y - a.y) * 0.62
                for _ in 0..<(calmV ? 3 : 9) { let q = ngau(0, 6.283); spark(x, y, cos(q) * 1.3, sin(q) * 1.3, ngau(0.25, 0.55), 7) }
                if v < 2 { sfx.play("off", pan: pan(w.c)); host?.haptic("rigid") }
            }
            if t > 0.22 && t < 0.9 && !calmV { huc[m] = CGPoint(x: sin(CGFloat(tt) * 46) * 0.055 * (1 - CGFloat(t - 0.22) / 0.68), y: 0) }
        }
    }

    /** Đàn đang chắn đường (drawJam bản 21/12): quầng cam nhịp dưới đàn chắn và một tia loé, thay cho vòng 12 chấm; mỗi đàn chắn vẽ một lần. */
    private func veJam(_ g: CGContext, _ t: CGFloat) {
        if over || winT >= 0 { return }
        var daVe = Set<Int>()
        for k in S.s.indices {
            let w = S.s[k]
            guard w.wait == 1, w.st == St.MAZE, w.n < 0 else { continue }
            let m = chanBoi(k)
            guard m >= 0, S.s[m].n < 0, daVe.insert(m).inserted else { continue }
            let x = cx(S.s[m].c), y = cy(S.s[m].c), p: CGFloat = calmV ? 0.5 : 0.5 + 0.5 * cos(t * 4.1)
            blit(g, sangH("#ffac66"), x, y + 0.14, 0.56, 0.28 + 0.19 * p, lop: 2)
            glintV(g, x + 0.21, y - 0.24, 0.043 + 0.014 * p, "#ffe1a3")
        }
    }

    /** lampCue của bản 21/12: quầng sáng nhịp trên đèn cần chạm. */
    private func denGoi(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ h: String, _ t: CGFloat) {
        blit(g, sangH(h), x, y, 0.47, calmV ? 0.43 : 0.39 + 0.13 * sin(4 * t), lop: 2)
    }
    /** Đèn cần chạm: nút cổng khi có đàn chờ cổng; các màu còn thiếu của hoa pha khi vừa chạm sai (hoặc màn dạy có đàn đang đậu). */
    private func denNhac() -> [Int] {
        var a = [Int]()
        if over { return a }   // bản 21/12: không còn nháy đèn trên nút khi đàn chờ cổng, và vẫn nháy khi có bàn tay gợi ý
        for i in 0..<L.N where L.flo[i] >= 1 && L.flo[i] <= 3 {
            let inn = S.s.first { $0.st == St.HOLD && $0.c == i }
            if !(inn != nil && led) && truot?.i != i { continue }
            guard let M = Engine.MIX[L.flo[i]] else { continue }
            for c in [M[0], M[1]] where inn?.q != c && S.s.contains(where: { $0.st == St.MAZE && $0.q == c && $0.n < 0 }) {
                for (j, l) in L.lamps.enumerated() where l.c == c && !Engine.lit(S, j) { a.append(j) }
            }
        }
        return a
    }
    /** Vòng chỉ trên đèn cần chạm, vòng trắng quanh đàn vừa "gọi", khoanh cổng đóng mà đàn đang chờ (drawCue + drawTrails của web). */
    private func veNhac(_ g: CGContext, _ t: CGFloat) {
        if winT >= 0 || (hold?.show ?? false) { return }
        // bản 21/12: bỏ vòng nét đứt quanh cổng; vòng lan quanh đèn và đàn thay bằng quầng sáng (lampCue)
        for j in Set(denNhac()) { let b = lampBody(L.lamps[j]); denGoi(g, b.x, b.y, "#FFF1C4", t) }
        if let n = nhin, S.s[n.k].st == St.MAZE { let a = anchor(n.k); blit(g, sangH("#fff2bd"), a.x, a.y, 0.57, 0.58, lop: 2) }
    }

    // ---------- chạm ----------
    private func boardPoint(_ t: UITouch) -> CGPoint { let p = t.location(in: self); return CGPoint(x: (p.x - ox) / cs, y: (p.y - oy) / cs) }

    /** Đèn gần điểm chạm nhất (tính cả thân đèn và ô đèn đứng), trong vòng 0,8 ô. */
    private func hit(_ p: CGPoint) -> Int {
        var best = -1
        var bd: CGFloat = 0.39
        for (j, l) in L.lamps.enumerated() { let b = lampBody(l), d = hypot(p.x - b.x, p.y - b.y); if d < bd { bd = d; best = j } }
        if best >= 0 { return best }
        bd = 0.8
        for (j, l) in L.lamps.enumerated() {
            let b = lampBody(l)
            let d = min(hypot(p.x - b.x, (p.y - b.y) * 0.7), hypot(p.x - cx(l.i), p.y - cy(l.i)))
            if d < bd { bd = d; best = j }
        }
        return best
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard L != nil, bg != nil, let t = touches.first else { return }
        yenT = 0; yenLau = 0; datNhip(false)
        let p = boardPoint(t)
        downLamp = hit(p)
        if downLamp < 0 && !over && winT < 0 && trongNha(p) { chamNha(); hold = nil; return }
        // chạm vào một đàn đang đứng (không trúng thân đèn): các đèn cùng màu sáng lên chỉ chỗ (lampAt của web)
        if !led && !over && winT < 0, !trungDen(p), let k = danTai(p) {
            khop = (S.s[k].q, time); host?.haptic("soft"); sfx.play("go", rate: 1.25, vol: 0.24)
            downLamp = -1; hold = nil; return
        }
        if coDay && downLamp >= 0 && !over && !duocAn() { _ = choCham(downLamp); downLamp = -1; hold = nil; return }
        if downLamp >= 0 && Engine.lost(S) {
            shake[downLamp] = 0.6; sfx.play("off", pan: pan(L.lamps[downLamp].i), vol: 0.6); host?.haptic("mang")
            downLamp = -1; hold = nil; return
        }
        hold = downLamp >= 0 && !over ? Hold(j: downLamp, t0: now()) : nil
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard L != nil, let t = touches.first, var h = hold else { return }
        // giữ đèn rồi trượt ngón tay ra xa: chỉ xem, không bật đèn
        let p = boardPoint(t), b = lampBody(L.lamps[h.j])
        if h.show && hit(p) != h.j && hypot(p.x - b.x, p.y - b.y) > 1.15 { h.out = true; hold = h }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard L != nil, let t = touches.first else { return }
        let h = hold; hold = nil
        let j = hit(boardPoint(t))
        if let h = h, h.out { /* đã xem trước và trượt ra: bỏ */ }
        else if j >= 0 && j == downLamp, let h = h, h.show, !over, !coDay || tuLam, duongXau(j) {
            // đã giữ để xem trước mà đường đâm vào mạng: thả tay là huỷ, đàn không bay
            shake[j] = 0.45; sfx.play("off", pan: pan(L.lamps[j].i), vol: 0.5); host?.haptic("canh")
        } else if j >= 0 && j == downLamp { tap(j) }
        downLamp = -1
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { downLamp = -1; hold = nil }

    // ---------- nền vẽ sẵn ----------
    /** Khoá của một nền: cùng khoá là cùng hình, dùng lại được (chơi lại màn, hoặc nền đã nướng trước). */
    private func khoaNen(_ map: [String], _ li: Int, _ cs: CGFloat, _ ox: CGFloat, _ oy: CGFloat) -> String {
        "\(li)|\(map.joined(separator: "/"))|\(bounds.width)|\(bounds.height)|\(cs)|\(ox)|\(oy)|\(padTop)|\(padBottom)"
    }
    private func requestBake() {
        guard L != nil, bounds.width > 10 else { return }
        let key = khoaNen(banDoHT, li, cs, ox, oy)
        if bg != nil && bgKey == key { return }
        if let s = san, s.khoa == key {
            san = nil; bgKey = key; bg = s.dem; anh?.datNgay(s.ngay); setNeedsDisplay()
            return
        }
        if bg != nil { bg = nil }
        bgKey = ""
        if fadeVao > 0 { fadeVao = 0; datChe() }
        if dangNau[key] != nil { return }
        for (_, c) in dangNau { c.bo = true }   // nền của màn khác đang xếp hàng: bỏ, nhường cho màn đang vào
        nau(key, L, li, cs, ox, oy)
    }
    /** Nướng nền ở luồng nền rồi trả về luồng chính: đúng màn đang chơi thì hiện, không thì cất để lát nữa vào màn đó. */
    private func nau(_ key: String, _ L: Level, _ li: Int, _ cs: CGFloat, _ ox: CGFloat, _ oy: CGFloat) {
        let co = CoBo(); dangNau[key] = co
        let size = bounds.size, tren = padTop, duoi = bounds.height - padBottom
        bakeQ.async { [weak self] in
            guard let self = self else { return }
            let het = { DispatchQueue.main.async { if self.dangNau[key] === co { self.dangNau[key] = nil } } }
            if co.bo { het(); return }
            #if DEBUG
            let t0 = CACurrentMediaTime()
            #endif
            let mau = ChinhMau.man(li)
            let hai = NenDem(kit: self.kit, L: L, li: li, cs: cs, ox: ox, oy: oy, size: size, tren: tren, duoi: duoi).render()
            let img = mau.nuong(hai.dem)
            #if DEBUG
            let t1 = CACurrentMediaTime()
            #endif
            DispatchQueue.main.async {
                if self.L != nil && self.khoaNen(self.banDoHT, self.li, self.cs, self.ox, self.oy) == key {
                    self.bg = img; self.bgKey = key; self.setNeedsDisplay()
                    let c = self.choNen; self.choNen = nil; c?()
                } else if !co.bo { self.san = (key, img, nil) }
            }
            if co.bo { het(); return }
            // bản chưa làm dịu cho lượt ánh sáng: đưa lên GPU sau, nền đêm hiện trước cho vào màn nhanh
            let anhNgay = mau.nuong(hai.ngay)
            let ngay = self.anh.flatMap { $0.taoNgay(anhNgay) }
            #if DEBUG
            NSLog("GlowParade bake màn %d: đêm %.0f ms, ngày %.0f ms", li + 1, (t1 - t0) * 1000, (CACurrentMediaTime() - t1) * 1000)
            #endif
            DispatchQueue.main.async {
                if self.dangNau[key] === co { self.dangNau[key] = nil }
                if self.bgKey == key { self.anh?.datNgay(ngay) } else if self.san?.khoa == key { self.san?.ngay = ngay }
            }
        }
    }
    /** Nướng trước nền của màn i (đang xem thẻ thắng hoặc khu vườn), để lúc bấm vào chơi không phải chờ. */
    func nauTruoc(_ i: Int) {
        guard i >= 0, i < levels.count, bounds.width > 10 else { return }
        let map = progress.td.chot(i).map, L = Engine.parse(map)
        BoTri.dat(L, i)
        let k = tinhKhung(L, i, day: levels[i].tay), key = khoaNen(map, i, k.n, k.ox, k.oy)
        if (bg != nil && bgKey == key) || san?.khoa == key || dangNau[key] != nil { return }
        san = nil
        nau(key, L, i, k.n, k.ox, k.oy)
    }
    /** Gọi f khi nền của màn vừa nạp đã có (có rồi thì gọi ngay). */
    func khiNenXong(_ f: @escaping () -> Void) { if bg != nil { f() } else { choNen = f } }

    // ---------- vẽ ----------
    static func radial(_ c: UIColor, _ size: Int, al: [CGFloat] = [1, 0.8, 0.3, 0.08, 0], loc: [CGFloat] = [0, 0.12, 0.28, 0.55, 1]) -> UIImage {
        let s = CGFloat(size)
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.preferredRange = .standard
        return UIGraphicsImageRenderer(size: CGSize(width: s, height: s), format: f).image { ctx in
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            c.getRed(&r, green: &g, blue: &b, alpha: &a)
            let cols = al.map { UIColor(red: r, green: g, blue: b, alpha: $0).cgColor }
            let gr = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: cols as CFArray, locations: loc)!
            ctx.cgContext.drawRadialGradient(gr, startCenter: CGPoint(x: s / 2, y: s / 2), startRadius: 0, endCenter: CGPoint(x: s / 2, y: s / 2), endRadius: s / 2, options: [])
        }
    }

    /** Ảnh k đã nhuộm (nhân màu), có bộ nhớ đệm. */
    private func tinted(_ k: String, _ m: [CGFloat]) -> UIImage? {
        let key = "\(k)|\(m)"
        if let i = nhuom[key] { return i }
        guard let src = kit.img(k) else { return nil }
        let i = src.multiplied(.mul(m)); nhuom[key] = i; return i
    }

    /** Ảnh src vẽ lại một lần ở đúng cỡ điểm ảnh sẽ hiện (w × h ô ở cỡ ô hiện tại). */
    private static let rong = UIImage()
    private func vuaCo(_ k: String, _ src: UIImage, _ w: CGFloat, _ h: CGFloat) -> UIImage {
        if tatBan & 4 != 0 { return GameView.rong }
        let px = cs * dong.contentScaleFactor
        var ph = max(1, (h * px).rounded())
        if ph > 40 { ph = (ph / 3).rounded() * 3 }   // lượng tử hoá để đàn lớn dần không đẻ ra quá nhiều ảnh
        let pw = max(1, (ph * w / max(0.001, h)).rounded())
        let key = "\(k)|\(Int(pw))x\(Int(ph))"
        if let i = coSan[key] { return i }
        if coSan.count > 500 { coSan.removeAll() }
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = false; f.preferredRange = .standard
        let i = UIGraphicsImageRenderer(size: CGSize(width: pw, height: ph), format: f).image { c in c.cgContext.interpolationQuality = .high; src.draw(in: CGRect(x: 0, y: 0, width: pw, height: ph)) }
        coSan[key] = i; return i
    }
    private func khoa(_ k: String, _ img: UIImage?) -> String { img.map { "\(k)#\(ObjectIdentifier($0).hashValue)" } ?? k }

    /** Bóng mờ hình bầu dục màu đêm (5, 11, 30): đậm ở tâm, trong suốt ở mép; vẽ sẵn một lần. */
    private static let bongToi: UIImage = {
        let s: CGFloat = 64
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.preferredRange = .standard
        return UIGraphicsImageRenderer(size: CGSize(width: s, height: s), format: f).image { ctx in
            let gr = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor(5, 11, 30, 255).cgColor, UIColor(5, 11, 30, 0).cgColor] as CFArray, locations: [0, 1])!
            ctx.cgContext.drawRadialGradient(gr, startCenter: CGPoint(x: s / 2, y: s / 2), startRadius: 0, endCenter: CGPoint(x: s / 2, y: s / 2), endRadius: s / 2, options: [])
        }
    }()

    /** Quầng cộng sáng tâm (x, y) bán kính r ô. lop 0: vẽ ngay trên lớp dong; 1: lớp quầng dưới; 2: lớp quầng trên. */
    private func blit(_ g: CGContext, _ img: UIImage, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ a: CGFloat, lop: Int = 0) {
        if a <= 0.01 { return }
        if lop > 0 {
            let e = (img, CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r), min(1, a))
            if lop == 1 { hangD.append(e) } else { hangT.append(e) }
            return
        }
        if tatBan & 16 != 0 { return }
        img.veO(g, CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r), .plusLighter, min(1, a))
    }

    /** blit khi đang ở hệ toạ độ riêng (gốc ở bậc cửa nhà): đổi về hệ ô trước khi xếp vào lớp quầng. */
    private func blitN(_ g: CGContext, _ img: UIImage, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ a: CGFloat, _ lop: Int) {
        if lop == 0 { blit(g, img, x, y, r, a); return }
        let p = CGPoint(x: x, y: y).applying(diem(g))
        blit(g, img, (p.x - ox) / cs, (p.y - oy) / cs, r, a, lop: lop)
    }

    /** Vẽ ảnh k đứng tại chân (x, y), cao h ô. */
    private func stand(_ k: String, _ x: CGFloat, _ y: CGFloat, _ h: CGFloat, alpha: CGFloat = 1, img: UIImage? = nil) {
        guard let src = img ?? kit.img(k) else { return }
        let w = h * kit.ratio(k), ax = kit.anchorX(k)
        veKhit(khoa(k, img), src, CGRect(x: x - w * ax, y: y - h, width: w, height: h), alpha)
    }

    /** Ảnh đứng yên (đèn, nhà, mạng nhện): dựng đúng số điểm ảnh rồi đặt khít vào lưới điểm ảnh của màn hình, không phải nội suy
     nên vừa nét vừa nhẹ. Đang bị nghiêng, nén giãn rõ thì vẽ thường. */
    private func veKhit(_ k: String, _ src: UIImage, _ r: CGRect, _ a: CGFloat, khit: Bool = true) {
        if a <= 0 { return }
        if tach, tatBan & 4 == 0, let g = UIGraphicsGetCurrentContext() {
            let m = diem(g), thang = khit && abs(m.b) < 0.001 && abs(m.c) < 0.001 && abs(m.a / cs - 1) < 0.004 && abs(m.d / cs - 1) < 0.004
            if let im = anhKhit(k, src, r, cs * Net.sc).cgImage { vat(g, im, r, a, khit: thang) }
            return
        }
        guard khit, tatBan & 4 == 0, let g = UIGraphicsGetCurrentContext() else { vuaCo(k, src, r.width, r.height).veO(nil, r, .normal, a); return }
        let m = g.ctm, z = cs * dong.contentScaleFactor
        guard abs(m.b) < 0.001, abs(m.c) < 0.001, abs(abs(m.a) / z - 1) < 0.004, abs(abs(m.d) / z - 1) < 0.004 else { vuaCo(k, src, r.width, r.height).veO(nil, r, .normal, a); return }
        let im = anhKhit(k, src, r, z), pw = im.size.width, ph = im.size.height
        let d = r.applying(m)
        let o = CGRect(x: d.minX.rounded(), y: d.minY.rounded(), width: pw, height: ph).applying(m.inverted())
        g.saveGState(); g.interpolationQuality = .none
        im.veO(g, o, .normal, a)
        g.restoreGState()
    }

    /** Ảnh k dựng đúng số điểm ảnh của khung r ở mức z điểm ảnh mỗi ô, giữ lại dùng cho các khung sau. */
    private func anhKhit(_ k: String, _ src: UIImage, _ r: CGRect, _ z: CGFloat) -> UIImage {
        let pw = max(1, (r.width * z).rounded()), ph = max(1, (r.height * z).rounded()), key = "=\(k)|\(Int(pw))x\(Int(ph))"
        if let i = coSan[key] { return i }
        if coSan.count > 500 { coSan.removeAll() }
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = false; f.preferredRange = .standard
        let i = UIGraphicsImageRenderer(size: CGSize(width: pw, height: ph), format: f).image { c in c.cgContext.interpolationQuality = .high; src.draw(in: CGRect(x: 0, y: 0, width: pw, height: ph)) }
        coSan[key] = i; return i
    }

    private func imgAt(_ k: String, _ l: CGFloat, _ t: CGFloat, _ w: CGFloat, _ h: CGFloat, alpha: CGFloat = 1, img: UIImage? = nil) {
        guard let src = img ?? kit.img(k) else { return }
        vuaCo(khoa(k, img), src, w, h).veO(nil, CGRect(x: l, y: t, width: w, height: h), .normal, alpha)
    }

    /** Bóng viền quanh phiến đá một chiều: đậm sát mép đá, tan dần ra ngoài (bán kính 0,75 → 1,13 lần nửa cạnh đá). */
    private static let bongDa: UIImage = {
        let s: CGFloat = 128, r = s / 2
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.preferredRange = .standard
        return UIGraphicsImageRenderer(size: CGSize(width: s, height: s), format: f).image { ctx in
            let gr = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor(25, 12, 38, 196), UIColor(25, 12, 38, 107), UIColor(25, 12, 38, 0)].map { $0.cgColor } as CFArray, locations: [0, 0.55, 1])!
            ctx.cgContext.drawRadialGradient(gr, startCenter: CGPoint(x: r, y: r), startRadius: r * 0.75 / 1.13, endCenter: CGPoint(x: r, y: r), endRadius: r, options: [.drawsBeforeStartLocation])
        }
    }()
    private func softOval(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ a: CGFloat) {
        if a <= 0.01 || tatBan & 8 != 0 { return }
        if tach, let im = GameView.bongToi.cgImage { vat(g, im, CGRect(x: x - rx, y: y - ry, width: 2 * rx, height: 2 * ry), a); return }
        GameView.bongToi.veO(nil, CGRect(x: x - rx, y: y - ry, width: 2 * rx, height: 2 * ry), .normal, min(1, a))
    }

    /** Trạng thái của lượt ánh sáng: vết chân đàn, chớp đèn, nhịp hoa, gợn, lực hút cửa nhà (stepFx, nhipHut của web). */
    private func buocSang(_ dt: CGFloat) {
        for j in loe.indices { loe[j] = max(0, loe[j] - dt * 2.4) }
        for (i, v) in sen { sen[i] = v - dt * 0.9 > 0 ? v - dt * 0.9 : nil }
        for i in rip.indices { rip[i].t += dt / rip[i].d }
        rip.removeAll { $0.t >= 1 }
        buocPha(dt)
        if foot.count != S.s.count { foot = S.s.map { _ in [] } }
        for k in S.s.indices {
            let w = S.s[k]; if w.st == St.MERGED || w.st == St.UNBORN { continue }
            let a = anchor(k)
            if w.n >= 0 || w.st == St.EXIT, foot[k].last.map({ hypot(a.x - $0.x, a.y - $0.y) > 0.24 }) ?? true { foot[k].append((a.x, a.y, time)) }
            while let f = foot[k].first, time - f.t > 2.1 { foot[k].removeFirst() }
        }
        // cửa nhà hút mạnh khi có đàn đang về hoặc ở gần cửa
        let fr = CGPoint(x: cx(L.front), y: cy(L.front))
        let gan = S.s.indices.contains { k in
            let w = S.s[k]
            if w.st == St.EXIT { return true }
            if w.st != St.MAZE || w.n < 0 { return false }
            let a = anchor(k); return abs(a.x - fr.x) + abs(a.y - fr.y) < 2.3
        }
        let to: CGFloat = gan ? 1 : chiT > time ? 0.6 : 0.12
        hutM += (to - hutM) * min(1, dt * (to > hutM ? 9 : 3))
        hutP += dt * (0.24 + 1.13 * hutM)
    }

    private static let PC: [(CGFloat, CGFloat, CGFloat)] = LIT.map { c in
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0; c.getRed(&r, green: &g, blue: &b, alpha: &a)
        return (r * 255, g * 255, b * 255)
    } + [(255, 206, 120), (222, 233, 255)]
    private static let S_LIT: [(CGFloat, CGFloat)] = [(0, 0.9), (0.35, 0.55), (0.7, 0.15), (1, 0)]
    private static let S_DAN: [(CGFloat, CGFloat)] = [(0, 1), (0.4, 0.5), (0.75, 0.12), (1, 0)]
    private static let S_HOA: [(CGFloat, CGFloat)] = [(0, 1), (0.5, 0.4), (1, 0)]
    private static let S_CUA: [(CGFloat, CGFloat)] = [(0, 0.95), (0.3, 0.55), (0.65, 0.16), (1, 0)]

    /** Các nguồn sáng của bàn chơi trong lượt ánh sáng (lightPass của web), g ở hệ ô của mê cung. */
    private func veAnh(_ g: CGContext, _ t: CGFloat) {
        guard let a = anh, L != nil else { return }
        let soft: CGFloat = 0.5
        let win: CGFloat = winT >= GameView.WIN_DOOR ? winB : -1
        let wf: CGFloat = 1 - 0.72 * min(1, max(0, win * 1.2))
        // vết sáng chân đàn và quầng quanh đàn
        for k in S.s.indices where k < foot.count {
            let w = S.s[k], dp = muaCu(k); if (w.st == St.MERGED && dp == nil) || w.st == St.UNBORN { continue }
            var c = GameView.PC[w.q]
            for f in foot[k] {
                let q = CGFloat((time - f.t) / 0.225); if q < 0 || q > 1 { continue }
                a.toa(g, f.x, f.y + 0.04, 0.62, c, GameView.S_LIT, 0.21 * pow(1 - q, 1.5))
            }
            if w.st == St.HOME && win < 0 { continue }
            let d = dp != nil ? dau[safe: k] : dau[safe: lead(k)] ?? dau[safe: k]
            guard let d = d, d.y >= -1.5 else { continue }
            var al = (w.st == St.STUCK ? 0.5 : 0.39) * (0.95 + 0.05 * sin(t * 5 + CGFloat(k) * 2))
            if let dp = dp {   // bện: hai màu cũ nhấp nháy, ngả dần về màu mới
                let u = dp.o.t / XOAY, h = 0.5 + 0.5 * sin(dp.o.t * 9), A = GameView.PC[dp.o.a], B = GameView.PC[dp.o.b], Q = GameView.PC[S.s[lead(k)].q]
                let m0 = (A.0 + (B.0 - A.0) * h, A.1 + (B.1 - A.1) * h, A.2 + (B.2 - A.2) * h), v = u * u
                c = (m0.0 + (Q.0 - m0.0) * v, m0.1 + (Q.1 - m0.1) * v, m0.2 + (Q.2 - m0.2) * v)
                al = (0.34 + 0.3 * u * u * u) * (0.95 + 0.05 * sin(t * 5 + CGFloat(k) * 2))
            }
            a.toa(g, d.x, d.y, 1.2, c, GameView.S_DAN, al)
        }
        // hoa: quầng xanh trăng, có đàn đậu thì theo màu đàn, vừa có việc thì loé to
        if win < 0.4 {
            for i in 0..<L.N where L.flo[i] != 0 {
                let m = S.s.first { $0.st == St.HOLD && $0.c == i }, b = sen[i] ?? 0
                let al = (m != nil ? 0.5 : 0.34) * (0.85 + 0.15 * sin(t * 1.9 + CGFloat(i))) + b * 0.5
                a.toa(g, cx(i), cy(i), 1.7 + b * 0.9, m.map { GameView.PC[$0.q] } ?? (190, 205, 255), GameView.S_HOA, min(1, al))
            }
        }
        // bản 22/12: đèn không hắt vũng màu xuống đất nữa, ánh sáng nằm gọn quanh kính và trụ đèn (veDen)
        // cửa nhà hắt sáng vàng ra lối vào
        let homeN = CGFloat(S.s.filter { $0.st == St.HOME }.count), sangNha: CGFloat = winT >= 0 ? 1 : min(1, max(0, (hutM - 0.12) / 0.45))
        let sg = (0.30 + 0.12 * min(1, homeN / CGFloat(max(1, L.swarms.count))) + 0.36 * sangNha + exitFlash * 0.17) * wf
        a.toa(g, cx(L.front), doorY() - 0.1, 2.5, (255, 190, 104), GameView.S_CUA, sg)
        // gợn sáng
        for r in rip {
            let e = 1 - pow(1 - r.t, 2.3), rr = 0.2 + e * r.R, o = rr + 0.35, al = r.a * pow(1 - r.t, 1.15), r0 = max(0, rr - 1.15)
            a.toa(g, r.x, r.y, o, GameView.PC[min(r.c, GameView.PC.count - 1)], [(0, 0), (0.55, 0.35), (0.80, 1), (1, 0)], al, r0: r0)
        }
        // thắng: vành nắng ấm lan ra từ nhà
        if win > 0 {
            let rr = 0.3 + win * 9, o = rr + 0.9, k = max(0, 1 - win / 2.6)
            g.saveGState(); g.setAlpha(soft)
            a.toaMau(g, home.x, home.y, o, [(0, (255, 216, 158, 0.62)), (max(0, (rr - 1.8) / o), (255, 216, 158, 0.62)), (rr / o, (255, 228, 182, 0.62 + 0.30 * k)), (1, (255, 200, 120, 0))])
            g.restoreGState()
        }
    }

    /** Phần nhân của bước chỉnh màu (ChinhMau, mỗi chủ đề một bộ như bản Android) kèm tối dần ra rìa; nang: nắng lúc thắng (0..1). */
    private func datChinh(_ nang: CGFloat) {
        let mau = ChinhMau.man(li)
        if abs(nang - chinhNang) < 0.004 && mau == chinhBo { return }
        chinhNang = nang; chinhBo = mau
        let nhan = mau.k, toi = 1 - 0.18 * nang, vi = mau.vi * (1 - 0.5 * nang), vc = mau.vc
        var cols: [CGColor] = [], locs: [NSNumber] = []
        for i in 0...12 {
            let p = CGFloat(i) / 12, x = min(1, max(0, (0.95 * p * p - 0.18) / (0.75 - 0.18))), w = x * x * (3 - 2 * x)
            let k = (0..<3).map { min(1, toi * nhan[$0] * (1 - vi * w + vi * w * vc[$0])) }
            cols.append(UIColor(red: k[0], green: k[1], blue: k[2], alpha: 1).cgColor); locs.append(NSNumber(value: Double(p)))
        }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        chinhL.colors = cols; chinhL.locations = locs
        CATransaction.commit()
    }

    /** Cột ánh trăng và sương trôi (hệ điểm màn hình). Bàn chơi dịu 0,5 nên chỉ 2 trong 4 cột. */
    private func khongKhi(_ t: CGFloat) {
        let vw = bounds.width, vh = bounds.height
        guard vw > 10 else { return }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        for (i, l) in cotL.enumerated() {
            let fi = CGFloat(i), s = sin(t * 0.23 + fi * 1.9)
            l.bounds = CGRect(x: 0, y: 0, width: vw * (0.15 + 0.06 * CGFloat(i % 3)), height: vh * (0.72 + 0.12 * CGFloat(i % 2)))
            l.position = CGPoint(x: vw * (0.22 + 0.27 * fi) + s * 9, y: -vh * 0.06)
            l.setAffineTransform(CGAffineTransform(rotationAngle: 0.40))
            l.opacity = Float(0.085 + 0.040 * sin(t * 0.5 + fi * 2.3))
        }
        for (i, l) in suongL.enumerated() {
            let fi = CGFloat(i), s = vw * (1 + 0.2 * fi)
            let u = (fi * 0.37 + t * 0.008 * (i % 2 == 1 ? 1 : -1)).truncatingRemainder(dividingBy: 1.4)
            let x = (u + 1.4).truncatingRemainder(dividingBy: 1.4) * vw - vw * 0.2, y = vh * (0.2 + 0.3 * fi) + sin(t * 0.13 + fi * 2) * 20
            l.frame = CGRect(x: x - s / 2, y: y - s * 0.28, width: s, height: s * 0.56)
        }
        CATransaction.commit()
    }

    /** fxBeam của web: dải xanh trăng mờ hai bên, nhạt dần xuống dưới. */
    private static let cotAnh: UIImage = {
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.preferredRange = .standard
        return UIGraphicsImageRenderer(size: CGSize(width: 96, height: 256), format: f).image { ctx in
            let g = ctx.cgContext, sp = CGColorSpaceCreateDeviceRGB()
            let a = CGGradient(colorsSpace: sp, colors: [0, 0.55, 1, 0.5, 0].map { UIColor(165, 195, 255).withAlphaComponent($0).cgColor } as CFArray, locations: [0, 0.3, 0.5, 0.68, 1])!
            g.drawLinearGradient(a, start: .zero, end: CGPoint(x: 96, y: 0), options: [])
            g.setBlendMode(.destinationIn)
            let b = CGGradient(colorsSpace: sp, colors: [1, 0.45, 0].map { UIColor(white: 0, alpha: $0).cgColor } as CFArray, locations: [0, 0.55, 1])!
            g.drawLinearGradient(b, start: .zero, end: CGPoint(x: 0, y: 256), options: [])
        }
    }()
    /** mist của web: quầng xanh nhạt lớn. */
    private static let suongAnh: UIImage = {
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.preferredRange = .standard
        return UIGraphicsImageRenderer(size: CGSize(width: 256, height: 256), format: f).image { ctx in
            let gr = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [0.5, 0.18, 0].map { UIColor(150, 175, 235).withAlphaComponent($0).cgColor } as CFArray, locations: [0, 0.5, 1])!
            ctx.cgContext.drawRadialGradient(gr, startCenter: CGPoint(x: 128, y: 128), startRadius: 0, endCenter: CGPoint(x: 128, y: 128), endRadius: 128, options: [])
        }
    }()

    private static let HK: [(x: CGFloat, y: CGFloat, s: CGFloat, p: CGFloat)] = (0..<44).map { i in
        let f = CGFloat(i)
        return ((f * 0.6180 + 0.13).truncatingRemainder(dividingBy: 1), (f * 0.3819 + 0.29).truncatingRemainder(dividingBy: 1), 0.6 + CGFloat((i * 37) % 19) / 19 * 0.8, f * 1.93)
    }
    private static let BUI: [(x: CGFloat, y: CGFloat, s: CGFloat, p: CGFloat)] = (0..<16).map { i in
        let f = CGFloat(i)
        return ((f * 0.618).truncatingRemainder(dividingBy: 1), (f * 0.377).truncatingRemainder(dividingBy: 1), 0.5 + CGFloat(i * 7 % 5) / 5, f * 1.7)
    }

    /** Hạt bay trong không khí theo thế giới (veKhi của web), hệ điểm màn hình: tuyết, bọt, cánh hoa, rơm, bào tử, gió, sao;
     *  thế giới không có hạt riêng ("bui") thì là bụi sáng trôi lên. */
    private func veKhi(_ g: CGContext, _ t: CGFloat) {
        let k = Theme.WORLDS[Theme.so(li) % Theme.WORLDS.count].khi, W = bounds.width, H = bounds.height
        func le(_ v: CGFloat) -> CGFloat { let r = v.truncatingRemainder(dividingBy: 1); return r < 0 ? r + 1 : r }
        func tron(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) { g.fillEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r)) }
        g.saveGState(); defer { g.restoreGState() }
        switch k {
        case "bui":
            g.setBlendMode(.plusLighter); g.setFillColor(UIColor(220, 230, 255).cgColor)
            for i in stride(from: 0, to: GameView.BUI.count, by: 2) {
                let d = GameView.BUI[i], a = max(0, 0.34 * sin(t * 0.8 * d.s + d.p)); if a < 0.01 { continue }
                let x = (d.x * W + sin(t * 0.22 * d.s + d.p) * 26 + W).truncatingRemainder(dividingBy: W), y = le(d.y - t * 0.012 * d.s) * H
                g.setAlpha(a); tron(x, y, 1.1 * d.s)
            }
        case "tuyet":
            g.setAlpha(0.62); g.setFillColor(UIColor(244, 248, 255).cgColor)
            for d in GameView.HK { tron(le(d.x + sin(t * 0.35 * d.s + d.p) * 0.03 + t * 0.006) * W, le(d.y + t * 0.045 * d.s) * H, 1.5 * d.s) }
        case "bot":
            let bs: CGFloat = li >= 19 ? 0.8 : 1   // boardBubbleScale bản 21/12: bọt nhỏ đi 20% từ màn 20
            g.setLineWidth(1.1 * bs)
            for d in GameView.HK.prefix(20) {
                let y = le(d.y - t * 0.035 * d.s) * H, x = le(d.x + sin(t * 0.9 * d.s + d.p) * 0.012) * W, r = (2.6 * d.s + 1) * bs
                g.setAlpha(0.55); g.setStrokeColor(UIColor(214, 242, 255).cgColor); g.strokeEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
                g.setAlpha(0.7); g.setFillColor(UIColor.white.cgColor); tron(x - r * 0.35, y - r * 0.35, r * 0.22)
            }
        case "canh", "rom":
            let canh = k == "canh", mau = [UIColor(244, 169, 196), UIColor(247, 217, 138), UIColor(243, 237, 228)]
            g.setAlpha(0.62)
            for (i, d) in GameView.HK.prefix(canh ? 16 : 18).enumerated() {
                let x = le(d.x + t * 0.018 * d.s + sin(t * 0.6 + d.p) * 0.02) * W, y = le(d.y + t * (canh ? 0.026 : 0.008) * d.s) * H
                g.saveGState(); g.translateBy(x: x, y: y); g.rotate(by: d.p + t * 0.7 * d.s)
                if canh {
                    g.setFillColor(mau[i % 3].cgColor); g.scaleBy(x: 1, y: 0.35 + 0.65 * abs(sin(t * 1.1 * d.s + d.p)))
                    g.fillEllipse(in: CGRect(x: -4.2 * d.s, y: -2.5 * d.s, width: 8.4 * d.s, height: 5 * d.s))
                } else { g.setFillColor(UIColor(242, 208, 132).cgColor); g.fill(CGRect(x: -3.4 * d.s, y: -0.6, width: 6.8 * d.s, height: 1.2)) }
                g.restoreGState()
            }
        case "baotu":
            for d in GameView.HK.prefix(24) {
                let x = le(d.x + sin(t * 0.3 * d.s + d.p) * 0.03) * W, y = le(d.y - t * 0.014 * d.s) * H, r = 4.5 * d.s
                chamTrang.draw(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r), blendMode: .plusLighter, alpha: max(0, 0.30 + 0.28 * sin(t * 1.1 * d.s + d.p)))
            }
        case "gio":
            let gr = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [0, 0.42, 0].map { UIColor(255, 226, 178).withAlphaComponent($0).cgColor } as CFArray, locations: [0, 0.5, 1])!
            for d in GameView.HK.prefix(14) {
                let u = le(d.x + t * 0.085 * d.s), x = u * (W + 120) - 60, y = d.y * H + sin(u * 7 + d.p) * 7, w = 26 * d.s
                g.saveGState(); g.setAlpha(sin(u * .pi)); g.clip(to: CGRect(x: x - w, y: y, width: 2 * w, height: 1.2))
                g.drawLinearGradient(gr, start: CGPoint(x: x - w, y: y), end: CGPoint(x: x + w, y: y), options: [])
                g.restoreGState()
            }
        case "sao":
            for d in GameView.HK {
                let a = pow(0.5 + 0.5 * sin(t * 1.2 * d.s + d.p), 6); if a < 0.04 { continue }
                let r = 5.5 * d.s
                loeTrang.draw(in: CGRect(x: d.x * W - r, y: d.y * H - r, width: 2 * r, height: 2 * r), blendMode: .plusLighter, alpha: 0.7 * a)
            }
        default: break
        }
    }

    /** Vẽ một khung lên lớp dong (nền đã nằm ở nenL bên dưới). */
    private func veKhung(_ g: CGContext) {
        guard L != nil, bounds.width > 10 else { return }
        if bg == nil { requestBake() }
        hangD.removeAll(keepingCapacity: true); hangT.removeAll(keepingCapacity: true)
        hangV.removeAll(keepingCapacity: true); truoc.removeAll(keepingCapacity: true); tach = false; gocV = g.ctm
        defer { xepVat() }
        if tatBan & 1 != 0 { return }
        g.interpolationQuality = .low   // ảnh đã vẽ sẵn đúng cỡ, phóng gần 1:1 nên lọc nhẹ là đủ
        // Giảm chuyển động (calm của web): mọi nhịp lặp trang trí dùng một thời điểm cố định nên đứng yên;
        // chuyển động của lối chơi (đàn bay, đèn bật, nhà hút) vẫn chạy theo time trong update.
        let t: CGFloat = calmV ? GameView.T_CALM : CGFloat(time)
        g.saveGState(); g.translateBy(x: ox, y: oy); g.scaleBy(x: cs, y: cs)

        drawTiles(g, t)
        if winT >= GameView.WIN_DOOR { veBong(g, t) }
        drawWebs(g, t)
        for i in 0..<L.N where L.flo[i] >= 1 && L.flo[i] <= 3 { drawLotus(g, i, t) }

        // nhà ở cửa ra: quầng ấm, khói, nén giãn, cổng xoáy (drawGate + drawHouse của web)
        veNhaCua(g, t)

        // đèn lồng
        for (j, l) in L.lamps.enumerated() { veDen(g, l, j, t) }
        for (j, l) in L.lamps.enumerated() where l.han > 0 { dongHoCat(g, l, j, Engine.hong(L, S, j), t) }

        vePha(g)
        veLuongCua(g, t)
        veCau(g)
        drawSwarms(g, t)
        veHut(g, t)
        veDenNha(g)
        veJam(g, t)
        drawHat(g)
        drawPreview(g)
        veNhac(g, t)
        veSoiCC(g)
        drawCue(g, t)
        g.restoreGState()
        veKhi(g, t)

        // hết đốm: sân tối dần (vào màn mờ từ tối ra: cheL)
        if toi > 0 { UIColor(hex: "#070B1C").withAlphaComponent(0.62 * toi).setFill(); g.fill(bounds) }
    }

    /** veDen bản 22/12: bóng chân, quầng màu, đốm lửa lượn quanh đèn đang bật, đèn tắt rồi đèn sáng phủ lên, ánh sáng đổ dọc trụ, tia lấp lánh ở đèn chưa đụng tới. */
    private func veDen(_ g: CGContext, _ l: Lamp, _ j: Int, _ t: CGFloat) {
        let f = lampFoot(l), bd = lampBody(l), H = BoTri.cao(l, li), ma = COL[l.c], dead = Engine.hong(L, S, j)
        let lit = max(lampLight[safe: j] ?? 0, winT >= 0 ? glow[j] : 0), gl = glow[j]
        let tuPress = time - (pressAt[safe: j] ?? -99), pu = tuPress / 0.34
        let hit: CGFloat = calmV || pu < 0 || pu >= 1 ? 0 : sin(.pi * CGFloat(pu))
        let tho: CGFloat = calmV ? 0.46 : 0.5 + 0.5 * cos(t * (2 * .pi / 2.55) + CGFloat(j) * 2.39996)   // glassPulse8
        let giu = hold.map { $0.j == j && !$0.out && Engine.can(L, S, j) } ?? false
        // chạm vào đàn: đèn cùng màu sáng lên rồi tắt trong 0,76 s (fx.match của web); đang giữ đèn cũng sáng
        let tuoi = khop.map { $0.c == l.c ? time - $0.at : 10 } ?? 10
        let noi: CGFloat = tuoi < 0.76 && !dead ? (calmV ? 0.7 : sin(.pi * CGFloat(tuoi / 0.76))) : giu ? 0.64 : 0
        let nay: CGFloat = calmV ? 0 : giu ? -0.067 * ease(CGFloat(now() - hold!.t0) / 0.076) : min(l.han > 0 || (!led && !dead && unmixed(l.c)) ? 0.025 : 0.075, lampSp[safe: j]?.x ?? 0)   // đèn có nhãn trên đầu nảy nhẹ hơn

        chonTach(g, CGRect(x: f.x - 0.36, y: f.y - H + 0.02, width: 0.72, height: H))
        let bw = H / 1.34
        softOval(g, f.x - 0.085 * bw, f.y - 0.02, 0.52 * bw, 0.146 * bw, 0.49 - 0.27 * lit)
        softOval(g, f.x, f.y - 0.049 * bw, 0.33 * bw, 0.113 * bw, 0.82 - 0.14 * lit)
        if lit > 0.01 && !dead, let q = kit.img("dq\(ma)") {
            let r = H * (0.89 + 0.095 * tho + 0.105 * hit), a = min(1, lit * (0.49 + 0.51 * gl))
            blit(g, q, bd.x, bd.y, r, a * (0.86 + 0.14 * tho), lop: 1)
            blit(g, q, bd.x, bd.y, r * 0.76, a * (0.33 + 0.13 * tho), lop: 1)
            blit(g, sangs[l.c], bd.x, bd.y, H * 0.52, lit * (calmV ? 1 : 0.91 + 0.19 * tho) * (0.32 + 0.25 * gl), lop: 1)
        }
        if noi > 0.01 { blit(g, sangs[l.c], bd.x, bd.y, 0.79, noi * 0.6, lop: 1) }
        if goi > 0.01 && !dead && !over && winT < 0 && Engine.can(L, S, j) { blit(g, dots[l.c], bd.x, bd.y, 1.05, (1 - gl) * 0.55 * goi, lop: 1) }   // chạm nhà: đèn bấm được loé lên gọi
        if !dead && winT < 0 { blit(g, sangs[l.c], bd.x, bd.y, 0.56 + 0.11 * tho, (0.04 + 0.131 * tho) * (1 - lit), lop: 1) }

        let quay: CGFloat = !calmV && !dead && winT < 0 && Engine.lit(S, j) ? gl : 0
        g.saveGState()
        g.translateBy(x: f.x, y: f.y)
        if !calmV && shake[j] > 0 { g.rotate(by: sin(shake[j] * 51) * shake[j] * (l.nen ? 0.045 : 0.55)) }
        g.scaleBy(x: 1 - nay * 0.49, y: 1 + nay)
        if quay > 0 { domQuay(g, l.c, H, CGFloat(tuPress), quay, truoc: false) }
        // vườn 1 dùng đèn tắt gốc; bốn vườn sau nền sẫm hơn nên dùng bản kính sáng lên (idleLamp8)
        let k0 = "den\(ma)0", k1 = "den\(ma)1", am: CGFloat = dead ? 0 : (0.018 + 0.08 * tho) * (1 - lit)
        if dead { stand(k0, 0, 0, H, img: tinted(k0, [0.46, 0.48, 0.65])) }
        else if Theme.so(li) == 0 { stand(k0, 0, 0, H, img: tinted(k0, [0.97, 0.97, 1])) } else { stand("den\(ma)2", 0, 0, H) }
        let phu = min(1, min(lit * (dead ? 1.21 : 1.39), 0.994 + 0.006 * tho + 0.08 * hit) + noi * 0.36 + am)
        if phu > 0.01 { stand(k1, 0, 0, H, alpha: phu) }
        if !dead {
            let a = min(1, (0.90 * lit + 0.18 * gl) * (0.98 + 0.05 * tho + 0.08 * hit))
            if a > 0.012 { stand("dc\(ma)", 0, 0, H, alpha: a) }
        }
        tach = false
        if quay > 0 { domQuay(g, l.c, H, CGFloat(tuPress), quay, truoc: true) }
        g.restoreGState()
        if !calmV && tuPress >= 0 && tuPress < 0.56 { vongCham(g, bd.x, bd.y, CGFloat(tuPress) / 0.56) }
        if winT < 0 && !dead && lit < 0.01 && !Engine.lit(S, j) { saoKinh(g, l.c, bd.x, bd.y, H, j) }
        // đèn màu pha chưa có đàn thì hiện công thức hai màu trên đỉnh đèn
        if !dead && unmixed(l.c), let q = choCT[j], let m = (1...3).first(where: { Engine.MIX[$0]![2] == l.c }) {
            congThuc(g, q.x, q.y, q.h, Engine.MIX[m]![0], Engine.MIX[m]![1])
        }
        if l.nen { cayNen(g, l, j, dead, t) }
    }
    /** lanternOrbit8: đốm lửa lượn một vòng nghiêng quanh đèn đang bật, kéo theo vệt ngắn. Nửa sau vẽ trước thân đèn; đèn tách lớp nằm dưới
        dong nên đoạn khuất sau thân thì bỏ. g đang ở gốc chân đèn. */
    private func domQuay(_ g: CGContext, _ c: Int, _ H: CGFloat, _ age: CGFloat, _ manh: CGFloat, truoc: Bool) {
        if age < 0 || manh < 0.025 { return }
        let u = min(1, age / 0.72), rush = (1 - u) * (1 - u), th = 2 * .pi * (age / 2.5 + 0.712 * (1 - rush)) - 0.74
        let R = 0.379 + 0.064 * sin(.pi * u), S: CGFloat = 0.26, dy = GameView.TAM_KINH[c] / 252 - 1
        let al = min(1, manh) * (0.76 + 0.24 * (1 - u)) * (truoc ? 1 : 0.82), quet = 0.96 + 1.12 * rush + 0.36 * (1 - u)
        let mo = GameView.KINH[c], sang = UIColor(red: mo.0 + (1 - mo.0) * 0.38, green: mo.1 + (249 / 255 - mo.1) * 0.38, blue: mo.2 + (221 / 255 - mo.2) * 0.38, alpha: 1).cgColor
        let mau = UIColor(red: mo.0, green: mo.1, blue: mo.2, alpha: 0.55).cgColor
        g.saveGState(); g.translateBy(x: 0, y: H * dy); g.scaleBy(x: H, y: H); g.rotate(by: -0.39); g.setBlendMode(.plusLighter); g.setLineCap(.round)
        func khuat(_ x: CGFloat) -> CGFloat { truoc ? 1 : max(0, min(1, (abs(x) - 0.22) / 0.10)) }
        for i in 0..<12 {
            let k = (CGFloat(i) + 0.5) / 12, a = th - (1 - k) * quet
            if (sin(a) >= 0) != truoc { continue }
            let da = quet / 24, x = cos(a) * R, h = khuat(x)
            if h <= 0.01 { continue }
            let p = CGMutablePath(); p.move(to: CGPoint(x: cos(a - da) * R, y: sin(a - da) * S)); p.addLine(to: CGPoint(x: cos(a + da) * R, y: sin(a + da) * S))
            g.addPath(p); g.setAlpha(al * k * k * 0.64 * h); g.setStrokeColor(mau); g.setLineWidth(0.052 * k); g.strokePath()
            g.addPath(p); g.setAlpha(al * k * h); g.setStrokeColor(sang); g.setLineWidth(0.021 * k); g.strokePath()
        }
        if (sin(th) >= 0) == truoc {
            let x = R * cos(th), y = S * sin(th), r = 0.041 + 0.012 * (1 - u), h = khuat(x)
            blit(g, sangs[c], x, y, r * 3.6, 0.88 * al * h); blit(g, sangs[c], x, y, r * 2.2, 0.72 * al * h)
            g.setAlpha(al * h); g.setFillColor(DuongTG.hx("#fffbe3")); g.fillEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
        }
        g.restoreGState()
    }
    /** Màu kính, độ cao tâm kính và ba chỗ loé trên mỗi kiểu đèn (ảnh cao 252). */
    static let KINH: [(CGFloat, CGFloat, CGFloat)] = [(255, 31, 31), (0, 231, 96), (14, 135, 255), (255, 191, 8), (255, 107, 4), (180, 56, 255)].map { ($0.0 / 255, $0.1 / 255, $0.2 / 255) }
    static let TAM_KINH: [CGFloat] = [134, 129, 130, 128, 140, 135]
    static let LOE: [[(CGFloat, CGFloat)]] = [[(-36, 105), (38, 144), (0, 157)], [(-18, 115), (18, 98), (9, 150)], [(-39, 111), (36, 148), (29, 104)],
                                                      [(-36, 117), (32, 151), (7, 100)], [(-30, 116), (29, 134), (-14, 160)], [(-36, 102), (36, 119), (-9, 159)]]
    static let SAO_KINH = CaiDat.duong("M0 -1.24C.10 -.34 .16 -.12 .94 0C.16 .12 .10 .34 0 1.24C-.10 .34 -.16 .12 -.94 0C-.16 -.12 -.10 -.34 0 -1.24Z")
    /** glassStar8: ánh loé lướt trên mặt kính của đèn chưa đụng tới, mỗi lần một chỗ, có quãng nghỉ. */
    private func saoKinh(_ g: CGContext, _ c: Int, _ x: CGFloat, _ y: CGFloat, _ H: CGFloat, _ j: Int) {
        let vong = calmV ? 0 : CGFloat(time) / 1.68 + CGFloat(j) * 1.618034 + CGFloat(c) * 0.147, n = floor(vong), v = calmV ? 0.5 : (vong - n) / 0.53
        if v >= 1 { return }
        let sp = calmV ? 0.42 : pow(sin(.pi * v), 2), (dx, dy) = GameView.LOE[c][Int(n) % 3], troi = (v - 0.5) * 14
        let co = H * (0.049 + 0.070 * sp) * (c == 2 ? 0.78 : 1)
        g.saveGState(); g.translateBy(x: x + H * (dx + troi) / 252, y: y + H * (dy - 126 - troi * 0.56) / 252)
        blit(g, sangH("#fff4d0"), 0, 0, co * 1.78, 0.54 * sp)
        g.setAlpha(sp); g.rotate(by: -0.17 + 0.25 * v); g.scaleBy(x: co, y: co)
        g.setFillColor(DuongTG.hx("#fffef0")); g.addPath(GameView.SAO_KINH); g.fillPath()
        g.restoreGState()
    }

    /** Màu c chưa có đàn nào, chỉ có khi pha ở hoa. */
    private func unmixed(_ c: Int) -> Bool {
        !S.s.contains { $0.st < 2 && $0.q == c } && (1...3).contains { f in Engine.MIX[f]![2] == c && L.flo.contains(f) }
    }

    /** CongThuc.ve của bản Android (anh Khải chốt 19/12): viên dẹt kính tối viền hổ phách, tâm (x, y), nửa cao h (BoTri.congThuc chọn chỗ);
        hai hình màu gốc gần như màu sáng gốc, dấu cộng ở giữa. Cao 21–25 pt, rộng gấp đôi cao, không quá .24 ô nửa cao.
        Màn dạy cũng dùng viên này như bản Android (bản HTML 21/12 vẽ huy hiệu tròn riêng cho màn dạy, anh Khải bỏ 22/12). */
    private func congThuc(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ h: CGFloat, _ a: Int, _ b: Int) {
        let w = 2 * h
        g.saveGState()
        g.translateBy(x: x, y: y)
        func vien(_ t: CGFloat, _ d: CGFloat) -> CGPath { CGPath(roundedRect: CGRect(x: -w, y: t, width: 2 * w, height: d - t), cornerWidth: h, cornerHeight: h, transform: nil) }
        g.addPath(vien(-h + 0.14 * h, h + 0.14 * h)); g.setFillColor(UIColor(42, 16, 8, 150).cgColor); g.fillPath()
        g.saveGState(); g.addPath(vien(-h, h)); g.clip()
        let nen = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor(34, 26, 51, 242).cgColor, UIColor(60, 36, 49, 245).cgColor] as CFArray, locations: [0, 1])!
        g.drawLinearGradient(nen, start: CGPoint(x: 0, y: -h), end: CGPoint(x: 0, y: h), options: [])
        g.restoreGState()
        g.setLineCap(.butt); g.setStrokeColor(UIColor(white: 1, alpha: 0.18).cgColor); g.setLineWidth(0.09 * h)
        g.move(to: CGPoint(x: -w + h, y: -h + 0.23 * h)); g.addLine(to: CGPoint(x: w - h, y: -h + 0.23 * h)); g.strokePath()
        g.saveGState(); g.addPath(vien(-h, h)); g.setLineWidth(0.17 * h); g.replacePathWithStrokedPath(); g.clip()
        let ho = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: ["#ffefb5", "#d88a36", "#854222", "#eda84d"].map { DuongTG.hx($0) } as CFArray, locations: [0, 0.38, 0.74, 1])!
        g.drawLinearGradient(ho, start: CGPoint(x: 0, y: -h - 0.1 * h), end: CGPoint(x: 0, y: h + 0.1 * h), options: [])
        g.restoreGState()
        for (c, X) in [(a, -1.035 * h), (b, 1.035 * h)] {
            let sc = 0.58 * h
            blit(g, dots[c], X, 0, sc * 2.2, 0.51)
            let lt = LIT[c].rgbArray0, nh: [CGFloat] = (0..<3).map { lt[$0] + ([255, 250, 232][$0] / 255 - lt[$0]) * 0.08 }
            g.saveGState(); g.translateBy(x: X, y: 0); g.scaleBy(x: sc, y: sc); g.setLineJoin(.round)
            g.addPath(GameView.HINH[c]); g.setLineWidth(0.46); g.setStrokeColor(UIColor(14, 18, 44, 200).cgColor); g.strokePath()
            g.addPath(GameView.HINH[c]); g.setFillColor(UIColor(red: nh[0], green: nh[1], blue: nh[2], alpha: 1).cgColor); g.fillPath()
            g.restoreGState()
        }
        let tay = 0.245 * h
        g.setStrokeColor(DuongTG.hx("#fff3ce")); g.setLineWidth(0.19 * h)
        g.move(to: CGPoint(x: -tay, y: 0)); g.addLine(to: CGPoint(x: tay, y: 0)); g.move(to: CGPoint(x: 0, y: -tay)); g.addLine(to: CGPoint(x: 0, y: tay)); g.strokePath()
        g.restoreGState()
    }

    /** Cây nến cạnh đèn nến; đèn đã dùng thì nến tắt, còn chấm bấc cháy. */
    private func cayNen(_ g: CGContext, _ l: Lamp, _ j: Int, _ hong: Bool, _ t: CGFloat) {
        guard let n = l.cho else { return }
        let sc = CGFloat(ChoNen.CO), x: CGFloat = 0, y: CGFloat = 0
        g.saveGState(); defer { g.restoreGState() }
        g.translateBy(x: n.a, y: n.b + 0.30 * sc); g.scaleBy(x: CGFloat(n.dir) * sc, y: sc * (shake[j] > 0 && hong && !calmV ? 1 + 0.08 * sin(shake[j] * 9) : 1)); g.translateBy(x: -0.005, y: -0.04)
        imgAt("nen", x - 0.26, y - 0.56, 0.53, 0.60, img: tinted("nen", hong ? [0.36, 0.38, 0.52] : [0.96, 0.95, 1]))
        if !hong { blit(g, dots[4], x, y - 0.48, 0.36, 0.5 * (calmV ? 0.8 : 0.75 + 0.25 * sin(t * 9 + CGFloat(j)) * sin(t * 5.3))) }
        else if glow[j] > 0.05 { blit(g, dots[4], x, y - 0.48, 0.30, 0.4 * glow[j]) }
        else { g.setFillColor(UIColor(hex: "#4A4F72").withAlphaComponent(0.9).cgColor); g.fillEllipse(in: CGRect(x: x - 0.055, y: y - 0.545, width: 0.11, height: 0.15)) }
    }
    /** drawTimer8: viên đồng hồ cát và số lượt còn lại trên đỉnh đèn hẹn giờ; còn 1 lượt nhấp nháy đỏ, hết thì xám. */
    private func dongHoCat(_ g: CGContext, _ l: Lamp, _ j: Int, _ het: Bool, _ t: CGFloat) {
        let r = BoTri.dongHo(l, li, cs), con = max(0, Engine.conGio(L, S, j)), gap = con == 1 && !het
        let nhip = gap && !calmV ? 0.5 + 0.5 * sin(CGFloat(time) * 7) : 0, lat = CGFloat((time - latAt) / 0.5)
        let quay = lat > 0 && lat < 1 && !calmV && !het ? ease(lat) * .pi : 0
        g.saveGState()
        g.translateBy(x: r.midX, y: r.midY); g.scaleBy(x: r.width / 100, y: r.width / 100)
        let nua = 50 * r.height / r.width   // nửa cao của viên (rộng 100)
        func vien(_ e: CGFloat, _ dy: CGFloat, _ cs: [CGColor]) {
            g.saveGState()
            g.addPath(CGPath(roundedRect: CGRect(x: -50 + e, y: -nua + e + dy, width: 100 - 2 * e, height: 2 * (nua - e)), cornerWidth: nua - e, cornerHeight: nua - e, transform: nil))
            if cs.count == 1 { g.setFillColor(cs[0]); g.fillPath() }
            else {
                g.clip()
                let q = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: cs as CFArray, locations: (0..<cs.count).map { CGFloat($0) / CGFloat(cs.count - 1) })!
                g.drawLinearGradient(q, start: CGPoint(x: 0, y: -nua), end: CGPoint(x: 0, y: nua), options: [])
            }
            g.restoreGState()
        }
        let h = DuongTG.hx
        vien(0, 3, [UIColor(hex: "#0b0f28").withAlphaComponent(0.667).cgColor])
        vien(0, 0, (het ? ["#bfc6d5", "#626780"] : ["#fff0b2", "#ffca63", "#e18a37"]).map(h))
        vien(3.5, 0, het ? [h("#2d3045")] : gap ? [h("#801431"), UIColor(188 + Int(26 * nhip), 44, 29).cgColor, h("#7d1229")] : ["#293960", "#182445", "#10172f"].map(h))
        // khoảng cách tính theo nét mực thật của chữ số, nên 1 và 6 cách đồng hồ như nhau
        let chu = "\(con)", dong = CTLineCreateWithAttributedString(NSAttributedString(string: chu, attributes: [.font: HomeMoi.chu(chu.count > 1 ? 30 : 38), .foregroundColor: UIColor(hex: het ? "#d6d9e3" : "#fff9e6")]))
        let muc = CTLineGetBoundsWithOptions(dong, .useGlyphPathBounds), rong = min(34, muc.width), z = 1 - 0.14 * pow(sin(quay), 2)
        g.saveGState(); g.translateBy(x: -(rong + 10) / 2, y: 0); g.rotate(by: quay); g.scaleBy(x: 32 * z / 36, y: 32 * z / 36); GameView.hinhGio(g, het); g.restoreGState()
        g.translateBy(x: (32 * 32 / 36 + 10) / 2, y: 0); g.scaleBy(x: muc.width > 34 ? 34 / muc.width : 1, y: -1)
        g.textMatrix = .identity; g.textPosition = CGPoint(x: -muc.midX, y: -muc.midY); CTLineDraw(dong, g)
        g.restoreGState()
    }
    /** timerIcon8: đồng hồ cát nét dày, hai bên để hở để nhìn rõ ở cỡ điện thoại; khung 36 × 48, tâm ở gốc. */
    private static func hinhGio(_ g: CGContext, _ het: Bool) {
        let h = DuongTG.hx, sang = h(het ? "#b5bdcf" : "#fff3c0")
        let kinh = CGMutablePath(); kinh.move(to: CGPoint(x: -12, y: -16)); kinh.addLine(to: CGPoint(x: 12, y: -16))
        func c(_ a: CGFloat, _ b: CGFloat, _ d: CGFloat, _ e: CGFloat, _ x: CGFloat, _ y: CGFloat) { kinh.addCurve(to: CGPoint(x: x, y: y), control1: CGPoint(x: a, y: b), control2: CGPoint(x: d, y: e)) }
        c(12, -5, 5, -4, 3, 0); c(5, 4, 12, 5, 12, 16); kinh.addLine(to: CGPoint(x: -12, y: 16)); c(-12, 5, -5, 4, -3, 0); c(-5, -4, -12, -5, -12, -16); kinh.closeSubpath()
        g.addPath(kinh); g.setFillColor(h("#683a20")); g.fillPath()
        g.addPath(kinh); g.setLineJoin(.round); g.setLineWidth(3.2); g.setStrokeColor(sang); g.strokePath()
        let cat = CGMutablePath(); cat.move(to: CGPoint(x: -9, y: -11)); cat.addLine(to: CGPoint(x: 9, y: -11)); cat.addQuadCurve(to: CGPoint(x: 1, y: -1), control: CGPoint(x: 8, y: -6))
        cat.addLine(to: CGPoint(x: 1, y: 8)); cat.addLine(to: CGPoint(x: 9, y: 14)); cat.addLine(to: CGPoint(x: -9, y: 14)); cat.addLine(to: CGPoint(x: -1, y: 8)); cat.addLine(to: CGPoint(x: -1, y: -1))
        cat.addQuadCurve(to: CGPoint(x: -9, y: -11), control: CGPoint(x: -8, y: -6)); cat.closeSubpath()
        g.addPath(cat); g.setFillColor(h(het ? "#8490a8" : "#ffbf37")); g.fillPath()
        g.setFillColor(sang); g.fill(CGRect(x: -8, y: -11, width: 16, height: 2.5))
        let ray = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [sang, h(het ? "#d6dfec" : "#ffdf65"), h(het ? "#6e819c" : "#ffac30")] as CFArray, locations: [0, 0.5, 1])!
        for y in [-19, 19] as [CGFloat] {
            g.saveGState(); g.addPath(CGPath(roundedRect: CGRect(x: -16, y: y - 3.5, width: 32, height: 7), cornerWidth: 3.5, cornerHeight: 3.5, transform: nil)); g.clip()
            g.drawLinearGradient(ray, start: CGPoint(x: 0, y: y - 3.5), end: CGPoint(x: 0, y: y + 3.5), options: []); g.restoreGState()
        }
    }

    /** Lối một chiều, nút đá, vòng nấm, cổng, hoa tách. */
    /** moHien: cổng mở bao nhiêu (0..1); moCu: trạng thái cổng khung trước; congSang: tia nút → cổng lúc vừa mở (fx.gateLight); luiVua: vừa Lùi lại. */
    private var moHien: CGFloat = 0, moCu = false, luiVua = false
    private var congSang: (from: CGPoint, t: Double)?
    /** buocLuat bản 21/12: cổng mở/đóng theo thời gian thẳng (.26 s / .32 s); vừa mở (không do Lùi lại) thì bắn tia từ nút đá. */
    private func buocCong(_ dt: CGFloat) {
        guard L.cong.contains(true) else { return }
        let mo = Engine.moCong(L, S)
        if mo != moCu {
            moCu = mo; congRung.removeAll()
            let nguon = mo && !calmV && !luiVua ? S.s.first(where: { $0.st == St.MAZE && L.nut[$0.c] }) : nil
            congSang = nguon.map { (CGPoint(x: cx($0.c), y: cy($0.c)), time) }
        }
        moHien = calmV ? (mo ? 1 : 0) : mo ? min(1, moHien + dt / 0.26) : max(0, moHien - dt / 0.32)
    }
    private func drawTiles(_ g: CGContext, _ t: CGFloat) {
        for i in 0..<L.N {
            let x = cx(i), y = cy(i)
            if L.mui[i] >= 0 || L.nut[i] { daVe(g, CGRect(x: x - 0.47, y: y - 0.47, width: 0.94, height: 0.94)) }
            if L.flo[i] >= 1 || L.vong.contains(i) { daVe(g, CGRect(x: x - 0.55, y: y - 0.60, width: 1.10, height: 1.20)) }
            if L.cong[i] { daVe(g, CGRect(x: x - 0.75, y: y - 1.45, width: 1.5, height: 2.05)) }
            if L.mui[i] >= 0 {
                // drawMui bản 22/12: phiến đá .765 ô (ốc đảo .675), bóng ôm quanh phiến đá, đốm vàng trôi theo chiều đi
                let h = L.mui[i], doc = h == 0 || h == 2, w: CGFloat = Theme.so(li) == 8 ? 0.675 : 0.765, cao = w / kit.ratio("motchieu")
                let rx = (doc ? cao : w) / 2 * 1.13, ry = (doc ? w : cao) / 2 * 1.13
                GameView.bongDa.veO(g, CGRect(x: x - rx, y: y + 0.024 - ry, width: 2 * rx, height: 2 * ry), .normal, 1)
                g.saveGState(); g.translateBy(x: x, y: y)
                if h == 3 { g.scaleBy(x: -1, y: 1) } else if h != 1 { g.rotate(by: h == 2 ? .pi / 2 : -.pi / 2) }
                imgAt("motchieu", -w / 2, -cao / 2, w, cao, img: tinted("motchieu", [0.78, 0.80, 0.94]))
                g.restoreGState()
                let p = calmV ? 0.5 : (t * 0.55 + CGFloat(i) * 0.13).truncatingRemainder(dividingBy: 1)
                let dx: CGFloat = [0, 1, 0, -1][h], dy: CGFloat = [-1, 0, 1, 0][h]
                blit(g, gold, x + dx * (p - 0.5) * w * 0.55, y + dy * (p - 0.5) * w * 0.55, w * 0.23, 0.26 * sin(p * .pi))
            }
            if L.nut[i] {   // nút đá dưới đèn: sáng lên khi có đàn đứng (drawNut bản 21/12: nhỏ lại cho vừa lối, quầng 1,02 ô)
                let co = S.s.contains { $0.st == St.MAZE && $0.c == i }
                let z: CGFloat = co ? 0.30 : 0.34
                softOval(g, x, y - 0.012, z + 0.015, z + 0.015, 0.43)
                imgAt("nutda", x - z, y - z + (co ? 0.025 : 0), z * 2, z * 2, img: tinted("nutda", co ? [1, 0.97, 0.86] : [0.78, 0.80, 0.94]))
                if co || S.s.contains(where: { $0.wait == 2 }) { blit(g, gold, x, y, 0.51, co ? 0.55 : 0.2 + 0.35 * (0.5 + 0.5 * sin(t * 5)), lop: 1) }
            }
            if L.flo[i] > 3 { drawTach(g, i) }
        }
        // vòng nấm (cổng dịch chuyển): giếng xoáy, sợi sáng, sao quay; sáng màu đàn khi có đàn nhảy
        if L.vong.count == 2 { for i in L.vong { veVong(g, i, t) } }
        for i in 0..<L.N where L.cong[i] { drawCong(g, i) }
    }

    /** Cổng gỗ xoay quanh hai bản lề cố định (drawCong bản 21/12): một ảnh, hai cánh xoay quanh trụ thay cho đổi ảnh đóng/mở.
        moHien chạy thẳng: mở .26 s, đóng .32 s; đàn huých thì cánh giật lại (recoil); bản lề sáng lên; lúc mở có tia sáng chạy từ nút đá tới cổng. */
    private func drawCong(_ g: CGContext, _ i: Int) {
        let x = cx(i), y = cy(i)
        func open(_ k: Int) -> Bool { k >= 0 && k < L.N && !L.wall[k] }
        let ngang = i % L.W >= 1 && i % L.W < L.W - 1 && open(i - 1) && open(i + 1) && !(open(i - L.W) && open(i + L.W))
        let k = ngang ? "cong1n" : "cong0"
        guard let src = tinted(k, [0.94, 0.91, 0.98]) else { return }
        let p = sin(moHien * .pi / 2)
        let impact: CGFloat = calmV ? 0 : clamp01(CGFloat(((congRung[i] ?? 0) - time) / 0.28))
        let recoil = 0.09 * impact * impact * sin((1 - impact) * .pi * 3)
        let angle = (ngang ? 1.57 : 1.20) * p + recoil
        // tia sáng từ nút đá có đàn đứng chạy tới cổng (fx.gateLight), .36 s
        if let sg = congSang, moCu, !calmV, time - sg.t < 0.36 {
            let t = CGFloat(time - sg.t) / 0.36
            for n in stride(from: 4, through: 0, by: -1) {
                let u = t * 1.2 - CGFloat(n) * 0.05
                if u <= 0 || u >= 1 { continue }
                let e = u * u * (3 - 2 * u), a = sg.from.x + (x - sg.from.x) * e, b = sg.from.y + (y - 0.26 - sg.from.y) * e - 0.22 * sin(.pi * u)
                let manh = (1 - CGFloat(n) * 0.18) * sin(.pi * u)
                blit(g, sangH("#ffb945"), a, b, 0.21, manh, lop: 2)
                glintV(g, a, b, (n > 0 ? 0.043 : 0.084) * manh, "#fff5b4")
            }
        }
        // gateShade: bóng trụ cổng và bóng cánh khi đóng
        let dong = max(0, 1 - p)
        if ngang {
            let A = CGPoint(x: x + 0.13, y: y - 0.414), C = CGPoint(x: x - 0.18, y: y + 0.535)
            g.saveGState(); g.translateBy(x: (A.x + C.x) / 2, y: (A.y + C.y) / 2); g.rotate(by: 0.316)
            softOval(g, 0, 0, 0.125, 0.56, 0.16 * dong); g.restoreGState()
            for q in [A, C] { softOval(g, q.x, q.y, 0.26, 0.103, 0.26); softOval(g, q.x, q.y, 0.174, 0.055, 0.42) }
        } else {
            softOval(g, x, y + 0.432, 0.62, 0.102, 0.20 * dong)
            for sg: CGFloat in [-1, 1] { softOval(g, x + sg * 0.485, y + 0.445, 0.235, 0.102, 0.26); softOval(g, x + sg * 0.485, y + 0.445, 0.142, 0.052, 0.42) }
        }
        g.saveGState(); g.translateBy(x: x, y: y)
        if p > 0 { softOval(g, ngang ? 0.25 : 0, ngang ? 0.02 : 0.32, 0.53, 0.26, 0.14 * p) }
        g.saveGState()
        if ngang { congNgangXoay(g, src, angle) } else { congTruocXoay(g, src, angle) }
        g.restoreGState()
        let flash = sin(.pi * moHien), light = 0.54 * p + 0.35 * flash + 0.64 * impact
        if light > 0.01 {
            let hinge: [(CGFloat, CGFloat)] = ngang ? [(0.17, -1.15), (-0.17, -0.19)] : [(-0.487, -0.41), (0.487, -0.41)]
            for (u, v) in hinge {
                blit(g, sangH("#ffae39"), u, v, 0.32, light)
                glintV(g, u, v, 0.027 + 0.055 * light, "#ffefac")
                if flash > 0.01 && moCu { glintV(g, u + (u < 0 ? -1 : 1) * 0.14 * moHien, v - 0.26 * moHien, 0.054 * flash, "#fff8cc") }
            }
        }
        g.restoreGState()
    }
    /** Mảnh ảnh cổng (toạ độ điểm ảnh gốc của web) cắt từ ảnh đã vẽ sẵn đúng cỡ hiện. */
    private var manhCong = [String: CGImage]()
    private func manh(_ img: UIImage, _ key: String, _ k: CGFloat, _ r: CGRect) -> CGImage? {
        let kk = "\(key)|\(r.minX),\(r.minY),\(r.width),\(r.height)"
        if let c = manhCong[kk] { return c }
        if manhCong.count > 80 { manhCong.removeAll() }
        guard let ci = img.cgImage?.cropping(to: CGRect(x: r.minX * k, y: r.minY * k, width: r.width * k, height: r.height * k).integral) else { return nil }
        manhCong[kk] = ci; return ci
    }
    private func veManh(_ g: CGContext, _ ci: CGImage?, _ d: CGRect) {
        guard let ci = ci else { return }
        g.saveGState(); g.translateBy(x: d.minX, y: d.maxY); g.scaleBy(x: 1, y: -1); g.draw(ci, in: CGRect(origin: .zero, size: d.size)); g.restoreGState()
    }
    /** frontGate: ảnh 203×158, rộng 1,24 ô, chân ở y + .46; mỗi bên một trụ và một cánh xiên theo góc mở. */
    private func congTruocXoay(_ g: CGContext, _ src: UIImage, _ angle: CGFloat) {
        let w: CGFloat = 1.24, h = w * src.size.height / max(1, src.size.width)
        let im = vuaCo("cong0|x", src, w, h), k = im.size.width * im.scale / 203, key = "f\(Int(im.size.width))"
        g.translateBy(x: -0.62, y: 0.46); g.scaleBy(x: 1.24 / 203, y: 1.24 / 203); g.translateBy(x: 0, y: -158)
        let tru = manh(im, key, k, CGRect(x: 0, y: 0, width: 40, height: 158)), canh = manh(im, key, k, CGRect(x: 39, y: 0, width: 62.5, height: 158))
        for sign: CGFloat in [1, -1] {
            g.saveGState()
            if sign < 0 { g.translateBy(x: 203, y: 0); g.scaleBy(x: -1, y: 1) }
            veManh(g, tru, CGRect(x: 0, y: 0, width: 40, height: 158))
            let dx = 62.5 * cos(angle), rise = 29 * sin(angle)
            if rise > 0.1 {
                g.setFillColor(DuongTG.hx("#693516"))
                g.addLines(between: [CGPoint(x: 39 + dx, y: 12 - rise), CGPoint(x: 39 + dx + rise * 0.23, y: 16 - rise), CGPoint(x: 39 + dx + rise * 0.23, y: 147 - rise), CGPoint(x: 39 + dx, y: 151 - rise)])
                g.fillPath()
            }
            g.translateBy(x: 39, y: 0); g.concatenate(CGAffineTransform(a: dx / 62.5, b: -rise / 62.5, c: 0, d: 1, tx: 0, ty: 0))
            veManh(g, canh, CGRect(x: 0, y: 0, width: 62.5, height: 158))
            g.restoreGState()
        }
    }
    /** sideGate: ảnh 360×360 cỡ 2,2 ô; cánh xa trước, cánh gần sau, trụ gần vẽ cuối để che bản lề. */
    private func congNgangXoay(_ g: CGContext, _ src: UIImage, _ angle: CGFloat) {
        let z: CGFloat = 2.2
        let im = vuaCo("cong1n|x", src, z, z), k = im.size.width * im.scale / 360, key = "n\(Int(im.size.width))"
        g.translateBy(x: -z / 2, y: -0.347 - z / 2); g.scaleBy(x: z / 360, y: z / 360)
        let c = cos(angle), s = sin(angle)
        func ve(_ sx: CGFloat, _ sy: CGFloat, _ sw: CGFloat, _ sh: CGFloat, _ d: CGRect) { veManh(g, manh(im, key, k, CGRect(x: sx, y: sy, width: sw, height: sh)), d) }
        for near in [false, true] {
            let sign: CGFloat = near ? 1 : -1, X: CGFloat = near ? 171 : 217, Y: CGFloat = near ? 236 : 92
            let dx = sign * 23 * c + 86 * s, dy = -sign * (72 * c + 14 * s)
            if !near {
                ve(170, 0, 76, 78, CGRect(x: 170, y: 0, width: 76, height: 78))
                ve(176, 78, 40, 102, CGRect(x: 176, y: 78, width: 48, height: 102))
            }
            let top = Y - 8, tip = top + dy, thick = 5 + 5 * c
            g.setFillColor(DuongTG.hx("#6c351b")); g.fill(CGRect(x: X + dx - thick, y: tip, width: 2 * thick, height: 91))
            g.saveGState()
            g.translateBy(x: X, y: Y); g.concatenate(CGAffineTransform(a: dx / 87, b: (dy + sign * 14) / 87, c: 0, d: 1, tx: 0, ty: 0))
            let sy: CGFloat = near ? 215 : 78
            ve(X, sy, 87, 105, CGRect(x: 0, y: sy - Y, width: 87, height: 105))
            g.restoreGState()
            g.setFillColor(DuongTG.hx("#ba7234"))
            g.addLines(between: [CGPoint(x: X - thick, y: top), CGPoint(x: X + dx - thick, y: tip), CGPoint(x: X + dx + thick, y: tip), CGPoint(x: X + thick, y: top)]); g.fillPath()
            g.setStrokeColor(DuongTG.hx("#edac61")); g.setLineWidth(2.5)
            g.move(to: CGPoint(x: X, y: top)); g.addLine(to: CGPoint(x: X + dx, y: tip)); g.strokePath()
            if near {
                ve(116, 180, 73, 52, CGRect(x: 116, y: 180, width: 73, height: 52))
                ve(116, 232, 56, 100, CGRect(x: 116, y: 232, width: 56, height: 100))
            }
        }
    }

    /** Hoa tách (drawTach + paintFork8 bản 22/12): hai lá ôm hai nụ hoa mang hai màu ra, đom đóm màu cần đưa tới nằm ở giữa bên dưới,
        hai đốm sáng chạy từ con đom đóm lên hai nụ. Tách xong thì thu còn .70, hai nụ ngả xám. */
    private func drawTach(_ g: CGContext, _ i: Int) {
        guard let m = Engine.tachRa(L.flo[i]) else { return }
        let con = S.s.indices.contains { S.s[$0].st == St.UNBORN && L.swarms[$0].i == i }
        let phase: CGFloat = con ? 1 : chia.map { $0.i == i && !calmV ? CGFloat(time - $0.contact) : 1 } ?? 1
        let chay = con && !calmV && winT < 0, t = chay ? (CGFloat(time) * 0.69 + CGFloat(i) * 0.07).truncatingRemainder(dividingBy: 1) : 0
        let dangCho = con && S.s.contains { $0.st == St.MAZE && $0.q == m[2] }
        let manh: CGFloat = con ? 1 : 1 - ease((phase - 0.12) / 0.34)
        func s2(_ v: CGFloat) -> CGFloat { let q = sin(.pi * v); return q * q }
        let nhip: CGFloat = chay ? s2(t) : 0.45, u = min(1, t / 0.71), cuoi = chay ? s2(max(0, (t - 0.5) * 2)) : 0, dau = chay ? s2(min(1, t / 0.48)) : 0
        let fy: CGFloat = 0.116, z = (0.70 + 0.30 * manh) * (1 + petalPulse8(phase) + 0.045 * (sen[i] ?? 0)), al = 0.60 + 0.40 * manh
        g.saveGState(); g.translateBy(x: cx(i), y: cy(i)); g.scaleBy(x: z, y: z)
        softOval(g, 0, 0.16, 0.55, 0.232, 0.61 + 0.16 * manh)
        hinhVuong(g, "latach", 0, -0.075, 1, 1, al)
        if con { blit(g, sangs[m[2]], 0, 0.25, 0.43, (dangCho ? 0.26 : 0.14) + 0.2 * dau) }
        for k in 0..<2 {
            let d: CGFloat = k == 1 ? 1 : -1, tx = d * (0.264 + 0.012 * cuoi), ty = -0.111 - 0.092 * manh - 0.016 * cuoi, co = 0.369 + 0.101 * manh + 0.024 * cuoi
            if manh > 0 { blit(g, sangs[m[k]], tx, ty, 0.34, manh * (0.24 + 0.42 * cuoi)) }
            if manh < 1 { hinhVuong(g, "nux", tx, ty, co, 0.48, al) }
            if manh > 0 { hinhVuong(g, "nu\(GameView.KY[m[k]])", tx, ty, co, 0.48, al * manh) }
            if cuoi > 0.03 { glintV(g, tx + d * 0.108, ty - 0.122, 0.084 * cuoi, "#fffad2") }
            if chay && u < 1 {
                let a = sin(.pi * u), sx = d * (0.088 + 0.16 * u + 0.206 * a), sy = fy + 0.164 + u * (ty - fy - 0.164) - 0.108 * a
                blit(g, sangs[m[k]], sx, sy, 0.172, 0.92 * a); glintV(g, sx, sy, 0.065 * a, "#fffbd7")
            }
        }
        if con {
            let co = 0.62 + 0.022 * nhip + 0.026 * dau, bung = fy + 0.18 - 0.018 * nhip
            softOval(g, 0, bung, 0.235, 0.19, 0.76)
            blit(g, sangs[m[2]], 0, bung, 0.32, 0.35 + 0.48 * dau)
            hinhVuong(g, "dd\(GameView.KY[m[2]])1", 0, fy - 0.018 * nhip, co, 0.64)
            if dau > 0.04 { glintV(g, 0.096, bung, 0.073 * dau, "#fffee0") }
        }
        g.restoreGState()
    }

    /** Hoa pha màu: vòng hoa nửa màu này nửa màu kia; đàn màu nào đậu vào thì nửa đó sáng. */
    /** Vòng hoa pha màu (drawLotus của web): 14 bông, nửa phải màu M[1], nửa trái màu M[0]. Đàn màu nào tới đậu thì nửa đó nở;
     *  đang chờ đàn còn thiếu thì nửa kia nhịp; không còn đàn nào cần thì hoa úa xám; có đàn màu mới đứng giữa thì cả vòng đổi màu mới. */
    private func drawLotus(_ g: CGContext, _ i: Int, _ t: CGFloat) {
        guard let M = Engine.MIX[L.flo[i]] else { return }
        let x = cx(i), y = cy(i)
        let ph = pha.contains { $0.i == i && $0.t < XOAY }
        let inn = ph ? nil : S.s.first { $0.st == St.HOLD && $0.c == i }
        let out = ph ? nil : S.s.first { $0.st == St.MAZE && $0.c == i && $0.n < 0 && $0.q == M[2] }
        let left = ph || S.s.contains { ($0.st == St.MAZE || $0.st == St.HOLD) && ($0.q == M[0] || $0.q == M[1]) }
        let miss = !ph && (inn != nil || truot?.i == i)   // đàn đang đậu chờ, hoặc vừa chạm sai đèn cần cho hoa này (fx.miss)
        let b = sen[i] ?? 0, nh: CGFloat = ph ? 1 : 0.5 + 0.5 * sin(t * 5)
        if !ph && inn == nil && out == nil {
            let chay = left && !calmV && winT < 0
            capHoa(g, x, y, M, left, chay, chay ? (t * (miss ? 0.92 : 0.69) + CGFloat(i) * 0.07).truncatingRemainder(dividingBy: 1) : 0, b)
            return
        }
        let has: (Int) -> Bool = { c in ph || inn?.q == c }
        // bản 21/12: cả vòng hoa thu nhỏ còn .67, nở dần tới .81 khi pha màu, nhún theo petalPulse8 lúc hai màu chạm nhau
        let phO = pha.first { $0.i == i }
        let bloom: CGFloat = out != nil ? 1 : ph ? ease((phO?.t ?? 0) / 0.28) : 0
        let fusion: CGFloat = { if !calmV && (ph || out != nil), let o = phO { return petalPulse8(o.t - XOAY) }; return 0 }()
        let flowerScale = 0.67 + (0.81 - 0.67) * bloom + fusion
        g.saveGState(); g.translateBy(x: x, y: y); g.scaleBy(x: flowerScale, y: flowerScale); g.translateBy(x: -x, y: -y)
        // nền tối tròn, vành lá
        g.saveGState(); g.setAlpha(0.5)
        g.drawRadialGradient(GameView.nenVong, startCenter: CGPoint(x: x, y: y + 0.03), startRadius: 0.2, endCenter: CGPoint(x: x, y: y + 0.03), endRadius: 0.68, options: [])
        g.restoreGState()
        g.setLineWidth(0.085); g.setStrokeColor(DuongTG.hx("#2E5A3C")); g.strokeEllipse(in: CGRect(x: x - 0.43, y: y - 0.43, width: 0.86, height: 0.86))
        g.setLineWidth(0.03); g.setStrokeColor(DuongTG.hx("#4C8657")); g.strokeEllipse(in: CGRect(x: x - 0.43, y: y - 0.445, width: 0.86, height: 0.86))
        for f in GameView.VONG {
            for d: CGFloat in [-0.17, 0.17] {
                let sg: CGFloat = d > 0 ? 1 : -1, a = f.a + d, rr = f.r + 0.07 * sg
                g.saveGState(); g.translateBy(x: x + cos(a) * rr, y: y + sin(a) * rr); g.rotate(by: a + 1.2 * sg)
                g.setFillColor(DuongTG.hx(d > 0 ? "#3B7048" : "#2C5738")); g.fillEllipse(in: CGRect(x: -0.085, y: -0.036, width: 0.17, height: 0.072))
                g.restoreGState()
            }
        }
        for f in GameView.VONG {
            let q = cos(f.a) > 0 ? 1 : 0, c = out != nil ? M[2] : M[q]
            let on = out != nil || has(M[q]), het = !left && out == nil
            guard let im = hoaVong(het ? 9 : c) else { continue }
            let D = min(0.39 + 0.21 * bloom, f.s * (on ? 1 : het ? 0.62 : miss ? 0.74 + 0.10 * nh : 0.74) * (1 + b * 0.35 + 0.02 * sin(t * 1.6 + f.ph)))
            let fx = x + cos(f.a) * f.r, fy = y + sin(f.a) * f.r
            g.saveGState(); g.translateBy(x: fx, y: fy); g.rotate(by: f.rot); if f.fl { g.scaleBy(x: -1, y: 1) }
            vuaCo("hv\(het ? 9 : c)", im, D, D).veO(g, CGRect(x: -D / 2, y: -D / 2, width: D, height: D), .normal, het ? 0.6 : 1)
            g.restoreGState()
            if !het { blit(g, dots[c], fx, fy, D * 0.75, on ? 0.34 : miss ? 0.10 + 0.26 * nh : 0.13) }
        }
        if left && inn != nil && winT < 0 { petalLight(g, x, y, M, true, t) }
        g.restoreGState()
        if out != nil { blit(g, dots[M[2]], x, y, 0.8, 0.35) }
    }
    /** Ảnh vuông cạnh a ô tâm (x, y); ảnh đệm dựng một lần ở cỡ goc nên nhịp phồng xẹp không đẻ thêm ảnh. */
    private func hinhVuong(_ g: CGContext, _ k: String, _ x: CGFloat, _ y: CGFloat, _ a: CGFloat, _ goc: CGFloat, _ al: CGFloat = 1) {
        guard al > 0.01, let src = kit.img(k) else { return }
        vuaCo(k, src, goc, goc).veO(g, CGRect(x: x - a / 2, y: y - a / 2, width: a, height: a), .normal, min(1, al))
    }
    private static let KY = ["r", "g", "b", "y", "o", "p"]
    /** paintPair8: ô ghép màu là hai bông tròn hai màu cần đưa tới, đứng trên khóm lá, dấu cộng ở giữa. Hết đàn hợp màu thì thu còn .68, xám và mờ. */
    private func capHoa(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ m: [Int], _ con: Bool, _ chay: Bool, _ t: CGFloat, _ dap: CGFloat) {
        let nhip: CGFloat = chay ? pow(sin(.pi * min(1, t / 0.48)), 2) : 0, z = con ? 1 + 0.045 * dap : 0.68, al: CGFloat = con ? 1 : 0.54
        g.saveGState(); g.translateBy(x: x, y: y); g.scaleBy(x: z, y: z); g.translateBy(x: 0, y: -0.09)
        softOval(g, 0, 0.189, 0.57, 0.29, 0.78)
        hinhVuong(g, "laghep", 0, 0, 1, 1, al)
        for k in 0..<2 {
            let dau: CGFloat = k == 1 ? 1 : -1, dx = dau * 0.292, dy = 0.052 - 0.016 * nhip
            if con { blit(g, sangs[m[k]], dx, dy, 0.34, 0.24 + 0.42 * nhip) }
            g.saveGState(); g.translateBy(x: dx, y: dy); g.rotate(by: dau * (0.24 + 0.075 * nhip))
            hinhVuong(g, "bong\(con ? GameView.KY[m[k]] : "x")", 0, 0, 0.401 + 0.025 * nhip, 0.42, al)
            g.restoreGState()
        }
        if con {
            g.setLineCap(.round)
            for (c, w) in [("#583123", 0.117), ("#fff2b6", 0.068)] as [(String, CGFloat)] {
                g.move(to: CGPoint(x: -0.092, y: 0.048)); g.addLine(to: CGPoint(x: 0.092, y: 0.048)); g.move(to: CGPoint(x: 0, y: -0.044)); g.addLine(to: CGPoint(x: 0, y: 0.14))
                g.setStrokeColor(DuongTG.hx(c)); g.setLineWidth(w); g.strokePath()
            }
        }
        g.restoreGState()
    }
    /** petalPulse8 của bản 21/12: vòng hoa co lại khi hai màu sắp chạm (t < 0), rồi bật ra như lò xo. */
    private func petalPulse8(_ t: CGFloat) -> CGFloat {
        if t < -0.18 || t >= 0.38 { return 0 }
        if t < 0 { let s = sin(.pi * (1 + t / 0.18)); return -0.048 * s * s }
        let k = t < 0.115 ? t / 0.115 : 1 - (t - 0.115) / 0.265
        return 0.096 * k * k * (3 - 2 * k)
    }
    /** petalLight8: mỗi nửa vòng hoa có quầng màu nhịp nhẹ và một tia loé, để thấy hoa còn nhận màu nào. */
    private func petalLight(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ pair: [Int], _ active: Bool, _ t: CGFloat) {
        for side in 0..<2 {
            let s: CGFloat = side == 1 ? 1 : -1, c = GameView.GP2[min(5, max(0, pair[side]))]
            let beat: CGFloat = calmV ? 0.45 : 0.5 + 0.5 * sin(t * 2.8 + x + y + CGFloat(side) * 2)
            blit(g, sangH(c), x + s * 0.35, y, 0.57, (active ? 0.46 : 0.28) + 0.09 * beat)
            if !calmV {
                let r = 0.036 + 0.064 * beat * beat, px = x + s * 0.62, py = y + s * 0.20 - 0.055 * beat
                blit(g, sangH(c), px, py, 2 * r, 0.7)
                glintV(g, px, py, r, "#fff7ca")
            }
        }
    }
    private static let nenVong = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [UIColor(10, 14, 34, 0), UIColor(10, 16, 30, 217), UIColor(10, 14, 34, 0)].map { $0.cgColor } as CFArray, locations: [0, 0.6, 1])!
    /** flower() của web: ảnh bông nhân màu đèn (nhạt đi một chút), nhuỵ giữ màu gốc; c = 9 là màu úa xám xanh. */
    private func hoaVong(_ c: Int) -> UIImage? {
        if let i = hoaVongC[c] { return i }
        guard let m = kit.img("bong") else { return nil }
        let q: [CGFloat] = c < 6 ? LIT[c].rgbArray : [74 / 255, 92 / 255, 150 / 255]
        let f = UIGraphicsImageRendererFormat(); f.scale = 1; f.opaque = false; f.preferredRange = .standard
        let r = CGRect(x: 0, y: 0, width: 128, height: 128)
        let i = UIGraphicsImageRenderer(size: r.size, format: f).image { ctx in
            let g = ctx.cgContext
            m.draw(in: r)
            g.setBlendMode(.multiply); g.setFillColor(UIColor(red: q[0], green: q[1], blue: q[2], alpha: 1).cgColor); g.fill(r)
            g.setBlendMode(.normal); g.saveGState(); g.addEllipse(in: CGRect(x: 47, y: 48, width: 34, height: 34)); g.clip(); m.draw(in: r); g.restoreGState()
            m.draw(in: r, blendMode: .destinationIn, alpha: 1)
        }
        hoaVongC[c] = i; return i
    }

    private func drawWebs(_ g: CGContext, _ t: CGFloat) {
        for i in 0..<L.N where L.web[i] {
            let x = cx(i), y = cy(i)
            let hit = S.s.contains { $0.st == St.STUCK && $0.c == i }
            // drawWeb của bản Android: quầng trắng mờ, trúng thì cả mạng rung xoay ±.035 rad, nhện giữa mạng nhấp nhô
            chonTach(g, CGRect(x: x - 0.56, y: y - 0.56, width: 1.12, height: 1.12))
            if tach, let q = white.cgImage { vat(g, q, CGRect(x: x - 0.8, y: y - 0.8, width: 1.6, height: 1.6), 0.38) } else { blit(g, white, x, y, 0.8, 0.38) }
            g.saveGState(); g.translateBy(x: x, y: y)
            if hit && !calmV { g.rotate(by: sin(t * 26) * 0.035) }
            if let mang = kit.img("mang") { veKhit("mang", mang, CGRect(x: -0.60, y: -0.61, width: 1.20, height: 1.22), 0.95) }
            let b: CGFloat = calmV ? 0 : 0.03 * sin(t * 1.6 + CGFloat(i))
            if let nhen = kit.img("nhen") { veKhit("nhen", nhen, CGRect(x: -0.33, y: -0.23 + b, width: 0.66, height: 0.66 * 202 / 274), 1, khit: false) }
            g.restoreGState(); tach = false
        }
    }

    // ---------- gợi ý và xem trước (previewFlights, drawRoute, routeLights8, vet, drawHand của web) ----------
    /** Đường cong mềm qua tâm các ô, góc bo bán kính 0,42 (duongP của web); at(s) cho điểm và hướng ở quãng s. */
    private struct Cong {
        let T: CGFloat, raw: [CGPoint], len: [CGFloat]
        init(_ p: [CGPoint]) {
            let R: CGFloat = 0.42
            var raw = [p[0]]
            if p.count > 2 {
                for i in 1..<(p.count - 1) {
                    let a = p[i - 1], b = p[i], c = p[i + 1]
                    let d = CGVector(dx: b.x - a.x, dy: b.y - a.y), e = CGVector(dx: c.x - b.x, dy: c.y - b.y)
                    if d.dx * e.dy == d.dy * e.dx { raw.append(b); continue }
                    let s = CGPoint(x: b.x - d.dx * R, y: b.y - d.dy * R), t = CGPoint(x: b.x + e.dx * R, y: b.y + e.dy * R)
                    for q in 0...8 {
                        let u = CGFloat(q) / 8, v = 1 - u
                        raw.append(CGPoint(x: v * v * s.x + 2 * u * v * b.x + u * u * t.x, y: v * v * s.y + 2 * u * v * b.y + u * u * t.y))
                    }
                }
            }
            if p.count > 1 { raw.append(p[p.count - 1]) }
            var len: [CGFloat] = [0]
            for i in 1..<max(1, raw.count) { len.append(len[i - 1] + hypot(raw[i].x - raw[i - 1].x, raw[i].y - raw[i - 1].y)) }
            self.raw = raw; self.len = len; T = len.last ?? 0
        }
        func at(_ s0: CGFloat) -> CGPoint {
            if raw.count < 2 { return raw.first ?? .zero }
            let s = max(0, min(T, s0))
            var i = 1
            while i < len.count - 1 && len[i] < s { i += 1 }
            let g = len[i] - len[i - 1], u = g > 0 ? (s - len[i - 1]) / g : 0, a = raw[i - 1], b = raw[i]
            return CGPoint(x: a.x + (b.x - a.x) * u, y: a.y + (b.y - a.y) * u)
        }
    }
    /** Đường một đàn sẽ bay nếu chạm đèn: các ô đi qua, đoạn cong (tách ở vòng nấm), chỗ kết thúc. */
    private struct BayTruoc {
        let k: Int, c: Int, j: Int
        var cells: [Int]
        var end = "", from = CGPoint.zero, to = CGPoint.zero, stop = -1, gate = false
        var doan: [(D: Cong, cuoi: Bool)] = []
    }
    private var bayC: (key: String, r: [BayTruoc])?
    /** Thời điểm cửa nhà còn được chỉ (fx.chi của web): đường gợi ý về cửa thì cửa hút mạnh hơn. */
    private var chiT: Double = -1

    /** Chạy thử một lần chạm trên bản sao, ghi lại đường của mọi đàn sẽ bay (previewFlights của web). */
    private func bayTruoc(_ j: Int, _ A0: GameState? = nil) -> [BayTruoc] {
        let A: GameState = A0 ?? S, nho = A0 == nil   // chỉ nhớ đường của thế đang đứng (vẽ mỗi khung hình)
        let key = "\(loadId):\(j):\(Engine.key(A))"
        if nho, let c = bayC, c.key == key { return c.r }
        let sim = A.copy()
        guard Engine.press(L, sim, j) else { if nho { bayC = (key, []) }; return [] }
        var tr = sim.s.indices.map { k in BayTruoc(k: k, c: sim.s[k].q, j: Engine.target(L, sim, k), cells: [sim.s[k].c]) }
        for _ in 0...(L.N * sim.s.count) {
            if !Engine.step(L, sim, 1) { break }
            for k in sim.s.indices where sim.s[k].n >= 0 { tr[k].cells.append(sim.s[k].n) }
            if Engine.lost(sim) { break }
        }
        var out: [BayTruoc] = []
        for var r in tr where r.cells.count > 1 {
            let w = sim.s[r.k], e = r.cells[r.cells.count - 1]
            let li = r.j >= 0 ? L.lamps[r.j].i : -1
            r.end = e == L.front ? "exit" : L.web[e] ? "web" : L.flo[e] > 0 && (w.st == St.HOLD || w.st == St.MERGED || w.q != r.c) ? "flo" : e == li ? "lamp" : "wait"
            r.from = diemBay(r.cells[0], A, r.k)
            r.to = r.end == "exit" ? home : diemBay(e, sim, r.k)
            if r.end == "wait" && r.j >= 0 && w.wait > 0 { r.stop = Engine.oToi(L, sim, r.k, r.j, e); r.gate = w.wait == 2 }
            // tách đoạn ở chỗ đàn chui qua vòng nấm (hai ô liền nhau trong đường mà không kề nhau)
            var D: [[Int]] = [[]]
            for (n, o) in r.cells.enumerated() {
                if n > 0 { let a = r.cells[n - 1]; if abs(o % L.W - a % L.W) + abs(o / L.W - a / L.W) > 1 { D.append([]) } }
                D[D.count - 1].append(o)
            }
            for (n, d) in D.enumerated() {
                let cuoi = n == D.count - 1
                guard d.count > 1 || cuoi && r.end == "exit" else { continue }
                var p = d.map { CGPoint(x: cx($0), y: cy($0)) }
                if n == 0 { p[0] = r.from }
                if cuoi { if r.end == "exit" { p.append(r.to) } else { p[p.count - 1] = r.to } }
                r.doan.append((Cong(p), cuoi))
            }
            out.append(r)
        }
        if nho { bayC = (key, out) }
        return out
    }
    /** Chỗ đầu đàn đứng ở ô o (flightPoint của web, theo cách iOS đặt đàn): đàn trong hoa nhích lên 0,12, đàn đậu ở ô có đèn thì đứng cạnh kính. */
    private func diemBay(_ o: Int, _ T: GameState, _ k: Int) -> CGPoint {
        let w = T.s[k], p = CGPoint(x: cx(o), y: cy(o))
        if w.st == St.HOLD { return CGPoint(x: p.x, y: p.y - 0.12) }
        if w.st != St.MAZE { return p }
        guard let l = L.lamps.first(where: { $0.i == o }) else { return p }
        let q = choDau(l); return CGPoint(x: p.x + q.x, y: p.y + q.y)
    }
    /** restSpot100: đàn đậu ở ô có đèn thì lơ lửng cạnh kính (đèn treo ngang) hoặc thẳng dưới đèn, tính lệch so với tâm ô.
     *  Theo bên treo đèn đang vẽ (phia). Bản web dùng hướng ghi trong bản đồ (hx) nên có đèn vẽ một bên mà đàn lại đậu ra ngoài lối đi (Màn 30). */
    private func choDau(_ l: Lamp) -> CGPoint {
        let b = lampBody(l), x = cx(l.i), y = cy(l.i)
        return l.phia != 0 ? CGPoint(x: b.x - x - CGFloat(l.phia) * 0.72, y: min(0.18, max(-0.18, b.y - y + 0.21))) : CGPoint(x: b.x - x, y: -0.075)
    }
    /** nhat của web: màu đèn pha về trắng kem (255, 250, 232) theo tỉ lệ t. */
    private func nhat(_ c: Int, _ t: CGFloat) -> UIColor {
        let l = LIT[c].rgbArray0
        return UIColor(red: l[0] + (1 - l[0]) * t, green: l[1] + (250 / 255 - l[1]) * t, blue: l[2] + (232 / 255 - l[2]) * t, alpha: 1)
    }
    private func chamTron(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ col: UIColor, _ a: CGFloat) {
        if a <= 0.01 { return }
        g.setFillColor(col.withAlphaComponent(min(1, a)).cgColor); g.fillEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
    }

    /** Giữ đèn: vòng giữ quanh đèn và vòng lan ra, rồi đường bay xem trước (drawPreview của web). */
    private func drawPreview(_ g: CGContext) {
        guard let h = hold, h.show, !h.out, !over else { return }
        drawRoute(g, h.j)   // bản 21/12: bỏ vòng trắng quanh đèn đang giữ
    }

    /** Đường mọi đàn sẽ bay nếu chạm đèn j: chấm sáng khi đang giữ, mũi tên khi bàn tay gợi ý; vòng đỏ ở mạng nhện, khoanh chỗ phải dừng, chấm đáp. */
    private func drawRoute(_ g: CGContext, _ j: Int) {
        guard rest, !over else { return }
        let mui = chamDan()   // bản 21/12: mũi tên chỉ khi chạm có dẫn
        let t = CGFloat(time)
        for r in bayTruoc(j) {
            for d in r.doan { denDuong(g, d.D, r.c, d.cuoi && r.end == "flo" ? 0.32 : 0, mui: mui) }
            if r.end == "web", let e = r.cells.last {   // danger(): vòng đỏ nhịp nhanh
                let p = 0.5 + 0.5 * sin(t * 9)
                g.saveGState(); g.setStrokeColor(DuongTG.hx("#FF6A55")); g.setLineWidth(0.08); g.setAlpha(0.65 + 0.35 * p)
                g.strokeEllipse(in: CGRect(x: cx(e) - 0.52, y: cy(e) - 0.52, width: 1.04, height: 1.04)); g.restoreGState()
            }
            if r.end == "exit" { chiT = time + 0.1 }
            // bản 21/12: chỗ dừng là quầng sáng (dừng ở cổng: sáng mọi nút đá), không còn vòng nét đứt
            if r.stop >= 0 {
                if r.gate { for i in 0..<L.N where L.nut[i] { blit(g, sangH("#ffba42"), cx(i), cy(i), 0.58, 0.52, lop: 2) } }
                else { blit(g, sangH("#ffe2a0"), cx(r.stop), cy(r.stop), 0.30, 0.50, lop: 2) }
            }
            if r.end == "lamp" || r.end == "wait" {
                let x = r.to.x, y = r.to.y
                blit(g, sangs[r.c], x, y, 0.22, 0.84)
                chamTron(g, x, y, 0.049, nhat(r.c, 0.86), 1)
                if r.end == "lamp" {   // ba chấm nối chỗ đáp tới chân đèn
                    let f = lampFoot(L.lamps[r.j])
                    for i in 1...3 {
                        let u = CGFloat(i) / 4, a = calmV ? 0.7 : 0.56 + 0.35 * sin(t * 5 - u * 4)
                        chamTron(g, x + (f.x - x) * u, y + (f.y - y) * u - 0.06 * sin(u * .pi), 0.027, nhat(r.c, 0.72), a)
                    }
                }
            }
        }
    }

    /** routeLights8 của web: không vẽ đè lên thân đèn; bàn tay gợi ý thì mũi tên chạy, đang giữ đèn thì chấm sáng nhấp nháy. */
    private func denDuong(_ g: CGContext, _ D: Cong, _ c: Int, _ cut: CGFloat, mui: Bool) {
        let end = D.T - cut - 0.08
        if end < 0.42 { return }
        g.saveGState()
        g.addRect(CGRect(x: -1, y: -1, width: CGFloat(L.W) + 2, height: CGFloat(L.H) + 2))
        for l in L.lamps { let b = lampBody(l); g.addEllipse(in: CGRect(x: b.x - 0.33, y: b.y - 0.57, width: 0.66, height: 1.14)) }
        g.clip(using: .evenOdd)
        if mui { muiTen(g, D, c, 1, cut) }
        else {
            let t = CGFloat(time), core = nhat(c, 0.72)
            for s in stride(from: CGFloat(0.52), to: end, by: 0.37) {
                let p = D.at(s), a = calmV ? 0.8 : 0.68 + 0.22 * cos(s * 2.8 - t * 4)
                blit(g, sangs[c], p.x, p.y, 0.16, 0.74 * a)
                chamTron(g, p.x, p.y, 0.034, core, a)
            }
        }
        g.restoreGState()
    }

    /** vet của web: mũi tên mảnh màu của đàn trôi dọc đường cong, mỗi mũi có hai hạt ngọc theo sau. */
    private func muiTen(_ g: CGContext, _ D: Cong, _ c: Int, _ manh: CGFloat, _ cut: CGFloat) {
        let end = D.T - cut - 0.06, start = min(0.4, end * 0.31), span = end - start
        if span < 0.14 || manh <= 0 { return }
        let now: CGFloat = calmV ? 0 : CGFloat(time)
        let tint = nhat(c, 0.34).cgColor, core = nhat(c, 0.82)
        func sm(_ v0: CGFloat) -> CGFloat { let v = max(0, min(1, v0)); return v * v * (3 - 2 * v) }
        let short = span < 1.28, step = short ? span : span / max(2, (span / 0.96).rounded())
        let offset = short ? span * (end <= 1 && chamDan() ? 0.84 : 0.54) : calmV ? step * 0.5 : (now * 0.84).truncatingRemainder(dividingBy: step)
        let width = min(0.125, max(0.094, 4.8 / cs), span * 0.25)
        for s in stride(from: start + offset, to: end, by: step) {
            let m = D.at(s), p = D.at(s - width * 1.28), q = D.at(s + width * 1.28)
            let pulse: CGFloat = calmV ? 0.65 : 0.5 + 0.5 * cos((s - now * 1.66) * 2.15)
            let fade: CGFloat = short ? 1 : sm((s - start) / 0.3) * sm((end - s) / 0.28)
            let a = manh * fade * (0.77 + 0.23 * pulse)
            if a < 0.015 { continue }
            for n in 1...2 {
                let d = s - CGFloat(n) * 0.194
                if d <= start { break }
                let u = D.at(d), r = (n == 1 ? 0.034 : 0.021) * (0.89 + 0.17 * pulse)
                let al = a * (n == 1 ? 0.83 : 0.55) * sm((d - start) / 0.16)
                blit(g, dots[c], u.x, u.y, r * 3.6, al)
                chamTron(g, u.x, u.y, r, core, al)
            }
            g.saveGState()
            g.translateBy(x: m.x, y: m.y); g.rotate(by: atan2(q.y - p.y, q.x - p.x)); g.scaleBy(x: width, y: width)
            blit(g, dots[c], 0, 0, 2.35, a * (0.42 + 0.19 * pulse))
            g.addPath(GameView.CHEVRON); g.setStrokeColor(tint); g.setLineWidth(0.5); g.setLineJoin(.round); g.setLineCap(.round)
            g.setAlpha(a * 0.45); g.strokePath()
            g.addPath(GameView.CHEVRON); g.setFillColor(core.cgColor); g.setAlpha(min(1, a)); g.fillPath()
            g.restoreGState()
        }
    }
    static let CHEVRON: CGPath = {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: -0.72, y: -1))
        p.addCurve(to: CGPoint(x: 0.98, y: 0), control1: CGPoint(x: -0.46, y: -0.97), control2: CGPoint(x: 0.98, y: -0.26))
        p.addCurve(to: CGPoint(x: -0.72, y: 1), control1: CGPoint(x: 0.98, y: 0.26), control2: CGPoint(x: -0.46, y: 0.97))
        p.addQuadCurve(to: CGPoint(x: -0.82, y: 0.67), control: CGPoint(x: -1.02, y: 1.02))
        p.addQuadCurve(to: CGPoint(x: -0.19, y: 0), control: CGPoint(x: -0.57, y: 0.26))
        p.addQuadCurve(to: CGPoint(x: -0.82, y: -0.67), control: CGPoint(x: -0.57, y: -0.26))
        p.addQuadCurve(to: CGPoint(x: -0.72, y: -1), control: CGPoint(x: -1.02, y: -1.02))
        p.closeSubpath()
        return p
    }()

    /** Bàn tay chỉ vào đèn gợi ý, cùng đường bay của đàn (drawCue của web). */
    private func drawCue(_ g: CGContext, _ t: CGFloat) {
        guard cue >= 0, cue < L.lamps.count, !over, winT < 0, !(hold?.show ?? false) else { return }
        let b = lampBody(L.lamps[cue])
        // bản 21/12: chỉ chạm có dẫn (guidedTap8) mới vẽ đường bay, mũi tên và vòng gợn; gợi ý ở màn thường chỉ còn bàn tay
        let dan = chamDan()
        if dan { drawRoute(g, cue) }
        veTay(g, b.x, b.y, t, gon: dan)
    }
    /** guidedTap8 của bản 21/12: bước "chạm đèn" của màn dạy (và bàn tay dẫn ở màn đầu gặp cơ chế mới của bản Android). */
    private func chamDan() -> Bool {
        guard cue >= 0, rest, !over, winT < 0, !(hold?.show ?? false) else { return false }
        if coDay, case let .cham(o)? = buoc() { return cue == denO(o) }
        if let c = cc, !ccDangSu(), c.b < c.path.count { return c.path[c.b] == cue }
        return false
    }
    /** drawHand + veTay của web: đầu ngón trỏ ở (x, y); ấn xuống, giữ, nhấc lên, mỗi lần ấn có vòng trắng lan; có bóng; đèn sát mép phải thì lật tay sang trái. */
    private func veTay(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ t0: CGFloat, gon: Bool = true) {
        let t = calmV ? 0.45 : (t0 * 0.8).truncatingRemainder(dividingBy: 1)
        func ra(_ u: CGFloat) -> CGFloat { 1 - pow(1 - max(0, min(1, u)), 3) }
        let d: CGFloat = t < 0.32 ? 1 - ra(t / 0.32) : t < 0.58 ? 0 : ra((t - 0.58) / 0.42)
        if gon && !calmV && t > 0.28 && t < 0.75 {
            let q = (t - 0.28) / 0.47, r = 0.10 + q * 0.42
            g.saveGState(); g.setStrokeColor(UIColor.white.cgColor); g.setLineWidth(0.05); g.setAlpha(0.9 * (1 - q))
            g.strokeEllipse(in: CGRect(x: x - r, y: y + 0.04 - r, width: 2 * r, height: 2 * r)); g.restoreGState()
        }
        let h = max(51, min(76, cs * 1.29)) / cs, w = h * kit.ratio("tay0")
        let lat: CGFloat = ox + x * cs + h * cs * 0.94 > bounds.width ? -1 : 1
        let dx = -w * 0.412, dy = -h * 0.006
        g.saveGState()
        g.translateBy(x: x + d * 0.19 * lat, y: y + 0.04 + d * 0.29); g.scaleBy(x: lat, y: 1); g.rotate(by: -0.39); g.scaleBy(x: 1, y: 1 - 0.045 * (1 - d))
        if let bong = tinted("tay0", [0.02, 0.031, 0.11]) { imgAt("tay0", dx + 0.038, dy + 0.066, w, h, alpha: 0.26, img: bong) }
        imgAt("tay0", dx, dy, w, h)
        g.restoreGState()
    }

    private func drawSwarms(_ g: CGContext, _ t: CGFloat) {
        if winT > 2.6 { return }
        let ks = dau.indices.filter { ((lead($0) == $0 && S.s[$0].st != St.UNBORN) || muaCu($0) != nil) && hut[$0] == nil }.sorted { dau[$0].y < dau[$1].y }
        // vệt bụi sáng sau bụng đàn đang bay (drawDust8): giữ đúng màu đàn, không trắng loá trên lối sáng màu
        if winT < 0 && !calmV {
            for k in ks {
                guard let a = dau[k].air, S.s[k].st == St.MAZE else { continue }
                for p in a.bui {
                    let sec = CGFloat(time - p.t), u = sec / p.song
                    if u < 0 || u >= 1 { continue }
                    let x = p.x + p.vx * sec, y = p.y + p.vy * sec + 0.185 * u * u, nh = 0.5 + 0.5 * cos(11 * u + p.seed)
                    let r = (0.027 + 0.014 * nh) * (1 - 0.4 * u), mo = min(1, (1 - u) * 1.85), al = (0.65 + 0.35 * nh) * mo * mo * (3 - 2 * mo), q = r * (p.sao ? 4.2 : 3.5)
                    Dom61.quangMem(p.c).veO(g, CGRect(x: x - q, y: y - q, width: 2 * q, height: 2 * q), .normal, al)
                    blit(g, sangs[p.c], x, y, q, 0.58 * al)
                    if p.sao { glintV(g, x, y, 2.12 * r, GameView.BUI_MAU[p.c], al) }
                    g.setFillColor(DuongTG.hx(GameView.BUI_MAU[p.c]).copy(alpha: al)!); g.fillEllipse(in: CGRect(x: x - r * 0.78, y: y - r * 0.78, width: 1.56 * r, height: 1.56 * r))
                }
            }
        }
        for k in ks {
            let d = dau[k]
            if d.z < 0.05 { continue }
            let w = S.s[lead(k)], mx = muaCu(k)
            let gom = chia.map { $0.held && ($0.k == k || $0.m == k) && time < $0.contact } ?? false   // đang bay tới hoa tách: còn màu gộp
            let c = gom ? chia!.mau[2] : mx?.c ?? w.q
            let pop = pha.first { $0.m == k && $0.t >= XOAY }
            let move = w.n >= 0 || w.st == St.EXIT || winT >= 0
            let gap = calmV ? 0 : mx.map { gapLai($0.o.t / XOAY) } ?? 0, len = calmV ? 0 : pop.map { nhayLen($0.t - XOAY) } ?? 0
            if gap >= 1 { continue }
            let zz: CGFloat = (1 + 0.215 * len) * (1 - gap)
            let p = (time - d.landed) / 0.25
            let nay: CGFloat = calmV || p < 0 || p > 1 ? 0 : sin(CGFloat(p) * .pi) * 0.055
            let air = d.air, up = air?.lift ?? 0
            var x = d.x + (air?.dx ?? 0), y = d.y - 0.06 + (air.map { $0.dy } ?? nay) - (move ? 0 : 0.15 * len)
            let z = d.z * zz * (1 + up * 0.09) * (winB <= 0 ? GameView.CO_DOM : 1)
            if coVatTranh && winB <= 0 { let p = tranhNhan(x, y, z); x = p.x; y = p.y }
            // quầng màu quanh bụng, nhịp theo ánh bụng; bản 22/12 bỏ bóng đổ dưới chân
            let nhip = Dom61.nhip(t, CGFloat(k) * 2.4 + CGFloat(c) * 1.4, calmV)
            if winB <= 0 {
                let zq = d.z * zz * GameView.CO_DOM, r = (0.53 + 0.28 * nhip) * zq
                Dom61.quangMem(c).veO(g, CGRect(x: x - r, y: y + 0.09 * zq - r, width: 2 * r, height: 2 * r), .normal, 0.75 * (0.48 + 0.52 * nhip))
            }
            let buon = w.st == St.STUCK || w.wait == 1
            let vui = winT >= 0 || w.st == St.HOLD || mx != nil || pop != nil
            let chop = !move && (t * 0.31 + CGFloat(k) * 0.37).truncatingRemainder(dividingBy: 1) < 0.033
            let mau = !led && han > 0 && sparks <= 1 && !move && !over
            // fly62: đàn cùng màu đèn đang giữ thì nghiêng .13 và liếc về đèn; đàn đang bay liếc theo hướng bay
            let chon = hold.map { !$0.out && $0.j < L.lamps.count && L.lamps[$0.j].c == c } ?? false
            let huong: CGFloat = chon ? (lampBody(L.lamps[hold!.j]).x - d.x >= 0 ? 1 : -1) : d.vx > 0.01 ? 1 : d.vx < -0.01 ? -1 : 0
            let nhin = chon || move ? huong : 0
            let lao: CGFloat? = gom && chia!.k == k ? chia!.goc * CGFloat((chia!.contact - time) / GameView.CHIA_DEN) : nil
            let tip = lao ?? (calmV ? (up > 0 ? air!.roll : 0) : (up > 0 ? air!.roll : max(-0.21, min(0.21, d.vx * 0.051)) + (chon ? 0.13 * huong : 0)) + (w.st == St.STUCK ? sin(t * 27) * 0.10 : 0))
            let fl = calmV ? 0.6 : air?.wing ?? 0.52 + 0.43 * sin(t * (move ? 38 : 13) + CGFloat(k))
            // F23/F27 (fly62 của bản Android): đom đóm vẽ bằng mã Dom61, mặt theo trạng thái
            if winB > 0 && !calmV && w.st == St.HOME { winLight(g, x, y, d.z, c, k) }
            var op = Dom61.Opt(); op.focus = chon || move; op.look = nhin; op.low = mau; op.calm = calmV; op.pulse = nhip; op.sangNen = winB <= 0 && Theme.so(li) > 0
            let face = buon ? 2 : vui ? 1 : chop ? 3 : 0
            Dom61.veDau(g, c, x, y, z, t, face, fl, tip, op)
        }
    }

    /** winLight bản 21/12: đàn bay lên từ nhà lúc thắng có quầng màu dưới bụng và hai đốm sáng nhịp ở đầu cánh. */
    private func winLight(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ z: CGFloat, _ c: Int, _ k: Int) {
        let phase = winB * 3.1 + CGFloat(k) * 2.4, lit = 0.5 + 0.5 * cos(phase)
        blit(g, sangs[min(5, max(0, c))], x, y + 0.14 * z, 0.83 * z, 0.46 + 0.12 * lit, lop: 1)
        blit(g, sangH("#fff0a0"), x, y + 0.26 * z, 0.43 * z, 0.40, lop: 1)
        for side: CGFloat in [-1, 1] {
            let f = side > 0 ? lit : 1 - lit, r = (0.035 + 0.067 * f) * z
            let sx = x + side * (0.49 + 0.07 * f) * z, sy = y + ((side > 0 ? -0.26 : 0.21) - 0.09 * sin(phase)) * z
            blit(g, sangH("#ffce60"), sx, sy, r * 2.2, 0.62, lop: 2)
            glintV(g, sx, sy, r, "#fff9da")
        }
    }

    /** Một con đầu đàn màu c, tâm thân ở (x, y): hai cánh mờ vỗ, rồi thân. */


    private func drawHat(_ g: CGContext) {
        for p in hat {
            let a = max(0, p.life / p.max)
            let img = p.c >= 0 && p.c < 6 ? dots[p.c] : p.c == 6 ? warm : white
            blit(g, img, p.x, p.y, p.r * 2.2, a, lop: 2)
        }
    }
}

#if DEBUG
extension GameView {
    /** -choiDai 3: chơi như người mới. Phần lớn theo đường đúng, còn lại chạm bừa (cả lúc đàn đang bay), lùi, xem gợi ý, chạm đèn không ăn thua. Thua nhiều thì chơi tử tế để qua màn. */
    fileprivate func choiNguoi(_ dt: Double) {
        daiT += dt
        guard daiT > nguoiCho, !daiTim, !over, winT < 0, !Engine.won(S) else { return }
        daiT = 0
        let thua = progress.thua(li), bua = thua >= 5 ? 0 : 0.42, so = Double.random(in: 0..<1)
        nguoiCho = Double.random(in: 0..<1) < 0.3 ? .random(in: 0.05...0.5) : .random(in: 0.5...1.6)
        let so_ = SoatLoi.shared
        if so < bua {
            let co = L.lamps.indices.filter { Engine.can(L, S, $0) }
            switch Int.random(in: 0..<20) {
            case 0, 1: if canUndo() { so_.choi.append("lùi"); lui(); host?.hud() }
            case 2: if progress.conGoi(li) > 0 { so_.choi.append("gợiý"); bamGoiY() }
            case 3: let j = Int.random(in: 0..<L.lamps.count); so_.choi.append("\(j)?"); tap(j)
            default: if let j = co.randomElement() { so_.choi.append(rest ? "\(j)" : "\(j)*"); tap(j) }
            }
            return
        }
        guard rest, hold == nil, !dangPha else { return }
        daiTim = true
        let id = loadId, n = taps, Lc = L!, st = S.copy()
        worker.async { [weak self] in
            let j = Engine.solve(Lc, st, cap: 60000).path?.first
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.daiTim = false
                guard id == self.loadId, n == self.taps, self.rest, !self.over else { return }
                if let j = j { so_.choi.append("\(j)"); self.tap(j) }
                else if self.canUndo() { so_.choi.append("lùi"); self.lui(); self.host?.hud() }
                else if let j = Lc.lamps.indices.filter({ Engine.can(Lc, self.S, $0) }).randomElement() { so_.choi.append("\(j)"); self.tap(j) }
                else { so_.choi.append("chơi lại"); self.restart(); self.host?.hud() }
            }
        }
    }

    /** Một khung của bộ soát (SoatLoi). */
    fileprivate func soat(_ dt: Double) {
        let o = SoatLoi.shared
        if o.id != loadId {
            o.id = loadId; o.man = li; o.tr = []; o.tNghi = 0; o.tBay = 0; o.tXong = 0; o.daGhi = []; o.choi = []; o.taps = 0; o.saoTruoc = 3; o.soMan += 1
            o.ghi("vào màn \(li + 1) · \(ban.ten) · ít nhất \(ban.par) · lượt \(han) (mua \(them), tặng \(tang2)) · đã thua \(led ? 0 : progress.thua(li))")
        }
        let mau = { (q: Int) -> String in String(COL[q]) }
        // 1. thanh lượt: số ô sáng phải bằng số lượt còn; sao chỉ tắt khi hết chấm tròn
        if han > 0 && winT < 0 && !Engine.won(S) {
            let d = domHien, s = saoHien()
            if d > 0 && s < 3 { o.loi("sao tắt khi còn chấm tròn", "còn \(sparks) lượt, thanh hiện \(d) chấm + \(s) sao") }
            if sparks > 0 && d + s != sparks { o.loi("thanh lượt khác số lượt còn", "còn \(sparks), thanh sáng \(d + s) ô") }
            if domTong + 3 != han { o.loi("tổng ô khác tổng lượt", "tổng \(han), thanh \(domTong + 3) ô") }
            if sparks > 0 { o.saoTruoc = s }
        }
        // 2. đàn đang bay tới đèn mà bị mất đích giữa đường (không phải do lùi)
        if o.tr.count == S.s.count && o.daoNguoc == 0 {
            for k in S.s.indices where o.tr[k].dang && S.s[k].st == St.MAZE && S.s[k].q == o.tr[k].q && Engine.target(L, S, k) < 0 && S.s[k].c != L.lamps[o.tr[k].j].i {
                o.loi("đàn đang bay bị huỷ", "đàn \(k) màu \(mau(S.s[k].q)) dừng ở ô \(S.s[k].c % L.W),\(S.s[k].c / L.W), đích là đèn \(o.tr[k].j)")
            }
        }
        o.daoNguoc = 0
        o.tr = S.s.indices.map { k in let j = Engine.target(L, S, k); return (S.s[k].st, S.s[k].q, j, j >= 0 && (S.s[k].n >= 0 || L.dist[j][S.s[k].c] > 0)) }
        // 3. kẹt nhịp: bay mãi không dừng, thắng hoặc thua mà thẻ không hiện
        o.tBay = rest || over || winT >= 0 ? 0 : o.tBay + dt
        if o.tBay > 25 { o.loi("bay mãi không dừng", "\(Engine.key(S))") }
        let xong = Engine.won(S) || over && !Engine.lost(S)
        o.tXong = xong && !(host?.coThe() ?? false) ? o.tXong + dt : 0
        if o.tXong > 9 * Double(SoatLoi.tocDo) { o.loi(Engine.won(S) ? "thắng mà không hiện thẻ" : "thua mà không hiện thẻ", "\(Engine.key(S))") }
        // 4. chỗ đứng trên hình lúc đã dừng: trong lối đi, không trùng đàn khác, không trùng đèn
        if o.taps != taps * 100 + stack.count { o.taps = taps * 100 + stack.count; o.tNghi = 0 }   // vừa chạm hoặc vừa lùi: chờ hình ổn định lại
        o.tNghi = rest && !dangPha && winT < 0 && chia == nil && huc.isEmpty && !Engine.lost(S) ? o.tNghi + dt : 0
        if o.tNghi > 0.8 && !over {
            let co = S.s.indices.filter { S.s[$0].st == St.MAZE || S.s[$0].st == St.HOLD }
            for k in co {
                let p = CGPoint(x: dau[k].x, y: dau[k].y), w = S.s[k]
                if hypot(p.x - cx(w.c), p.y - cy(w.c)) > 0.6 { o.loi("đàn đứng lệch ô", String(format: "đàn %d màu %@ ở %.2f,%.2f, ô %.1f,%.1f", k, mau(w.q), p.x, p.y, cx(w.c), cy(w.c))) }
                for m in co where m > k && hypot(dau[m].x - p.x, dau[m].y - p.y) < 0.34 { o.loi("hai đàn chồng lên nhau", "đàn \(k) \(mau(w.q)) trạng thái \(w.st) và \(m) \(mau(S.s[m].q)) trạng thái \(S.s[m].st), hoa \(L.flo[w.c])") }
                for (j, l) in L.lamps.enumerated() { let b = lampBody(l); if hypot(b.x - p.x, b.y - p.y) < 0.36 { o.loi("đàn chồng lên đèn", String(format: "đàn %d màu %@ và đèn %d màu %@, cách %.2f ô", k, mau(w.q), j, mau(l.c), hypot(b.x - p.x, b.y - p.y))) } }
            }
        }
        o.soatUI += dt
        if o.soatUI > 0.7, let w = window { o.soatUI = 0; o.giaoDien(w) }
    }
}
#endif

extension UIImage {
    /** Vẽ ảnh vào khung r bằng CoreGraphics. UIImage.draw(in:) bỏ qua khung rộng hoặc cao dưới khoảng nửa đơn vị,
     *  mà bàn chơi vẽ theo đơn vị ô nên mọi ảnh nhỏ hơn nửa ô (bông hoa, đầu đàn đang đậu, cánh, quầng nhỏ) bị mất. */
    func veO(_ g0: CGContext?, _ r: CGRect, _ m: CGBlendMode = .normal, _ a: CGFloat = 1) {
        guard let g = g0 ?? UIGraphicsGetCurrentContext(), let ci = cgImage, imageOrientation == .up else { draw(in: r, blendMode: m, alpha: a); return }
        if a <= 0 || r.width <= 0 || r.height <= 0 { return }
        g.saveGState(); g.setBlendMode(m); g.setAlpha(a)
        g.translateBy(x: r.minX, y: r.maxY); g.scaleBy(x: 1, y: -1)
        g.draw(ci, in: CGRect(origin: .zero, size: r.size))
        g.restoreGState()
    }
}

extension UIColor {
    var rgbArray0: [CGFloat] { var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0; getRed(&r, green: &g, blue: &b, alpha: &a); return [r, g, b] }
    var rgbArray: [CGFloat] { var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0; getRed(&r, green: &g, blue: &b, alpha: &a); return [r * 0.86 + 0.12, g * 0.86 + 0.12, b * 0.86 + 0.12] }
}


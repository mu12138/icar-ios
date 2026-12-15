import Foundation
import WidgetKit

/// App 与小组件之间的共享数据（App Group）。
/// 对照官方 长安控车 1.11.8 的 CarCore：它就是靠 App Group 的 `statusSnapshot` 快照
/// 让 CarWidget 不用自己登录也能显示车况；我们这里用同名思路，组名换成自己的。
///
/// 注意：App Group（以及共享 Keychain）属于付费开发者账号能力。
/// 免费 Apple ID 签名时 group 不可用 → `defaults` 为 nil，小组件会显示
/// 「先在 App 里打开一次 / 需要付费账号」的占位，App 本身不受影响。
enum CarGroup {
    static let id = "group.cn.icar.native"
    static var containerURL: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: id)
    }
    static var available: Bool { containerURL != nil }
    static var defaults: UserDefaults? {
        guard available else { return nil }
        return UserDefaults(suiteName: id)
    }

    private static let snapshotKey = "icar.statusSnapshot"
    private static let commandsKey = "icar.widgetCommands"
    private static let nameKey = "icar.widgetCarName"

    /// 小组件要显示的一份车况快照（字段照着网页 statusJson 挑，够小组件用就行）
    struct Snapshot: Codable {
        var carName: String = ""
        var locked: Bool = false
        var online: Bool = false
        var time: String = "--"
        var fuelPct: Int = 0
        var liter: Double = 0
        var range: Int = 0
        var odo: Int = 0
        var acOn: Bool = false
        var acTemp: String = "26"
        var tempIn: Int = 0
        var tempOut: Int = 0
        var updated: Double = 0
        // 小组件车模用：车型 key + 车漆 key（对照安卓 WidgetProvider.carBitmap）
        var modelKey: String? = "c211"
        var paintKey: String? = "white"

        /// 从服务端原始车况（/app2/api/car/data 的 data）组装，口径与网页一致
        init() {}

        init(raw d: [String: Any]) {
            func num(_ k: String) -> Double {
                if let n = d[k] as? NSNumber { return n.doubleValue }
                if let s = d[k] as? String, let v = Double(s) { return v }
                return 0
            }
            func int(_ k: String) -> Int { Int(num(k)) }
            let liter = num("fuelLeftover")
            let reported = int("remainingFuel")
            let fuelLocal: Int = liter > 0 ? max(0, min(100, Int((liter / 50 * 100).rounded()))) : max(0, min(100, reported))
            fuelPct = fuelLocal
            self.liter = liter
            range = int("remainedOilMile")
            odo = Int(num("totalOdometer"))
            tempIn = int("vehicleTemperature")
            tempOut = int("environmentalTemp")
            locked = int("driverDoorLock") == 0 && int("passengerDoorLock") == 0
                && int("leftRearDoorLock") == 0 && int("rightRearDoorLock") == 0
            if let air = d["air"] as? [String: Any] {
                func airNum(_ keys: String...) -> Double {
                    for k in keys {
                        if let n = air[k] as? NSNumber { return n.doubleValue }
                        if let s = air[k] as? String, let v = Double(s) { return v }
                    }
                    return 0
                }
                let wind = airNum("wind", "windLevel", "fanSpeed")
                if let st = air["status"] as? NSNumber { acOn = st.intValue == 1 }
                else if let st = air["status"] as? String { acOn = st == "1" }
                else { acOn = wind > 0 && wind <= 20 }
                acTemp = (air["temperature"] as? String) ?? "26"
            }
            let tt = (d["terminalTime"] as? String) ?? ""
            time = tt.count >= 16 ? String(tt.dropFirst(11).prefix(5)) : "--"
            updated = Date().timeIntervalSince1970
        }

        /// 从网页用的 statusJson（NativeBridge.statusPayload 的输出）组装
        init(payload p: [String: Any]) {
            func num(_ k: String) -> Double {
                if let n = p[k] as? NSNumber { return n.doubleValue }
                if let s = p[k] as? String, let v = Double(s) { return v }
                return 0
            }
            fuelPct = Int(num("fuelLocal"))
            range = Int(num("range"))
            odo = Int(num("odo"))
            tempIn = Int(num("tempIn"))
            tempOut = Int(num("tempOut"))
            locked = (p["locked"] as? Bool) ?? false
            online = (p["online"] as? Bool) ?? false
            acOn = (p["acOn"] as? Bool) ?? false
            acTemp = (p["acTemp"] as? String) ?? "26"
            time = (p["time"] as? String) ?? "--"
            updated = Date().timeIntervalSince1970
        }
    }

    static func save(_ s: Snapshot) {
        saveQuiet(s)
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// 只写不刷新时间线（小组件自己的 TimelineProvider 里拉完车况用，避免 reload 循环）
    static func saveQuiet(_ s: Snapshot) {
        guard let d = defaults else { return }
        if let data = try? JSONEncoder().encode(s) { d.set(data, forKey: snapshotKey) }
    }

    // MARK: 操作反馈（小组件里显示「已下发 解锁」之类，官方叫 ActionFeedbackBanner）
    private static let lastActionAtKey = "icar.lastActionAt"
    private static let lastActionTextKey = "icar.lastActionText"

    static func recordAction(_ text: String) {
        guard let d = defaults else { return }
        d.set(text, forKey: lastActionTextKey)
        d.set(Date().timeIntervalSince1970, forKey: lastActionAtKey)
        WidgetCenter.shared.reloadAllTimelines()
    }

    static func lastAction(within sec: TimeInterval = 45) -> String? {
        guard let d = defaults,
              let at = d.object(forKey: lastActionAtKey) as? Double,
              Date().timeIntervalSince1970 - at <= sec else { return nil }
        let t = d.string(forKey: lastActionTextKey) ?? ""
        return t.isEmpty ? nil : t
    }

    static func load() -> Snapshot? {
        guard let d = defaults, let data = d.data(forKey: snapshotKey) else { return nil }
        return try? JSONDecoder().decode(Snapshot.self, from: data)
    }

    // MARK: 自定义按钮（网页「更多 → 小组件按钮」里选，和官方 widgetCommands 一个思路）

    /// 小组件底部四个按钮，和安卓 WidgetProvider.CMDS 一致：解锁 / 锁车 / 空调 / 启动
    static var defaultCommands: [String] { ["UnLockDoor", "LockDoor", "openAir", "OpenEngine"] }

    // MARK: 车模 / 车漆（漏了模型 key 就按 seriesCode 识别，和网页 detectModelKey 一致）

    static let modelKeys = ["c211", "c236", "c281", "c281_p", "c589", "c589_p", "cd569",
                            "s202", "s203", "s203_p", "s311", "s311_p", "s311mca"]

    static func resolveModel(seriesCode: String, saved: String) -> String {
        let s = saved.trimmingCharacters(in: .whitespaces)
        if !s.isEmpty && s != "auto" && modelKeys.contains(s) { return s }
        let raw = seriesCode.lowercased().trimmingCharacters(in: .whitespaces)
        if raw.isEmpty { return "c211" }
        let cands = [raw.replacingOccurrences(of: "-", with: "_").replacingOccurrences(of: "_", with: "_"),
                     raw.split(separator: "-").first.map(String.init) ?? raw,
                     raw.filter { $0.isLetter || $0.isNumber }]
        for c in cands where modelKeys.contains(c) { return c }
        var best: String?
        for m in modelKeys {
            for c in cands where c.hasPrefix(m) {
                if best == nil || m.count > best!.count { best = m }
            }
        }
        return best ?? "c211"
    }

    static let paintKeys = ["white", "silver", "grey", "black", "red", "blue"]

    static func resolvePaint(_ saved: String) -> String {
        let s = saved.trimmingCharacters(in: .whitespaces).lowercased()
        return paintKeys.contains(s) ? s : "white"
    }

    static func saveCommands(_ list: [String]) {
        defaults?.set(list, forKey: commandsKey)
    }

    static func commands() -> [String] {
        let d = defaults ?? UserDefaults.standard
        let list = d.stringArray(forKey: commandsKey) ?? []
        return list.isEmpty ? defaultCommands : list
    }

    static func saveCarName(_ name: String) {
        defaults?.set(name, forKey: nameKey)
    }

    static func carName() -> String {
        (defaults ?? UserDefaults.standard).string(forKey: nameKey) ?? ""
    }
}

/// 指令的中文名（小组件按钮标题、快捷指令里的说明都用它）
enum CarCommand {
    static let labels: [String: String] = [
        "UnLockDoor": "解锁", "LockDoor": "锁车", "OpenWindow": "开窗", "CloseWindow": "关窗",
        "WindowSlit": "留缝", "SkyWindowLiftUp": "天窗翘起", "OpenDormer": "天窗全开",
        "CloseDormer": "关天窗", "RemoteSearchCar": "寻车", "OpenEngine": "启动",
        "CloseEngine": "熄火", "FlashLight": "闪灯", "openAir": "开空调", "closeAir": "关空调",
    ]

    static func label(_ cmd: String) -> String { labels[cmd] ?? cmd }

    /// 小组件/快捷指令里能选的指令（顺序就是选择列表的顺序）
    static let all: [String] = [
        "UnLockDoor", "LockDoor", "OpenWindow", "CloseWindow", "WindowSlit",
        "SkyWindowLiftUp", "OpenDormer", "CloseDormer", "RemoteSearchCar",
        "OpenEngine", "CloseEngine", "FlashLight", "openAir", "closeAir",
    ]
}

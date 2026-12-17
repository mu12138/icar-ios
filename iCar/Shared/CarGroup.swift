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

    // 跨进程共享的次级存储（对照官方 CarCore）：官方把快照/设置同时写 UserDefaults 和
    // App Group 容器里的 .bin 文件，小组件读文件优先。组件进程里的 UserDefaults 可能缓存旧值，
    // 文件是跨进程最稳的通道，我们所有小组件状态都按「文件优先 + UserDefaults 兜底」处理。
    private static func sharedFile(_ name: String) -> URL? {
        containerURL?.appendingPathComponent(name)
    }

    private static func writeSharedFile(_ name: String, _ data: Data) {
        guard let u = sharedFile(name) else { return }
        try? data.write(to: u, options: .atomic)
    }

    private static func readSharedFile(_ name: String) -> Data? {
        guard let u = sharedFile(name), let d = try? Data(contentsOf: u), !d.isEmpty else { return nil }
        return d
    }

    private static func removeSharedFile(_ name: String) {
        if let u = sharedFile(name) { try? FileManager.default.removeItem(at: u) }
    }

    /// 车模/车漆/手动模式/二次确认开关，统一放一个 JSON 文件
    private struct LookState: Codable {
        var model: String?
        var paint: String?
        var manual: Bool?
        var confirm: Bool?
    }
    private static let lookFileName = "widget-look.json"

    private static func loadLookFile() -> LookState? {
        guard let d = readSharedFile(lookFileName) else { return nil }
        return try? JSONDecoder().decode(LookState.self, from: d)
    }

    private static func updateLookFile(_ body: (inout LookState) -> Void) {
        var s = loadLookFile() ?? LookState()
        body(&s)
        if let d = try? JSONEncoder().encode(s) { writeSharedFile(lookFileName, d) }
    }

    private static let snapshotKey = "icar.statusSnapshot"
    private static let commandsKey = "icar.widgetCommands"
    private static let nameKey = "icar.widgetCarName"
    // 车模/车漆单独存一份，别混在车况快照里：小组件自己拉车况重写快照时不会碰这两个 key，
    // 免得跨进程读到的旧快照把刚换的车漆/车模覆盖回去。
    private static let widgetModelKey = "icar.widgetModel"
    private static let widgetPaintKey = "icar.widgetPaint"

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

    private static func requestReload() {
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// 车况快照只在「显示内容真的变了」时才请求刷新（网页亮屏每 45 秒拉一次车况，
    /// 每次都 reload 太频繁；只更新 updated 时间戳不算变化）
    static func save(_ s: Snapshot) {
        let prev = load()
        saveQuiet(s)
        guard let prev = prev else { requestReload(); return }
        let changed = prev.carName != s.carName || prev.locked != s.locked || prev.online != s.online
            || prev.time != s.time || prev.fuelPct != s.fuelPct || prev.liter != s.liter
            || prev.range != s.range || prev.odo != s.odo || prev.acOn != s.acOn
            || prev.acTemp != s.acTemp || prev.tempIn != s.tempIn || prev.tempOut != s.tempOut
            || prev.modelKey != s.modelKey || prev.paintKey != s.paintKey
        if changed { requestReload() }
    }

    /// 只写不刷新时间线（小组件自己的 TimelineProvider 里拉完车况用，避免 reload 循环）
    private static let snapshotFileName = "widget-snapshot.json"

    static func saveQuiet(_ s: Snapshot) {
        guard let d = defaults else { return }
        if let data = try? JSONEncoder().encode(s) {
            writeSharedFile(snapshotFileName, data)   // 小组件优先读文件
            d.set(data, forKey: snapshotKey)
            _ = d.synchronize()   // 写盘后再 reload，别让组件进程读到旧值
        }
    }

    // MARK: 小组件车模 / 车漆（独立 key，避免被小组件刷新快照覆盖）

    /// 写小组件车模/车漆；只有真的变了才写盘并按需刷新（默认变了就立刻刷新，不走节流）
    @discardableResult
    static func setWidgetAppearance(model: String, paint: String, reload: Bool = true) -> Bool {
        guard let d = defaults else { return false }
        let prev = widgetAppearance(fallback: (model: "", paint: ""))
        let changed = prev.model != model || prev.paint != paint
        if changed {
            updateLookFile { $0.model = model; $0.paint = paint }
            d.set(model, forKey: widgetModelKey)
            d.set(paint, forKey: widgetPaintKey)
            _ = d.synchronize()   // 先落盘再 reload，避免刷新请求和写入赛跑
        }
        if changed && reload { requestReload() }
        return changed
    }

    // MARK: 小组件外观手动模式（App 里手动指定车模/车漆，不跟 App 内 3D 车模走）

    private static let widgetManualKey = "icar.widgetManualOn"

    static func setWidgetManual(_ on: Bool) {
        guard let d = defaults else { return }
        updateLookFile { $0.manual = on }
        d.set(on ? "1" : "0", forKey: widgetManualKey)
        _ = d.synchronize()
    }

    static func widgetManualEnabled() -> Bool {
        if let m = loadLookFile()?.manual { return m }
        let d = defaults
        _ = d?.synchronize()
        return (d?.string(forKey: widgetManualKey) ?? "0") == "1"
    }

    // MARK: 小组件壁纸背景（用户截的空白桌面图裁切块，App Group 文件）

    private static let widgetBgName = "widget-bg.jpg"

    static var widgetBackgroundURL: URL? {
        containerURL?.appendingPathComponent(widgetBgName)
    }

    static func widgetBackgroundData() -> Data? {
        guard let u = widgetBackgroundURL, let d = try? Data(contentsOf: u), !d.isEmpty else { return nil }
        return d
    }

    @discardableResult
    static func saveWidgetBackground(_ data: Data) -> Bool {
        guard let u = widgetBackgroundURL else { return false }
        do {
            try data.write(to: u, options: .atomic)
            requestReload()
            return true
        } catch { return false }
    }

    static func clearWidgetBackground() {
        if let u = widgetBackgroundURL { try? FileManager.default.removeItem(at: u) }
        requestReload()
    }

    /// 小组件渲染时取车型/车漆：优先独立 key；升级后还没写过就退回快照里的值
    static func widgetAppearance(fallback: (model: String, paint: String)) -> (model: String, paint: String) {
        let f = loadLookFile()
        let d = defaults
        _ = d?.synchronize()
        let m = f?.model ?? d?.string(forKey: widgetModelKey) ?? fallback.model
        let p = f?.paint ?? d?.string(forKey: widgetPaintKey) ?? fallback.paint
        return (modelKeys.contains(m) ? m : fallback.model,
                paintKeys.contains(p) ? p : fallback.paint)
    }

    // MARK: 二次确认（小组件按钮：先记待确认指令，组件里出现 确认/取消）

    private static let widgetConfirmKey = "icar.widgetConfirm"
    private static let pendingCmdKey = "icar.widgetPendingCmd"
    private static let pendingAtKey = "icar.widgetPendingAt"

    /// App 里的「操作二次确认」开关（默认开），镜像到 App Group 给组件用
    static func setConfirmEnabled(_ on: Bool) {
        guard let d = defaults else { return }
        updateLookFile { $0.confirm = on }
        d.set(on ? "1" : "0", forKey: widgetConfirmKey)
        _ = d.synchronize()
    }

    static func confirmEnabled() -> Bool {
        if let c = loadLookFile()?.confirm { return c }
        let d = defaults
        _ = d?.synchronize()
        return (d?.string(forKey: widgetConfirmKey) ?? "1") != "0"
    }

    private struct PendingState: Codable { var cmd: String; var at: Double }
    private static let pendingFileName = "widget-pending.json"

    static func setPendingConfirm(_ cmd: String) {
        guard let d = defaults else { return }
        let at = Date().timeIntervalSince1970
        if let data = try? JSONEncoder().encode(PendingState(cmd: cmd, at: at)) {
            writeSharedFile(pendingFileName, data)
        }
        d.set(cmd, forKey: pendingCmdKey)
        d.set(at, forKey: pendingAtKey)
        _ = d.synchronize()
    }

    static func pendingConfirm(within sec: TimeInterval = 90) -> String? {
        if let data = readSharedFile(pendingFileName),
           let st = try? JSONDecoder().decode(PendingState.self, from: data), !st.cmd.isEmpty {
            return Date().timeIntervalSince1970 - st.at <= sec ? st.cmd : nil
        }
        let d = defaults
        _ = d?.synchronize()
        guard let d = d, let cmd = d.string(forKey: pendingCmdKey), !cmd.isEmpty else { return nil }
        let at = (d.object(forKey: pendingAtKey) as? Double) ?? 0
        return Date().timeIntervalSince1970 - at <= sec ? cmd : nil
    }

    /// 取出并清掉待确认指令（超过 90 秒算过期）
    static func takePendingConfirm() -> String? {
        var cmd = ""
        var at = 0.0
        if let data = readSharedFile(pendingFileName),
           let st = try? JSONDecoder().decode(PendingState.self, from: data) {
            cmd = st.cmd; at = st.at
        }
        removeSharedFile(pendingFileName)
        if let d = defaults {
            _ = d.synchronize()
            if cmd.isEmpty {
                cmd = d.string(forKey: pendingCmdKey) ?? ""
                at = (d.object(forKey: pendingAtKey) as? Double) ?? 0
            }
            d.removeObject(forKey: pendingCmdKey)
            d.removeObject(forKey: pendingAtKey)
            _ = d.synchronize()
        }
        guard !cmd.isEmpty, Date().timeIntervalSince1970 - at <= 90 else { return nil }
        return cmd
    }

    static func clearPendingConfirm() {
        removeSharedFile(pendingFileName)
        guard let d = defaults else { return }
        d.removeObject(forKey: pendingCmdKey)
        d.removeObject(forKey: pendingAtKey)
        _ = d.synchronize()
    }

    // MARK: 小组件读取回执（诊断用：组件刷新时把解析到的车模/车漆写回来，App 界面能看到）

    private struct SeenState: Codable { var model: String; var paint: String; var at: Double }
    private static let seenFileName = "widget-seen.json"

    static func recordWidgetSeen(model: String, paint: String) {
        guard available else { return }
        let st = SeenState(model: model, paint: paint, at: Date().timeIntervalSince1970)
        if let data = try? JSONEncoder().encode(st) { writeSharedFile(seenFileName, data) }
    }

    static func widgetSeen() -> (model: String, paint: String, at: Double)? {
        guard let data = readSharedFile(seenFileName),
              let st = try? JSONDecoder().decode(SeenState.self, from: data) else { return nil }
        return (st.model, st.paint, st.at)
    }

    // MARK: 操作反馈（小组件里显示「已下发 解锁」之类，官方叫 ActionFeedbackBanner）
    private static let lastActionAtKey = "icar.lastActionAt"
    private static let lastActionTextKey = "icar.lastActionText"

    private struct ActionState: Codable { var text: String; var at: Double }
    private static let actionFileName = "widget-action.json"

    static func recordAction(_ text: String) {
        guard let d = defaults else { return }
        let at = Date().timeIntervalSince1970
        if let data = try? JSONEncoder().encode(ActionState(text: text, at: at)) {
            writeSharedFile(actionFileName, data)
        }
        d.set(text, forKey: lastActionTextKey)
        d.set(at, forKey: lastActionAtKey)
        _ = d.synchronize()
        WidgetCenter.shared.reloadAllTimelines()
    }

    static func lastAction(within sec: TimeInterval = 45) -> String? {
        if let data = readSharedFile(actionFileName),
           let st = try? JSONDecoder().decode(ActionState.self, from: data) {
            guard !st.text.isEmpty, Date().timeIntervalSince1970 - st.at <= sec else { return nil }
            return st.text
        }
        guard let d = defaults,
              let at = d.object(forKey: lastActionAtKey) as? Double,
              Date().timeIntervalSince1970 - at <= sec else { return nil }
        let t = d.string(forKey: lastActionTextKey) ?? ""
        return t.isEmpty ? nil : t
    }

    static func load() -> Snapshot? {
        if let data = readSharedFile(snapshotFileName),
           let s = try? JSONDecoder().decode(Snapshot.self, from: data) { return s }
        guard let d = defaults else { return nil }
        _ = d.synchronize()
        guard let data = d.data(forKey: snapshotKey) else { return nil }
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

import SwiftUI
import WidgetKit
import AppIntents
import UIKit

// MARK: - 时间线条目

struct CarStatusEntry: TimelineEntry {
    let date: Date
    let snap: CarGroup.Snapshot?
    let available: Bool
    var action: String? = nil
    // 车模/车漆在 extension 里解析好放进 entry；SwiftUI 视图渲染时不再读 App Group
    var model: String = "c211"
    var paint: String = "white"
    // 假透明壁纸裁切块（没有就是 nil，用玻璃背景）
    var bgData: Data? = nil
    // 待确认的指令（小组件二次确认条）
    var pending: String? = nil
}

/// 车模/车漆解析：手动指定的优先（小组件编辑里选的），否则用 App Group 独立 key，再退回快照字段
private func carLookAppearance(modelOverride: String? = nil, paintOverride: String? = nil,
                               snap: CarGroup.Snapshot?) -> (model: String, paint: String) {
    let base = CarGroup.widgetAppearance(fallback: (model: snap?.modelKey ?? "c211",
                                                     paint: snap?.paintKey ?? "white"))
    let m = modelOverride.flatMap { CarGroup.modelKeys.contains($0) ? $0 : nil } ?? base.model
    let p = paintOverride.flatMap { CarGroup.paintKeys.contains($0) ? $0 : nil } ?? base.paint
    return (m, p)
}

private func carStatusPlaceholderEntry() -> CarStatusEntry {
    var s = CarGroup.Snapshot()
    s.carName = "逸动 PLUS"
    s.locked = true
    s.online = true
    s.time = "12:30"
    s.fuelPct = 62
    s.liter = 31
    s.range = 420
    s.odo = 12345
    s.modelKey = "c211"
    s.paintKey = "white"
    return CarStatusEntry(date: Date(), snap: s, available: true, model: "c211", paint: "white")
}

/// 静态配置（iOS 16；iOS 17+ 用下面的可配置版本）
struct CarStatusProvider: TimelineProvider {
    func placeholder(in context: Context) -> CarStatusEntry { carStatusPlaceholderEntry() }

    func getSnapshot(in context: Context, completion: @escaping (CarStatusEntry) -> Void) {
        let snap = CarGroup.load()
        let ap = carLookAppearance(snap: snap)
        completion(CarStatusEntry(date: Date(), snap: snap, available: CarGroup.available,
                                  model: ap.model, paint: ap.paint,
                                  bgData: CarGroup.widgetBackgroundData(),
                                  pending: CarGroup.pendingConfirm()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CarStatusEntry>) -> Void) {
        Task {
            var snap = CarGroup.load()
            // 和官方一样：小组件自己用登录态拉一次车况（快照超过 2 分钟或还没有快照时），
            // 拉不到就用缓存的旧快照
            let stale = snap == nil || (Date().timeIntervalSince1970 - (snap?.updated ?? 0) > 120)
            if stale && CarIntentEngine.loggedIn() {
                if let fresh = try? await CarIntentEngine.refreshSnapshotQuiet() { snap = fresh }
            }
            // 拉完车况再解析车模/车漆，避免用刷新前的旧值
            let ap = carLookAppearance(snap: snap)
            let bg = CarGroup.widgetBackgroundData()
            let action = CarGroup.lastAction()
            let pending = CarGroup.pendingConfirm()
            let entry = CarStatusEntry(date: Date(), snap: snap, available: CarGroup.available,
                                       action: action, model: ap.model, paint: ap.paint,
                                       bgData: bg, pending: pending)
            var entries = [entry]
            if action != nil {
                // 45 秒后把操作反馈条去掉（不用等人点开 App）
                entries.append(CarStatusEntry(date: Date().addingTimeInterval(45), snap: snap,
                                              available: CarGroup.available, action: nil,
                                              model: ap.model, paint: ap.paint, bgData: bg, pending: pending))
            }
            if pending != nil {
                // 90 秒没确认就当过期，把确认条收掉
                entries.append(CarStatusEntry(date: Date().addingTimeInterval(90), snap: snap,
                                              available: CarGroup.available, action: nil,
                                              model: ap.model, paint: ap.paint, bgData: bg, pending: nil))
            }
            completion(Timeline(entries: entries, policy: .after(Date().addingTimeInterval(15 * 60))))
        }
    }
}

// MARK: - 小组件编辑里手动选车模/车漆（iOS 17+；不选就跟随 App）

@available(iOS 17.0, *)
enum WidgetCarModelChoice: String, AppEnum {
    case auto, c211, c236, c281, c281_p, c589, c589_p, cd569, s202, s203, s203_p, s311, s311_p, s311mca

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "车型"
    static var caseDisplayRepresentations: [WidgetCarModelChoice: DisplayRepresentation] = [
        .auto: "跟随 App", .c211: "C211", .c236: "C236", .c281: "C281", .c281_p: "C281 P",
        .c589: "C589", .c589_p: "C589 P", .cd569: "CD569", .s202: "S202", .s203: "S203",
        .s203_p: "S203 P", .s311: "S311", .s311_p: "S311 P", .s311mca: "S311MCA",
    ]
}

@available(iOS 17.0, *)
enum WidgetCarPaintChoice: String, AppEnum {
    case auto, white, silver, grey, black, red, blue

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "车漆"
    static var caseDisplayRepresentations: [WidgetCarPaintChoice: DisplayRepresentation] = [
        .auto: "跟随 App", .white: "白", .silver: "银", .grey: "灰",
        .black: "黑", .red: "红", .blue: "蓝",
    ]
}

@available(iOS 17.0, *)
struct CarWidgetConfigIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "车模与车漆"
    static var description = IntentDescription("手动指定小组件显示的车模和车漆；选「跟随 App」用 App 里的设置")

    @Parameter(title: "车型", default: .auto)
    var model: WidgetCarModelChoice

    @Parameter(title: "车漆", default: .auto)
    var paint: WidgetCarPaintChoice

    init() {}
    init(model: WidgetCarModelChoice, paint: WidgetCarPaintChoice) {
        self.model = model
        self.paint = paint
    }
}

@available(iOS 17.0, *)
struct CarStatusIntentProvider: AppIntentTimelineProvider {
    typealias Intent = CarWidgetConfigIntent
    typealias Entry = CarStatusEntry

    private func look(_ c: CarWidgetConfigIntent, _ snap: CarGroup.Snapshot?) -> (model: String, paint: String) {
        carLookAppearance(modelOverride: c.model == .auto ? nil : c.model.rawValue,
                          paintOverride: c.paint == .auto ? nil : c.paint.rawValue,
                          snap: snap)
    }

    func placeholder(in context: Context) -> CarStatusEntry { carStatusPlaceholderEntry() }

    func snapshot(for configuration: CarWidgetConfigIntent, in context: Context) async -> CarStatusEntry {
        let snap = CarGroup.load()
        let ap = look(configuration, snap)
        return CarStatusEntry(date: Date(), snap: snap, available: CarGroup.available,
                              model: ap.model, paint: ap.paint,
                              bgData: CarGroup.widgetBackgroundData(),
                              pending: CarGroup.pendingConfirm())
    }

    func timeline(for configuration: CarWidgetConfigIntent, in context: Context) async -> Timeline<CarStatusEntry> {
        var snap = CarGroup.load()
        let stale = snap == nil || (Date().timeIntervalSince1970 - (snap?.updated ?? 0) > 120)
        if stale && CarIntentEngine.loggedIn() {
            if let fresh = try? await CarIntentEngine.refreshSnapshotQuiet() { snap = fresh }
        }
        let ap = look(configuration, snap)
        let bg = CarGroup.widgetBackgroundData()
        let pending = CarGroup.pendingConfirm()
        let action = CarGroup.lastAction()
        let entry = CarStatusEntry(date: Date(), snap: snap, available: CarGroup.available,
                                   action: action, model: ap.model, paint: ap.paint, bgData: bg, pending: pending)
        var entries = [entry]
        if action != nil {
            entries.append(CarStatusEntry(date: Date().addingTimeInterval(45), snap: snap,
                                          available: CarGroup.available, action: nil,
                                          model: ap.model, paint: ap.paint, bgData: bg, pending: pending))
        }
        if pending != nil {
            entries.append(CarStatusEntry(date: Date().addingTimeInterval(90), snap: snap,
                                          available: CarGroup.available, action: nil,
                                          model: ap.model, paint: ap.paint, bgData: bg, pending: nil))
        }
        return Timeline(entries: entries, policy: .after(Date().addingTimeInterval(15 * 60)))
    }
}

@available(iOS 17.0, *)
struct CarStatusWidgetConfigurable: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "CarStatusWidget",
                               intent: CarWidgetConfigIntent.self,
                               provider: CarStatusIntentProvider()) { entry in
            CarStatusEntryView(entry: entry)
        }
        .configurationDisplayName("车况")
        .description("油量/续航/车锁 + 车模（长按编辑可手动选车型/车漆）+ 解锁/锁车/空调/启动")
        .supportedFamilies([.systemMedium])
    }
}

// MARK: - 颜色 / 液态玻璃背景（透明底 + 中性高光 + 细亮边，不再画四色光晕）

private extension Color {
    init(hex: String, alpha: Double = 1) {
        let h = hex.replacingOccurrences(of: "#", with: "")
        var n: UInt64 = 0
        Scanner(string: h).scanHexInt64(&n)
        let r = Double((n >> 16) & 0xFF) / 255
        let g = Double((n >> 8) & 0xFF) / 255
        let b = Double(n & 0xFF) / 255
        self.init(.sRGB, red: r, green: g, blue: b, opacity: alpha)
    }
}

/// 中性液态玻璃：深灰蓝玻璃底 + 白色高光 + 细亮边（不要四色光晕）。
/// 桌面小组件扩展拿不到壁纸，也没法自己做 backdrop-filter；公开 API 也清不掉系统底色
/// （`.containerBackground(.clear)` 在没被系统替换的环境下会落回白底），所以这里画一层
/// 可控的玻璃质感，白字深浅都清楚。
private struct WidgetGlassBackdrop: View {
    var body: some View {
        ZStack {
            // 中性深灰蓝玻璃底（不带彩色光晕）
            LinearGradient(colors: [Color(hex: "#222B3B"), Color(hex: "#111725")],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            // 左上到中间的白色玻璃反光
            LinearGradient(colors: [Color.white.opacity(0.20), Color.white.opacity(0.05), Color.white.opacity(0)],
                           startPoint: .topLeading, endPoint: UnitPoint(x: 0.55, y: 0.45))
            // 右下角一丝反射
            LinearGradient(colors: [Color.white.opacity(0), Color.white.opacity(0.08)],
                           startPoint: .center, endPoint: .bottomTrailing)
        }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(
                    LinearGradient(colors: [Color.white.opacity(0.55),
                                            Color.white.opacity(0.14),
                                            Color.white.opacity(0.08),
                                            Color.white.opacity(0.30)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing),
                    lineWidth: 1)
        )
    }
}

/// 背景：有用户裁好的壁纸块就铺壁纸图（假透明），否则用中性玻璃
private struct WidgetBackdrop: View {
    var bgData: Data? = nil

    @ViewBuilder
    var body: some View {
        if let d = bgData, let ui = UIImage(data: d) {
            GeometryReader { geo in
                Image(uiImage: ui)
                    .resizable()
                    .scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
            }
        } else {
            WidgetGlassBackdrop()
        }
    }
}

private struct WidgetSurface: ViewModifier {
    var bgData: Data? = nil

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 17.0, *) {
            content.containerBackground(for: .widget) { WidgetBackdrop(bgData: bgData) }
        } else {
            content.padding(14).background(WidgetBackdrop(bgData: bgData))
        }
    }
}

private extension View {
    func widgetSurface(bgData: Data? = nil) -> some View { modifier(WidgetSurface(bgData: bgData)) }
}

// MARK: - 小组件（布局照安卓 widget_car.xml：上半车况 + 车模，下半四个图标按钮）

struct CarStatusWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "CarStatusWidget", provider: CarStatusProvider()) { entry in
            CarStatusEntryView(entry: entry)
        }
        .configurationDisplayName("车况")
        .description("和安卓一样：油量/续航/车锁 + 车模 + 解锁/锁车/空调/启动四个按钮")
        .supportedFamilies([.systemMedium])
    }
}

struct CarStatusEntryView: View {
    let entry: CarStatusEntry

    var body: some View {
        content(entry.snap)
            .overlay(alignment: .top) {
                if let act = entry.action {
                    Text(act)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(Color.black.opacity(0.55), in: Capsule())
                        .padding(.top, 6)
                }
            }
            .overlay {
                if #available(iOS 17.0, *), let pending = entry.pending {
                    WidgetConfirmOverlay(pending: pending)
                }
            }
            .widgetSurface(bgData: entry.bgData)
    }

    private func content(_ s: CarGroup.Snapshot?) -> some View {
        VStack(spacing: 0) {
            // 上半：左边车况，右边车模
            ZStack {
                HStack(alignment: .center) {
                    head(s)
                    Spacer(minLength: 0)
                }
                HStack {
                    Spacer(minLength: 0)
                    carImage(entry.model, entry.paint)
                        .frame(width: 165, height: 112)
                }
            }
            .frame(maxHeight: .infinity)

            Rectangle().fill(Color.white.opacity(0.08)).frame(height: 1)

            // 下半：四个图标按钮（46pt 高）
            HStack(spacing: 0) {
                ForEach(Array(slots().enumerated()), id: \.offset) { item in
                    slot(item.element)
                    if item.offset < 3 {
                        Rectangle().fill(Color.white.opacity(0.08)).frame(width: 1)
                    }
                }
            }
            .frame(height: 46)
        }
        .widgetURL(CarURL.openApp())
    }

    // MARK: 左上车况

    private func head(_ s: CarGroup.Snapshot?) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .bottom, spacing: 0) {
                Text(s == nil ? "--" : "\(s?.fuelPct ?? 0)")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(.white)
                Text("%")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(Color(hex: "#C9D2E3"))
                    .padding(.horizontal, 3).padding(.vertical, 2)
                    .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 5))
                    .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color.white.opacity(0.18), lineWidth: 1))
                    .padding(.leading, 2).padding(.bottom, 3)
                if let s = s, s.range > 0 {
                    Text("\(s.range)km")
                        .font(.system(size: 12))
                        .foregroundColor(Color(hex: "#98A0B0"))
                        .padding(.leading, 6).padding(.bottom, 3)
                }
            }

            // 进度条 120x4，填充 #3D7BFF
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.14))
                    .frame(width: 120, height: 4)
                Capsule().fill(Color(hex: "#3D7BFF"))
                    .frame(width: 120 * CGFloat(max(0, min(100, s?.fuelPct ?? 0))) / 100, height: 4)
            }
            .padding(.top, 6)

            if let s = s {
                HStack(spacing: 4) {
                    Image(systemName: s.locked ? "lock.fill" : "lock.open.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(Color(hex: "#C9D2E3"))
                    Text(s.locked ? "已锁车" : "未锁车")
                        .font(.system(size: 11))
                        .foregroundColor(Color(hex: "#C9D2E3"))
                    Text("  ·  ")
                        .font(.system(size: 11))
                        .foregroundColor(Color(hex: "#5A6172"))
                    Text(s.time.isEmpty ? "--" : s.time)
                        .font(.system(size: 11))
                        .foregroundColor(Color(hex: "#8A90A0"))
                }
                .padding(.top, 7)
            } else {
                Text(entry.available ? "打开 App 同步车况" : "点这里打开 App 同步车况")
                    .font(.system(size: 11))
                    .foregroundColor(Color(hex: "#8A90A0"))
                    .padding(.top, 7)
            }
        }
    }

    // MARK: 车模（按车型 + 车漆取 App 3D 车模渲染图）

    @ViewBuilder
    private func carImage(_ model: String, _ paint: String) -> some View {
        if let ui = Self.carImage(model: model, paint: paint) {
            Image(uiImage: ui)
                .resizable()
                .scaledToFit()
        } else {
            Color.clear
        }
    }

    static func carImage(model: String, paint: String) -> UIImage? {
        let b = Bundle.main
        // 优先 PNG（所有 13 车型 × 6 车漆都随包带 PNG；WebP 只作旧资源兜底）
        if let u = b.url(forResource: "\(model)_\(paint)", withExtension: "png"),
           let img = UIImage(contentsOfFile: u.path) { return img }
        if let u = b.url(forResource: "\(model)_\(paint)", withExtension: "webp"),
           let img = UIImage(contentsOfFile: u.path) { return img }
        if let u = b.url(forResource: model, withExtension: "png") { return UIImage(contentsOfFile: u.path) }
        return nil
    }

    // MARK: 底部四个按钮：解锁 / 锁车 / 空调 / 启动（同安卓 CMDS）

    private func slots() -> [CarCommandOption] {
        let cmds = CarGroup.commands().prefix(4).compactMap { CarCommandOption(rawValue: $0) }
        return cmds.isEmpty ? [.unlock, .lock, .acOn, .engineOn] : Array(cmds)
    }

    @ViewBuilder
    private func slot(_ c: CarCommandOption) -> some View {
        if #available(iOS 17.0, *) {
            // 直接执行/二次确认（WidgetCommandIntent：开着二次确认时先在组件里出 确认/取消）
            Button(intent: WidgetCommandIntent(command: c)) {
                slotLabel(c)
            }
            .buttonStyle(.plain)
        } else {
            // iOS 16 系统不支持小组件交互按钮：只能显示图标，点整个小组件会打开 App
            slotLabel(c)
        }
    }

    private func slotLabel(_ c: CarCommandOption) -> some View {
        Image(systemName: iconName(c))
            .font(.system(size: 20, weight: .medium))
            .foregroundColor(.white)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
    }

    private func iconName(_ c: CarCommandOption) -> String {
        switch c {
        case .unlock: return "lock.open.fill"
        case .lock: return "lock.fill"
        case .openWindow, .closeWindow, .windowSlit: return "rectangle.split.2x1"
        case .sunroofTilt, .sunroofOpen, .sunroofClose: return "square.topthird.inset.filled"
        case .findCar: return "location.fill"
        case .engineOn, .engineOff: return "power"
        case .flashLight: return "light.max"
        case .acOn, .acOff: return "snowflake"
        }
    }
}

// MARK: - 小组件 2：快捷控车（四个按钮；没 App Group 时点按钮打开 App 执行）

struct CarQuickWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "CarQuickWidget", provider: CarStatusProvider()) { entry in
            CarQuickEntryView(entry: entry)
        }
        .configurationDisplayName("快捷控车")
        .description("解锁 / 锁车 / 空调 / 启动，四个快捷按钮")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct CarQuickEntryView: View {
    let entry: CarStatusEntry

    private var cmds: [CarCommandOption] {
        let list = CarGroup.commands().prefix(4).compactMap { CarCommandOption(rawValue: $0) }
        return list.isEmpty ? [.unlock, .lock, .acOn, .engineOn] : Array(list)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(entry.snap?.carName.isEmpty == false ? (entry.snap?.carName ?? "") : "快捷控车")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                Spacer()
                if let s = entry.snap {
                    Text(s.locked ? "已锁车" : "未锁车")
                        .font(.system(size: 11)).foregroundColor(Color(hex: "#C9D2E3"))
                }
            }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 6) {
                ForEach(Array(cmds.enumerated()), id: \.offset) { item in
                    quickButton(item.element)
                }
            }
            Spacer(minLength: 0)
        }
        .widgetURL(CarURL.openApp())
        .widgetSurface()
        .overlay {
            if #available(iOS 17.0, *), let pending = entry.pending {
                WidgetConfirmOverlay(pending: pending)
            }
        }
    }

    @ViewBuilder
    private func quickButton(_ c: CarCommandOption) -> some View {
        if #available(iOS 17.0, *) {
            Button(intent: WidgetCommandIntent(command: c)) { label(c) }
                .buttonStyle(.plain)
        } else {
            label(c)
        }
    }

    private func label(_ c: CarCommandOption) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon(c)).font(.system(size: 13, weight: .semibold))
            Text(CarCommand.label(c.rawValue)).font(.system(size: 12, weight: .semibold))
        }
        .foregroundColor(.white)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(Color.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 10))
        .contentShape(Rectangle())
    }

    private func icon(_ c: CarCommandOption) -> String {
        switch c {
        case .unlock: return "lock.open.fill"
        case .lock: return "lock.fill"
        case .openWindow, .closeWindow, .windowSlit: return "rectangle.split.2x1"
        case .sunroofTilt, .sunroofOpen, .sunroofClose: return "square.topthird.inset.filled"
        case .findCar: return "location.fill"
        case .engineOn, .engineOff: return "power"
        case .flashLight: return "light.max"
        case .acOn, .acOff: return "snowflake"
        }
    }
}

// MARK: - 小组件二次确认（iOS 17+，App 里「操作二次确认」开着时出现）

@available(iOS 17.0, *)
private struct WidgetConfirmOverlay: View {
    let pending: String

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.black.opacity(0.62))
            VStack(spacing: 8) {
                Text("确认\(CarCommand.label(pending))？")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white)
                HStack(spacing: 10) {
                    Button(intent: WidgetCancelIntent()) {
                        Text("取消")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(width: 66, height: 30)
                            .background(Color.white.opacity(0.18), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    Button(intent: WidgetConfirmIntent()) {
                        Text("确认")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(width: 66, height: 30)
                            .background(Color(hex: "#3D7BFF"), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

// MARK: - 入口

@main
struct CarWidgetBundle: WidgetBundle {
    var body: some Widget {
        widgets()
    }

    func widgets() -> some Widget {
        if #available(iOS 17.0, *) {
            return WidgetBundleBuilder.buildBlock(CarStatusWidgetConfigurable(), CarQuickWidget())
        } else {
            return WidgetBundleBuilder.buildBlock(CarStatusWidget(), CarQuickWidget())
        }
    }
}

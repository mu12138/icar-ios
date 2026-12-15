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
}

struct CarStatusProvider: TimelineProvider {
    func placeholder(in context: Context) -> CarStatusEntry {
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
        return CarStatusEntry(date: Date(), snap: s, available: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (CarStatusEntry) -> Void) {
        let snap = CarGroup.load()
        completion(CarStatusEntry(date: Date(), snap: snap, available: CarGroup.available))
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
            let action = CarGroup.lastAction()
            let entry = CarStatusEntry(date: Date(), snap: snap, available: CarGroup.available, action: action)
            var entries = [entry]
            if action != nil {
                // 45 秒后把操作反馈条去掉（不用等人点开 App）
                entries.append(CarStatusEntry(date: Date().addingTimeInterval(45), snap: snap,
                                              available: CarGroup.available, action: nil))
            }
            let next = Date().addingTimeInterval(15 * 60)
            completion(Timeline(entries: entries, policy: .after(next)))
        }
    }
}

// MARK: - 颜色 / 背景（照安卓 widget_bg.xml：深色渐变 + 顶部高光 + 1px 白边，圆角 22）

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

private struct WidgetBg: View {
    var body: some View {
        ZStack {
            // 底色（安卓 body.liquid：#0A1024 → #131C3C → #0A1024）
            LinearGradient(colors: [Color(hex: "#0A1024"), Color(hex: "#131C3C"), Color(hex: "#0A1024")],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            // 四个彩色光晕（安卓 liquid::before 的 radial-gradient）
            RadialGradient(colors: [Color(hex: "#6094FF").opacity(0.82), .clear],
                           center: UnitPoint(x: 0.18, y: 0.12), startRadius: 0, endRadius: 150)
            RadialGradient(colors: [Color(hex: "#FF74C4").opacity(0.70), .clear],
                           center: UnitPoint(x: 0.84, y: 0.18), startRadius: 0, endRadius: 140)
            RadialGradient(colors: [Color(hex: "#40E2E0").opacity(0.58), .clear],
                           center: UnitPoint(x: 0.74, y: 0.86), startRadius: 0, endRadius: 160)
            RadialGradient(colors: [Color(hex: "#9E76FF").opacity(0.74), .clear],
                           center: UnitPoint(x: 0.22, y: 0.80), startRadius: 0, endRadius: 150)
            // 玻璃面板：薄白渐变 + 左上斜反光
            LinearGradient(colors: [Color.white.opacity(0.20), Color.white.opacity(0.03), Color.white.opacity(0.06)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
                .opacity(0.75)
        }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
            .stroke(Color.white.opacity(0.28), lineWidth: 1))
    }
}

private struct WidgetSurface: ViewModifier {
    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 17.0, *) {
            content.containerBackground(for: .widget) { WidgetBg() }
        } else {
            content.padding(14).background(WidgetBg())
        }
    }
}

private extension View {
    func widgetSurface() -> some View { modifier(WidgetSurface()) }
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
            .widgetSurface()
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
                    carImage(s)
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

    // MARK: 车模（按车型 + 车漆取安卓预渲染图）

    @ViewBuilder
    private func carImage(_ s: CarGroup.Snapshot?) -> some View {
        if let ui = Self.carImage(model: s?.modelKey ?? "c211", paint: s?.paintKey ?? "white") {
            Image(uiImage: ui)
                .resizable()
                .scaledToFit()
        } else {
            Color.clear
        }
    }

    static func carImage(model: String, paint: String) -> UIImage? {
        let b = Bundle.main
        if let u = b.url(forResource: "\(model)_\(paint)", withExtension: "webp"),
           let img = UIImage(contentsOfFile: u.path) { return img }
        if let u = b.url(forResource: "\(model)_\(paint)", withExtension: "png"),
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
            // 直接执行，不启动 App（对齐官方 CarWidget 的 AppIntent 按钮）
            Button(intent: ControlCarIntent(command: c)) {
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
    }

    @ViewBuilder
    private func quickButton(_ c: CarCommandOption) -> some View {
        if #available(iOS 17.0, *) {
            Button(intent: ControlCarIntent(command: c)) { label(c) }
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

// MARK: - 入口

@main
struct CarWidgetBundle: WidgetBundle {
    var body: some Widget {
        CarStatusWidget()
        CarQuickWidget()
    }
}

import SwiftUI
import WidgetKit
import AppIntents

// MARK: - 时间线条目

struct CarStatusEntry: TimelineEntry {
    let date: Date
    let snap: CarGroup.Snapshot?
    let available: Bool
}

struct CarStatusProvider: TimelineProvider {
    func placeholder(in context: Context) -> CarStatusEntry {
        var s = CarGroup.Snapshot()
        s.carName = "逸动 PLUS"
        s.locked = true
        s.online = true
        s.time = "12:30"
        s.fuelPct = 62
        s.range = 420
        s.odo = 12345
        s.acOn = true
        s.acTemp = "24"
        return CarStatusEntry(date: Date(), snap: s, available: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (CarStatusEntry) -> Void) {
        let snap = CarGroup.load()
        completion(CarStatusEntry(date: Date(), snap: snap, available: CarGroup.available))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<CarStatusEntry>) -> Void) {
        let entry = CarStatusEntry(date: Date(), snap: CarGroup.load(), available: CarGroup.available)
        // App 拿到新车况时会主动 reloadAllTimelines；这里兜底每 30 分钟看一眼
        let next = Date().addingTimeInterval(30 * 60)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }
}

// MARK: - 背景（iOS 16 用 padding+background，iOS 17+ 用 containerBackground）

private struct WidgetSurface: ViewModifier {
    let color: Color
    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 17.0, *) {
            content.padding(14).containerBackground(for: .widget) { color }
        } else {
            content.padding(14).background(color)
        }
    }
}

private extension View {
    func widgetSurface(_ color: Color) -> some View { modifier(WidgetSurface(color: color)) }
}

private let bgColor = Color(red: 0.07, green: 0.08, blue: 0.11)
private let subColor = Color.white.opacity(0.55)

// MARK: - 小组件 1：车况

struct CarStatusWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "CarStatusWidget", provider: CarStatusProvider()) { entry in
            CarStatusEntryView(entry: entry)
        }
        .configurationDisplayName("车况")
        .description("车锁、油量、续航、空调；iOS 17+ 可以直接点按钮控车")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryCircular])
    }
}

struct CarStatusEntryView: View {
    let entry: CarStatusEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryCircular: circular
        case .accessoryRectangular: rectangular
        default: card
        }
    }

    private var name: String {
        let n = (entry.snap?.carName ?? "").isEmpty ? CarGroup.carName() : (entry.snap?.carName ?? "")
        return n.isEmpty ? "岁岁长安" : n
    }

    private var circular: some View {
        VStack(spacing: 2) {
            Image(systemName: (entry.snap?.locked ?? false) ? "lock.fill" : "lock.open.fill")
                .font(.system(size: 18, weight: .semibold))
            Text(entry.snap.map { "\($0.fuelPct)%" } ?? "--")
                .font(.system(size: 11, weight: .semibold))
        }
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(name).font(.system(size: 13, weight: .semibold)).lineLimit(1)
            Text((entry.snap?.locked ?? false) ? "已锁车" : "未锁车")
                .font(.system(size: 12, weight: .semibold))
            if let s = entry.snap {
                Text("油量 \(s.fuelPct)% · 续航 \(s.range)km · \(s.acOn ? "空调开" : "空调关")")
                    .font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
            }
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(name).font(.system(size: 15, weight: .bold)).lineLimit(1)
                Spacer(minLength: 4)
                if let s = entry.snap {
                    Text(s.locked ? "已锁车" : "未锁车")
                        .font(.system(size: 11, weight: .semibold))
                        .padding(.horizontal, 7).padding(.vertical, 3)
                        .background(Color.white.opacity(0.10), in: Capsule())
                }
            }

            if !entry.available {
                Text("需要付费开发者账号签名后，小组件才能读取 App 里的车况")
                    .font(.system(size: 11)).foregroundStyle(subColor)
                    .fixedSize(horizontal: false, vertical: true)
            } else if let s = entry.snap {
                HStack(spacing: 0) {
                    stat("油量", "\(s.fuelPct)%")
                    stat("续航", "\(s.range)km")
                    if family == .systemMedium { stat("里程", "\(s.odo)km") }
                    stat("空调", s.acOn ? "\(s.acTemp)℃" : "关")
                }
                Spacer(minLength: 0)
                commands(s)
                Text("更新 \(s.time.isEmpty ? "--" : s.time)")
                    .font(.system(size: 9)).foregroundStyle(subColor)
            } else {
                Spacer()
                Text("打开「岁岁长安」同步一次车况")
                    .font(.system(size: 12)).foregroundStyle(subColor)
                Spacer()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetSurface(bgColor)
    }

    private func stat(_ k: String, _ v: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(v).font(.system(size: family == .systemSmall ? 13 : 16, weight: .bold)).lineLimit(1)
            Text(k).font(.system(size: 10)).foregroundStyle(subColor)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func commands(_ s: CarGroup.Snapshot) -> some View {
        let list: [CarCommandOption] = family == .systemSmall
            ? (s.locked ? [.unlock, .findCar] : [.lock, .findCar])
            : [.unlock, .lock, s.acOn ? .acOff : .acOn, .findCar]
        if #available(iOS 17.0, *) {
            HStack(spacing: 6) {
                ForEach(Array(list.enumerated()), id: \.offset) { item in
                    let c = item.element
                    Button(intent: ControlCarIntent(command: c)) {
                        Text(CarCommand.label(c.rawValue))
                            .font(.system(size: 11, weight: .semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                            .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

// MARK: - 小组件 2：快捷按钮（四个按钮的指令在 App 的「更多 → 小组件按钮」里配）

struct CarQuickWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "CarQuickWidget", provider: CarStatusProvider()) { entry in
            CarQuickEntryView(entry: entry)
        }
        .configurationDisplayName("快捷控车")
        .description("四个自定义按钮，点一下就下发指令（iOS 17+ 支持点按）")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct CarQuickEntryView: View {
    let entry: CarStatusEntry

    private var cmds: [CarCommandOption] {
        let list = CarGroup.commands().prefix(4)
        let opts = list.compactMap { CarCommandOption(rawValue: $0) }
        return opts.isEmpty ? [.unlock, .lock, .acOn, .findCar] : Array(opts)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text((entry.snap?.carName ?? "").isEmpty ? "快捷控车" : (entry.snap?.carName ?? ""))
                .font(.system(size: 14, weight: .bold)).lineLimit(1)
            if #available(iOS 17.0, *) {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 6) {
                    ForEach(Array(cmds.enumerated()), id: \.offset) { item in
                        let c = item.element
                        Button(intent: ControlCarIntent(command: c)) {
                            HStack(spacing: 4) {
                                Image(systemName: icon(c)).font(.system(size: 12, weight: .semibold))
                                Text(CarCommand.label(c.rawValue)).font(.system(size: 12, weight: .semibold))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(.plain)
                    }
                }
            } else {
                Text("iOS 16 只显示车况：点按控车需要 iOS 17 以上")
                    .font(.system(size: 11)).foregroundStyle(subColor)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetSurface(bgColor)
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

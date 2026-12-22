import AppIntents
import SwiftUI
import WidgetKit

struct SleepEntry: TimelineEntry {
    let date: Date
    let enabled: Bool?
}

struct SleepTimeline: TimelineProvider {
    func placeholder(in context: Context) -> SleepEntry {
        SleepEntry(date: .now, enabled: true)
    }

    func getSnapshot(in context: Context, completion: @escaping (SleepEntry) -> Void) {
        completion(SleepEntry(date: .now, enabled: PowerState.read()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SleepEntry>) -> Void) {
        let entry = SleepEntry(date: .now, enabled: PowerState.read())
        completion(Timeline(entries: [entry], policy: .after(entry.date.addingTimeInterval(900))))
    }
}

struct WidgetFace: View {
    let state: Bool?
    let wide: Bool
    @Environment(\.showsWidgetContainerBackground) private var background
    @Environment(\.widgetRenderingMode) private var mode
    private var enabled: Bool { state == true }
    private var colored: Bool { background && mode == .fullColor }

    var body: some View {
        GeometryReader { geometry in
            let unit = min(geometry.size.height, geometry.size.width)
            let pad = max(12, unit * 0.115)
            HStack(spacing: 2) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        if wide {
                            Text("깨움").font(.system(size: 13, weight: .bold, design: .rounded))
                                .foregroundStyle(colored ? Palette.accent(enabled) : .primary)
                        } else {
                            StateMark(enabled: enabled).frame(width: unit * 0.255, height: unit * 0.255)
                        }
                        Spacer()
                        if !wide { switchMark }
                    }
                    Spacer(minLength: 3)
                    Text("잠자기 방지").font(.system(size: unit*0.102, weight: .medium))
                        .opacity(0.84)
                    Text(PowerState.label(state))
                        .font(.system(size: unit*0.185, weight: .bold, design: .rounded))
                        .lineLimit(1).minimumScaleFactor(0.65)
                }
                if wide {
                    VStack(alignment: .trailing) {
                        switchMark
                        Spacer()
                        StateMark(enabled: enabled).frame(width: unit*0.47, height: unit*0.47)
                    }.frame(width: unit*0.68, alignment: .trailing)
                }
            }
            .padding(pad)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .foregroundStyle(colored ? Color.white : Color.primary)
            .contentShape(Rectangle())
        }
    }

    @ViewBuilder private var switchMark: some View {
        if state != nil {
            Capsule()
                .fill(enabled ? Palette.mint : Color.white.opacity(0.22))
                .frame(width: 36, height: 21)
                .overlay(alignment: enabled ? .trailing : .leading) {
                    Circle().fill(enabled ? Color(red: 0.09, green: 0.26, blue: 0.26) : .white)
                        .frame(width: 15, height: 15).padding(3)
                }
                .widgetAccentable()
        } else {
            Image(systemName: "exclamationmark.circle")
        }
    }
}

struct WidgetContent: View {
    let entry: SleepEntry
    @Environment(\.widgetFamily) private var family
    var body: some View {
        Group {
            if let enabled = entry.enabled {
                Button(intent: SetSleepIntent(!enabled)) {
                    WidgetFace(state: enabled, wide: family == .systemMedium)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("잠자기 방지")
                .accessibilityValue(PowerState.label(enabled))
                .accessibilityHint(enabled ? "잠자기 방지 끄기" : "잠자기 방지 켜기")
            } else {
                WidgetFace(state: nil, wide: family == .systemMedium)
            }
        }
        .containerBackground(for: .widget) { Sky(enabled: entry.enabled == true) }
    }
}

struct DesktopWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: PowerState.widgetKind, provider: SleepTimeline()) { entry in
            WidgetContent(entry: entry)
        }
        .configurationDisplayName("잠자기 방지")
        .description("위젯을 클릭해 Mac의 잠자기 방지를 켜거나 끕니다.")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}

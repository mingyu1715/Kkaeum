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
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    private var enabled: Bool { state == true }
    private var colored: Bool { background && mode == .fullColor }
    private var dark: Bool { scheme == .dark }
    private var accent: Color {
        guard colored else { return .primary }
        return dark ? Palette.accent(enabled) : Palette.ink(enabled)
    }

    var body: some View {
        GeometryReader { geometry in
            let unit = min(geometry.size.height, geometry.size.width)
            let pad = max(11, unit * 0.115)
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 0) {
                        if wide {
                            Text("깨움")
                                .font(.system(size: unit * 0.1, weight: .semibold))
                                .foregroundStyle(accent)
                                .widgetAccentable()
                        } else {
                            emblem(diameter: unit * 0.32)
                        }
                        Spacer(minLength: 4)
                        if !wide { indicator(unit: unit) }
                    }
                    Spacer(minLength: 3)
                    Text("잠자기 방지")
                        .font(.system(size: unit * 0.098, weight: .medium))
                        .opacity(contrast == .increased ? 1 : 0.82)
                    HStack(spacing: unit * 0.08) {
                        Text(PowerState.label(state))
                            .font(.system(size: unit * (wide ? 0.21 : 0.19), weight: .bold, design: .rounded))
                            .minimumScaleFactor(0.65)
                        if wide, state != nil { indicator(unit: unit) }
                    }
                    .padding(.top, 2)
                }
                if wide {
                    Spacer(minLength: 4)
                    emblem(diameter: unit * 0.68)
                        .padding(.trailing, unit * 0.04)
                }
            }
            .lineLimit(1)
            .padding(.horizontal, wide ? pad * 1.20 : pad)
            .padding(.vertical, pad)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .foregroundStyle(colored && dark ? .white : Color.primary)
            .contentShape(Rectangle())
        }
    }

    private func emblem(diameter: CGFloat) -> some View {
        StateEmblem(state: state, diameter: diameter, colored: colored)
            .widgetAccentable()
    }

    @ViewBuilder private func indicator(unit: CGFloat) -> some View {
        if state != nil {
            let length = unit * 0.255
            let height = unit * 0.145
            Capsule()
                .fill(colored && enabled ? Color(red: 0.0, green: 0.64, blue: 0.48)
                                         : Color.primary.opacity(enabled ? 0.44 : 0.21))
                .overlay(alignment: enabled ? .trailing : .leading) {
                    Circle()
                        .fill(colored ? .white : Color.primary)
                        .padding(2)
                        .shadow(color: .black.opacity(colored ? 0.16 : 0), radius: 1.5, y: 1)
                }
                .frame(width: length, height: height)
                .widgetAccentable(enabled)
                .accessibilityHidden(true)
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

import SwiftUI

enum Palette {
    static let mint = Color(red: 0.49, green: 1, blue: 0.86)
    static let lavender = Color(red: 0.82, green: 0.84, blue: 1)
    static let gold = Color(red: 1, green: 0.83, blue: 0.42)

    static func accent(_ enabled: Bool) -> Color { enabled ? mint : lavender }
    static func ink(_ enabled: Bool) -> Color {
        enabled ? Color(red: 0.01, green: 0.34, blue: 0.28) : Color(red: 0.22, green: 0.23, blue: 0.59)
    }
}

/// The system can remove this entire layer when it supplies a tinted or clear background.
struct Sky: View {
    let enabled: Bool
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    private var dark: Bool { scheme == .dark }

    private var tones: [Color] {
        if dark {
            return enabled
                ? [Color(red: 0.045, green: 0.16, blue: 0.18), Color(red: 0.06, green: 0.26, blue: 0.28),
                   Color(red: 0.12, green: 0.56, blue: 0.51)]
                : [Color(red: 0.105, green: 0.105, blue: 0.20), Color(red: 0.17, green: 0.18, blue: 0.36),
                   Color(red: 0.36, green: 0.40, blue: 0.73)]
        }
        return enabled
            ? [Color(red: 0.93, green: 0.99, blue: 0.98), Color(red: 0.84, green: 0.96, blue: 0.95),
               Color(red: 0.51, green: 0.88, blue: 0.80)]
            : [Color(red: 0.97, green: 0.97, blue: 1.0), Color(red: 0.88, green: 0.89, blue: 0.98),
               Color(red: 0.67, green: 0.70, blue: 0.96)]
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: tones, startPoint: .bottomLeading, endPoint: .topTrailing)
            if !reduceTransparency {
                GeometryReader { geometry in
                    let height = geometry.size.height
                    let width = geometry.size.width
                    ForEach(0..<2) { index in
                        let diameter = height * (index == 0 ? 1.92 : 1.4)
                        Circle()
                            .fill(LinearGradient(
                                colors: [.white.opacity(dark ? 0.10 : 0.34), .clear, .black.opacity(0.04)],
                                startPoint: .topLeading, endPoint: .bottomTrailing))
                            .overlay {
                                Circle().strokeBorder(
                                    LinearGradient(colors: [.white.opacity(0.34), .clear, .white.opacity(0.06)],
                                                   startPoint: .topLeading, endPoint: .center),
                                    lineWidth: 1)
                            }
                            .frame(width: diameter, height: diameter)
                            .position(x: width + height * (index == 0 ? 0.28 : 0.21),
                                      y: height * (index == 0 ? 1.07 : 0.91))
                    }
                }
                .mask(LinearGradient(colors: [.clear, .white.opacity(0.7), .white],
                                     startPoint: UnitPoint(x: 0.52, y: 0.6), endPoint: .trailing))
            }
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

struct StateMark: View {
    let enabled: Bool
    var colored = true
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { geometry in
            let side = min(geometry.size.width, geometry.size.height)
            Image(systemName: enabled ? "cup.and.saucer.fill" : "moon.fill")
                .resizable().scaledToFit()
                .foregroundStyle(colored ? (scheme == .dark ? Palette.accent(enabled) : Palette.ink(enabled)) : .primary)
                .frame(width: side * (enabled ? 0.91 : 0.84), height: side * 0.84)
                .position(x: side * (enabled ? 0.47 : 0.44), y: side * (enabled ? 0.63 : 0.57))
            Image(systemName: "sparkle")
                .resizable().scaledToFit()
                .foregroundStyle(colored ? (scheme == .dark ? Palette.gold : Color.orange) : .primary)
                .frame(width: side * 0.28, height: side * 0.28)
                .position(x: side * 0.82, y: side * 0.14)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

struct StateEmblem: View {
    let state: Bool?
    let diameter: CGFloat
    var colored = true
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    private var dark: Bool { scheme == .dark }
    private var enabled: Bool { state == true }

    var body: some View {
        ZStack {
            if colored && !reduceTransparency {
                Circle()
                    .fill(LinearGradient(colors: [.white.opacity(dark ? 0.22 : 0.59), .white.opacity(0.06)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                    .overlay {
                        Circle().strokeBorder(
                            LinearGradient(colors: [.white.opacity(0.76), .white.opacity(0.09), .white.opacity(0.39)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 0.9)
                    }
                    .shadow(color: .black.opacity(0.08), radius: 6, y: 3)
            } else {
                Circle().fill(Color.primary.opacity(0.1))
            }
            if state != nil {
                StateMark(enabled: enabled, colored: colored)
                    .padding(diameter * 0.22)
            } else {
                Image(systemName: "questionmark")
                    .font(.system(size: diameter * 0.42, weight: .medium))
            }
        }
        .frame(width: diameter, height: diameter)
        .accessibilityHidden(true)
    }
}

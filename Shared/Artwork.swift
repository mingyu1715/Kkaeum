import SwiftUI

enum Palette {
    static let mint = Color(red: 0.47, green: 0.98, blue: 0.84)
    static let lavender = Color(red: 0.81, green: 0.82, blue: 1)
    static let gold = Color(red: 1, green: 0.83, blue: 0.42)
    static func accent(_ enabled: Bool) -> Color { enabled ? mint : lavender }
}

struct Sky: View {
    let enabled: Bool
    var body: some View {
        ZStack {
            LinearGradient(colors: enabled
                ? [Color(red: 0.07, green: 0.28, blue: 0.29), Color(red: 0.04, green: 0.11, blue: 0.19)]
                : [Color(red: 0.23, green: 0.24, blue: 0.46), Color(red: 0.08, green: 0.09, blue: 0.22)],
                startPoint: .topLeading, endPoint: .bottomTrailing)
            Canvas { context, size in
                let radius = max(size.width, size.height)
                for index in 0..<3 {
                    let diameter = radius * (0.98 + 0.21 * Double(index))
                    let arc = CGRect(x: size.width * 1.13 - diameter / 2,
                                     y: size.height * 1.2 - diameter / 2,
                                     width: diameter, height: diameter)
                    context.stroke(Path(ellipseIn: arc), with: .color(.white.opacity(0.09)), lineWidth: 0.8)
                }
                for (x, y, r) in [(0.72, 0.48, 1.1), (0.87, 0.78, 1.5), (0.57, 0.16, 1.2),
                                  (0.64, 0.91, 0.9), (0.47, 0.36, 0.65)] {
                    let dot = CGRect(x: size.width*x, y: size.height*y, width: r*2, height: r*2)
                    context.fill(Path(ellipseIn: dot), with: .color(.white.opacity(0.5)))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

struct StateMark: View {
    let enabled: Bool
    var body: some View {
        ZStack(alignment: .topTrailing) {
            Image(systemName: enabled ? "cup.and.saucer.fill" : "moon.fill")
                .resizable().scaledToFit()
                .foregroundStyle(Palette.accent(enabled))
                .scaleEffect(enabled ? 0.87 : 1, anchor: .bottomLeading)
                .padding(.trailing, 5)
                .padding(.top, 4)
            Image(systemName: "sparkle")
                .resizable().scaledToFit()
                .foregroundStyle(Palette.gold)
                .scaleEffect(0.32, anchor: .topTrailing)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

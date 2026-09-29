import SwiftUI

enum TimeRiverTheme {
    static let ink = Color(red: 0.106, green: 0.149, blue: 0.204)
    static let inkSoft = Color(red: 0.361, green: 0.420, blue: 0.486)
    static let mint = Color(red: 0.122, green: 0.635, blue: 0.561)
    static let mintDeep = Color(red: 0.090, green: 0.494, blue: 0.439)
    static let blue = Color(red: 0.306, green: 0.561, blue: 0.753)
    static let purple = Color(red: 0.486, green: 0.420, blue: 0.702)
    static let peach = Color(red: 0.910, green: 0.584, blue: 0.431)
    static let pink = Color(red: 1.0, green: 0.435, blue: 0.612)
    static let green = Color(red: 0.455, green: 0.765, blue: 0.318)
}

extension ColorValue {
    var label: String {
        switch self {
        case .blue: "蓝色"
        case .purple: "紫色"
        case .peach: "橙色"
        case .mint: "薄荷绿"
        case .pink: "粉色"
        case .green: "绿色"
        }
    }

    var color: Color {
        switch self {
        case .blue: TimeRiverTheme.blue
        case .purple: TimeRiverTheme.purple
        case .peach: TimeRiverTheme.peach
        case .mint: TimeRiverTheme.mint
        case .pink: TimeRiverTheme.pink
        case .green: TimeRiverTheme.green
        }
    }
}

struct AuroraBackground: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase = false

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.89, green: 0.965, blue: 0.941),
                    Color(red: 0.89, green: 0.941, blue: 0.969),
                    Color(red: 0.925, green: 0.906, blue: 0.965),
                    Color(red: 0.976, green: 0.937, blue: 0.902)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Circle().fill(TimeRiverTheme.mint.opacity(0.20)).frame(width: 360, height: 360).blur(radius: 42).offset(x: phase ? -120 : 40, y: phase ? -220 : -100)
            Circle().fill(TimeRiverTheme.blue.opacity(0.17)).frame(width: 340, height: 340).blur(radius: 44).offset(x: phase ? 130 : -30, y: phase ? 30 : 150)
            Circle().fill(TimeRiverTheme.purple.opacity(0.14)).frame(width: 300, height: 300).blur(radius: 46).offset(x: phase ? 70 : -100, y: phase ? -50 : 180)
        }
        .ignoresSafeArea()
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 14).repeatForever(autoreverses: true)) { phase = true }
        }
    }
}

struct GlassSurface<Content: View>: View {
    var tint: Color = .white.opacity(0.45)
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .background(.ultraThinMaterial)
            .background(tint)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(.white.opacity(0.62), lineWidth: 1) }
            .shadow(color: TimeRiverTheme.ink.opacity(0.10), radius: 22, y: 10)
    }
}

struct SectionLabel: View {
    let title: String

    var body: some View {
        Text(title.uppercased())
            .font(.caption.weight(.bold))
            .tracking(1.2)
            .foregroundStyle(TimeRiverTheme.inkSoft)
    }
}

func formatDuration(_ seconds: TimeInterval) -> String {
    let minutes = max(0, Int(seconds / 60))
    if minutes >= 60 { return "\(minutes / 60)h \(minutes % 60)m" }
    return "\(minutes)m"
}

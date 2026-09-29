import SwiftUI
import UIKit

enum TimeRiverTheme {
    private static func adaptive(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((hex >> 16) & 255) / 255,
                green: CGFloat((hex >> 8) & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
        })
    }
    static let ink = adaptive(0x203D38, 0xE4EFEB)
    static let inkSoft = adaptive(0x677C75, 0xA4BAB1)
    static let mint = adaptive(0x237F6F, 0x65BEA6)
    static let mintDeep = adaptive(0x216C60, 0x8CD5BC)
    static let page = adaptive(0xF4F5EF, 0x14251F)
    static let surface = adaptive(0xFFFFFF, 0x20362E)
    static let inset = adaptive(0xECF1E9, 0x2C4439)
    static let button = adaptive(0x237F6F, 0x237F6F)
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
    var body: some View {
        TimeRiverTheme.page.overlay(alignment: .top) {
            RadialGradient(colors: [TimeRiverTheme.mint.opacity(0.10), .clear],
                center: .topTrailing, startRadius: 0, endRadius: 420)
        }.ignoresSafeArea()
    }
}

/// 页签切换时新页面的入场动效：淡入 ＋ 轻微上移。
///
/// 原生 `TabView` 的内容切换是系统独占的瞬时替换，无法插入容器级
/// transition。改为在页面出现的瞬间翻转 `appeared` 标记，该状态变化
/// 会跟随外层 `withAnimation` 包裹 `selection` 的事务一起动画，从而
/// 让页面切换有动效，同时保留系统对 Tab 栏（含 prominent 圆钮）的
/// 完整所有权。`onDisappear` 重置标记，保证每次切回都会重放入场。
struct RiverPageEnter: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    func body(content: Content) -> some View {
        content
            .opacity(appeared ? 1 : 0)
            .offset(y: reduceMotion ? 0 : (appeared ? 0 : 24))
            .onAppear { enter() }
            .onDisappear { appeared = false }
    }

    private func enter() {
        guard !appeared else { return }
        // 自带动画事务，不依赖外层 withAnimation(selection) 是否传导到
        // onAppear —— 那种依赖在部分系统版本上不可靠，页面会瞬时出现。
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.5)) {
            appeared = true
        }
    }
}

extension View {
    func riverPageEnter() -> some View {
        modifier(RiverPageEnter())
    }
}

struct RiverPressStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(!isEnabled ? 0.4 : configuration.isPressed ? 0.76 : 1)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
            .animation(.easeOut(duration: 0.18), value: configuration.isPressed)
    }
}

struct RiverEmptyState: View {
    let symbol: String
    let title: String
    let subtitle: String
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: symbol).font(.system(size: 26, weight: .light))
                .foregroundStyle(TimeRiverTheme.mint)
                .frame(width: 66, height: 66)
                .background(TimeRiverTheme.inset, in: RoundedRectangle(cornerRadius: 24))
            Text(title).font(.headline).foregroundStyle(TimeRiverTheme.ink)
            Text(subtitle).font(.subheadline).foregroundStyle(TimeRiverTheme.inkSoft)
                .multilineTextAlignment(.center)
        }.frame(maxWidth: .infinity).padding(.vertical, 32)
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

func timerDuration(_ seconds: TimeInterval) -> String {
    let value = max(0, Int(seconds))
    return String(format: "%02d:%02d:%02d", value / 3600, (value / 60) % 60, value % 60)
}

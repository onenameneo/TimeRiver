import SwiftUI
import UIKit

// 配色与 `ColorValue.color` 位于 Palette.swift，与实时活动 Widget 共用。

extension ColorValue {
    var label: String {
        switch self {
        case .blue: "蓝色"
        case .purple: "紫色"
        case .peach: "橙色"
        case .mint: "薄荷绿"
        case .pink: "粉色"
        case .green: "绿色"
        case .indigo: "靛蓝色"
        case .red: "红色"
        case .amber: "琥珀色"
        case .teal: "青色"
        }
    }
}

struct AuroraBackground: View {
    var body: some View {
        TimeRiverTheme.page.overlay(alignment: .top) {
            RadialGradient(colors: [TimeRiverTheme.chartBlue.opacity(0.07), .clear],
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

/// One native material behind the record panel; its content keeps stable identity.
struct RiverRecordPanelSurface: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private let shape = RoundedRectangle(cornerRadius: 32, style: .continuous)

    var body: some View {
        if reduceTransparency {
            shape.fill(TimeRiverTheme.surface)
        } else if #available(iOS 26, *) {
            Color.clear.glassEffect(.regular, in: shape)
        } else {
            shape.fill(.regularMaterial)
        }
    }
}

struct GlassSurface<Content: View>: View {
    var tint: Color = TimeRiverTheme.surface
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .background(.ultraThinMaterial)
            .background(tint)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(TimeRiverTheme.border, lineWidth: 1) }
            .shadow(color: TimeRiverTheme.shadow, radius: 16, y: 6)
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


/// 仅保存外观偏好；nil 让系统自动管理日夜切换。
enum RiverAppearance: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: Self { self }
    var title: String {
        switch self {
        case .system: "跟随系统"
        case .light: "浅色"
        case .dark: "深色"
        }
    }
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

struct RiverAppearanceMenu: View {
    @AppStorage("riverAppearance") private var appearance = RiverAppearance.system

    var body: some View {
        Menu {
            ForEach(RiverAppearance.allCases) { option in
                Button {
                    appearance = option
                } label: {
                    if appearance == option {
                        Label(option.title, systemImage: "checkmark")
                    } else {
                        Text(option.title)
                    }
                }
            }
        } label: {
            Label("外观", systemImage: "circle.lefthalf.filled")
                .labelStyle(.iconOnly)
        }
        .accessibilityLabel("外观")
        .accessibilityValue(appearance.title)
    }
}

/// Size classes determine the layout; each column uses its local available width.
/// AnyLayout keeps child state and the RealityKit scene alive when the window changes.
struct RiverColumns<Leading: View, Trailing: View>: View {
    let expanded: Bool
    var leadingFraction: CGFloat = 0.48
    let width: CGFloat
    @ViewBuilder var leading: () -> Leading
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        let gap: CGFloat = expanded ? 24 : 20
        let layout = expanded
            ? AnyLayout(HStackLayout(alignment: .top, spacing: gap))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: gap))
        layout {
            leading().frame(width: expanded ? max(0, width - gap) * leadingFraction : nil)
            trailing().frame(width: expanded ? max(0, width - gap) * (1 - leadingFraction) : nil)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}

enum RiverLayout {
    static let maximumWidth: CGFloat = 1200
    static func usesColumns(sizeClass: UserInterfaceSizeClass?, dynamicType: DynamicTypeSize) -> Bool {
        sizeClass == .regular && !dynamicType.isAccessibilitySize
    }
}

extension View {
    /// Keep detail text and record rows readable without changing their navigation container.
    func riverReadableWidth(_ maximum: CGFloat = 780) -> some View {
        frame(maxWidth: maximum)
            .frame(maxWidth: .infinity, alignment: .top)
    }
}

struct RiverAdaptiveTabs: ViewModifier {
    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 18, *) {
            content.tabViewStyle(.sidebarAdaptable)
        } else {
            content
        }
    }
}

#if DEBUG
/// Exercise native bars and content with the same preview size class and safe-area insets.
struct RiverPreviewTraits: UIViewControllerRepresentable {
    let sizeClass: UserInterfaceSizeClass?
    let insets: UIEdgeInsets

    func makeUIViewController(context: Context) -> Controller { Controller() }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.sizeClass = sizeClass
        controller.insets = insets
        DispatchQueue.main.async { [weak controller] in controller?.applyTraits() }
    }

    final class Controller: UIViewController {
        var sizeClass: UserInterfaceSizeClass?
        var insets: UIEdgeInsets = .zero
        private var appliedSizeClass: UIUserInterfaceSizeClass?
        override func loadView() {
            view = UIView()
            view.isUserInteractionEnabled = false
            view.backgroundColor = .clear
        }
        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            applyTraits()
        }
        func applyTraits() {
            guard let root = view.window?.rootViewController else { return }
            if root.additionalSafeAreaInsets != insets { root.additionalSafeAreaInsets = insets }
            if let sizeClass {
                let native: UIUserInterfaceSizeClass = sizeClass == .compact ? .compact : .regular
                if appliedSizeClass != native {
                    root.traitOverrides.horizontalSizeClass = native
                    appliedSizeClass = native
                    root.updateTraitsIfNeeded()
                }
            } else if appliedSizeClass != nil {
                root.traitOverrides.remove(UITraitHorizontalSizeClass.self)
                appliedSizeClass = nil
            }
        }
    }
}
#endif

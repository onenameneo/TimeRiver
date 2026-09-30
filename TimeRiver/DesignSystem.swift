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


/// Read the public source-item geometry, without relying on tab-bar subviews or screen ratios.
@available(iOS 27, *)
struct RiverTabActionFrameReader: UIViewControllerRepresentable {
    let onChange: (CGRect) -> Void

    func makeUIViewController(context: Context) -> FrameReaderController {
        FrameReaderController(onChange: onChange)
    }

    func updateUIViewController(_ controller: FrameReaderController, context: Context) {
        controller.onChange = onChange
        controller.scheduleRead()
    }

    final class FrameReaderController: UIViewController {
        var onChange: (CGRect) -> Void
        private var readScheduled = false
        init(onChange: @escaping (CGRect) -> Void) {
            self.onChange = onChange
            super.init(nibName: nil, bundle: nil)
        }
        required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
        override func loadView() {
            view = UIView()
            view.isUserInteractionEnabled = false
            view.backgroundColor = .clear
        }
        override func viewDidAppear(_ animated: Bool) { super.viewDidAppear(animated); scheduleRead() }
        override func viewDidLayoutSubviews() { super.viewDidLayoutSubviews(); scheduleRead() }
        func scheduleRead() {
            guard !readScheduled else { return }
            readScheduled = true
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.readScheduled = false
                guard let window = self.view.window,
                      let tab = self.tabBarController?.tabs.first(where: {
                          $0.title == "开始记录" || $0.title == "结束并保存"
                      }) else { return }
                guard let frame = tab.frame(in: window), frame.width > 0, frame.height > 0 else { return }
                self.onChange(frame)
            }
        }
    }
}

/// A non-presenting overlay preserves the underlying page and RealityKit scene lifetimes.
@available(iOS 27, *)
struct RiverRecordOverlay: View {
    @Binding var isPresented: Bool
    let sourceFrame: CGRect
    let onStarted: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var panelHeight: CGFloat = 500
    @AccessibilityFocusState private var menuFocused: Bool

    var body: some View {
        GeometryReader { geometry in
            let global = geometry.frame(in: .global)
            let source = sourceFrame.offsetBy(dx: -global.minX, dy: -global.minY)
            let width = min(340, max(0, geometry.size.width - 24))
            let availableHeight = max(180, min(570, source.minY - 24))
            let height = min(panelHeight, availableHeight)
            let left = max(12, min(source.maxX - width, geometry.size.width - width - 12))
            let top = max(12, source.minY - height - 12)
            let target = CGRect(x: left, y: top, width: width, height: height)
            ZStack(alignment: .topLeading) {
                if isPresented {
                    TimeRiverTheme.scrim
                        .ignoresSafeArea()
                        .contentShape(Rectangle())
                        .onTapGesture { isPresented = false }
                        .accessibilityHidden(true)
                        .transition(.opacity)
                    TimerStartMenu(onClose: { isPresented = false }, onStarted: onStarted,
                        maximumHeight: availableHeight)
                        .frame(width: width)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { panelHeight = $0 }
                        .background { RiverRecordPanelSurface() }
                        .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
                        .accessibilityAddTraits(.isModal)
                        .accessibilityFocused($menuFocused)
                        .accessibilityAction(.escape) { isPresented = false }
                        .transition(reduceMotion ? .opacity : .modifier(
                            active: RiverMenuOriginTransform(scaleX: source.width / width,
                                scaleY: source.height / height,
                                offset: CGSize(width: source.midX - target.midX, height: source.midY - target.midY), opacity: 0),
                            identity: RiverMenuOriginTransform(scaleX: 1, scaleY: 1, offset: .zero, opacity: 1)))
                        .position(x: target.midX, y: target.midY)
                }
            }
            .animation(reduceMotion ? .easeOut(duration: 0.15) : .spring(response: isPresented ? 0.44 : 0.38, dampingFraction: 0.72), value: isPresented)
            .animation(reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.86), value: panelHeight)
            .onChange(of: isPresented) { _, expanded in menuFocused = expanded }
        }
        .allowsHitTesting(isPresented)
    }
}

private struct RiverMenuOriginTransform: ViewModifier {
    let scaleX: CGFloat
    let scaleY: CGFloat
    let offset: CGSize
    let opacity: Double

    func body(content: Content) -> some View {
        content
            .scaleEffect(x: scaleX, y: scaleY)
            .offset(offset)
            .opacity(opacity)
    }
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
            Image(systemName: "circle.lefthalf.filled")
                .font(.system(size: 18, weight: .medium))
                .frame(width: 46, height: 46)
                .background(TimeRiverTheme.surface.opacity(0.8), in: Circle())
        }
        .accessibilityLabel("外观")
        .accessibilityValue(appearance.title)
    }
}

/// Window width, including a sidebar's consumed space, determines the content layout.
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
    static func usesColumns(width: CGFloat, dynamicType: DynamicTypeSize) -> Bool {
        width >= 700 && !dynamicType.isAccessibilitySize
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

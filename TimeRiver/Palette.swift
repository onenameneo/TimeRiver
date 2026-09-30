import SwiftUI
import UIKit

/// App 与实时活动 Widget 共用的配色。这个文件同时属于两个 target，
/// 只依赖 SwiftUI／UIKit，因此 Widget 不必引入 SwiftData 与页面代码。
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

/// 分类颜色的可存储形式。放在共享文件里，实时活动按原始值还原分类色。
enum ColorValue: String, Codable, CaseIterable, Identifiable {
    case blue, purple, peach, mint, pink, green
    var id: Self { self }
}

extension ColorValue {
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

    /// 灵动岛永远是深色底，浅色模式那组分类色放上去会发闷，所以
    /// 单独给一组亮色。
    var onDarkColor: Color {
        switch self {
        case .blue: Color(red: 0.478, green: 0.714, blue: 0.890)
        case .purple: Color(red: 0.643, green: 0.573, blue: 0.867)
        case .peach: Color(red: 0.965, green: 0.702, blue: 0.549)
        case .mint: Color(red: 0.396, green: 0.745, blue: 0.651)
        case .pink: Color(red: 1.0, green: 0.573, blue: 0.714)
        case .green: Color(red: 0.588, green: 0.839, blue: 0.478)
        }
    }
}

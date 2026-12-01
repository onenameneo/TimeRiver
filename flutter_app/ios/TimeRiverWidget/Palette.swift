import SwiftUI

/// 锁屏卡片与灵动岛保持夜色表面，不受 App 内外观覆盖影响。
enum TimeRiverTheme {
    private static func rgb(_ hex: UInt32) -> Color {
        Color(
            red: Double((hex >> 16) & 255) / 255,
            green: Double((hex >> 8) & 255) / 255,
            blue: Double(hex & 255) / 255
        )
    }

    static let activityBackground = rgb(0x171F23)
    static let activityInk = rgb(0xDFE8E5)
    static let activitySecondary = rgb(0xAABDB7)
    static let activityControl = rgb(0x344347)
}

/// 分类颜色的可存储形式；实时活动按原始值还原深色底上的分类色。
enum ColorValue: String {
    case blue, purple, peach, mint, pink, green, indigo, red, amber, teal

    var onDarkColor: Color {
        let hex: UInt32 = switch self {
        case .blue: 0x8DCBFF
        case .purple: 0xCBB0FF
        case .peach: 0xFFBD88
        case .mint: 0x65DCC3
        case .pink: 0xFFABCE
        case .green: 0xB9DE85
        case .indigo: 0xB1C1FF
        case .red: 0xFFAAA9
        case .amber: 0xF8CF78
        case .teal: 0x7CDCE8
        }
        return Color(
            red: Double((hex >> 16) & 255) / 255,
            green: Double((hex >> 8) & 255) / 255,
            blue: Double(hex & 255) / 255
        )
    }
}

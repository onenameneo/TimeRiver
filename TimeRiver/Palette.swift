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
    // 清透的冷白表面、墨蓝文字与青绿重点色；夜间保留清晰的蓝色层次。
    static let ink = adaptive(0x193448, 0xEEF7FB)
    static let inkSoft = adaptive(0x536B7C, 0xB7CBD7)
    static let mint = adaptive(0x087568, 0x65DCC3)
    static let mintDeep = adaptive(0x086457, 0x8AE8D2)
    static let page = adaptive(0xF5FAFC, 0x101F2B)
    static let surface = adaptive(0xFFFFFF, 0x192D3B)
    static let inset = adaptive(0xE8F1F5, 0x243E4D)
    static let accentSurface = adaptive(0xDCF4ED, 0x173F3A)
    static let button = adaptive(0x087568, 0x65DCC3)
    static let onButton = adaptive(0xFFFFFF, 0x092E2A)
    static let border = adaptive(0xD6E5EC, 0x3B586B)
    static let shadow = adaptive(0x183D55, 0x000A12).opacity(0.07)
    static let scrim = adaptive(0x193448, 0x050D16).opacity(0.18)
    static let blue = adaptive(0x2166AD, 0x8DCBFF)
    static let purple = adaptive(0x7951B0, 0xCBB0FF)
    static let peach = adaptive(0xA0521D, 0xFFBD88)
    static let pink = adaptive(0xAD416A, 0xFFABCE)
    static let green = adaptive(0x457322, 0xB9DE85)
    static let indigo = adaptive(0x4F59B8, 0xB1C1FF)
    static let red = adaptive(0xB33E43, 0xFFAAA9)
    static let amber = adaptive(0x8B6010, 0xF8CF78)
    static let teal = adaptive(0x0B7184, 0x7CDCE8)

    // 图表色用于色块与图例，亮度高于分类文字色。
    static let chartBlue = adaptive(0x3898E0, 0x69BBF5)
    static let chartPurple = adaptive(0x9569D5, 0xB593F0)
    static let chartPeach = adaptive(0xEB9749, 0xF6B16E)
    static let chartMint = adaptive(0x24AE91, 0x58D2B5)
    static let chartPink = adaptive(0xDB6898, 0xF095BA)
    static let chartGreen = adaptive(0x85B845, 0xA9D56B)
    static let chartIndigo = adaptive(0x727DDD, 0x9DAAF5)
    static let chartRed = adaptive(0xDC6966, 0xF0938F)
    static let chartAmber = adaptive(0xD9A22E, 0xEFBE5B)
    static let chartTeal = adaptive(0x26A6B8, 0x62CCDA)

    // 锁屏卡片与灵动岛保持夜色表面，不受 App 内外观覆盖影响。
    static let activityBackground = adaptive(0x171F23, 0x171F23)
    static let activityInk = adaptive(0xDFE8E5, 0xDFE8E5)
    static let activitySecondary = adaptive(0xAABDB7, 0xAABDB7)
    static let activityControl = adaptive(0x344347, 0x344347)
}

/// 分类颜色的可存储形式。放在共享文件里，实时活动按原始值还原分类色。
enum ColorValue: String, Codable, CaseIterable, Identifiable {
    case blue, purple, peach, mint, pink, green, indigo, red, amber, teal
    var id: Self { self }
}

extension ColorValue {
    var chartColor: Color {
        switch self {
        case .blue: TimeRiverTheme.chartBlue
        case .purple: TimeRiverTheme.chartPurple
        case .peach: TimeRiverTheme.chartPeach
        case .mint: TimeRiverTheme.chartMint
        case .pink: TimeRiverTheme.chartPink
        case .green: TimeRiverTheme.chartGreen
        case .indigo: TimeRiverTheme.chartIndigo
        case .red: TimeRiverTheme.chartRed
        case .amber: TimeRiverTheme.chartAmber
        case .teal: TimeRiverTheme.chartTeal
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
        case .indigo: TimeRiverTheme.indigo
        case .red: TimeRiverTheme.red
        case .amber: TimeRiverTheme.amber
        case .teal: TimeRiverTheme.teal
        }
    }

    /// 灵动岛永远是深色底，浅色模式那组分类色放上去会发闷，所以
    /// 单独给一组亮色。
    var onDarkColor: Color {
        switch self {
        case .blue: TimeRiverTheme.blue.resolvedForNight
        case .purple: TimeRiverTheme.purple.resolvedForNight
        case .peach: TimeRiverTheme.peach.resolvedForNight
        case .mint: TimeRiverTheme.mint.resolvedForNight
        case .pink: TimeRiverTheme.pink.resolvedForNight
        case .green: TimeRiverTheme.green.resolvedForNight
        case .indigo: TimeRiverTheme.indigo.resolvedForNight
        case .red: TimeRiverTheme.red.resolvedForNight
        case .amber: TimeRiverTheme.amber.resolvedForNight
        case .teal: TimeRiverTheme.teal.resolvedForNight
        }
    }
}

private extension Color {
    var resolvedForNight: Color {
        Color(uiColor: UIColor(self).resolvedColor(with: UITraitCollection(userInterfaceStyle: .dark)))
    }
}

import SwiftUI
import UIKit

enum AccessibleWebTheme {
    static var pair: LocalDocumentColorTheme? {
        LocalDocumentColorTheme.homeTheme(id: UserDefaults.standard.string(forKey: LocalDocumentColorTheme.homePreferenceKey) ?? LocalDocumentColorTheme.defaultHomeID)
    }
    static var colors: RatioExperience {
        RatioExperience(homeSwatch: pair.map(VisionCraftSelectionSwatch.init(theme:)))
    }
    static func hex(_ color: Color) -> String {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(color).getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "#%02X%02X%02X", Int((r * 255).rounded()), Int((g * 255).rounded()), Int((b * 255).rounded()))
    }
    static var script: String {
        let theme = colors
        let custom = theme.homeSwatch != nil
        let scheme = custom && UIColor(theme.background).isLightMediaBackground ? "light" : "dark"
        return "window.__rivoWebTheme = {bg:'\(hex(theme.background))',surface:'\(hex(theme.surface))',text:'\(hex(theme.text))',edge:'\(hex(theme.outline))',link:'\(hex(theme.accent))',primary:'\(hex(theme.magnifier))',scheme:'\(scheme)',custom:\(custom)};\n"
    }
}

private extension UIColor {
    var isLightMediaBackground: Bool {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)
        func linear(_ v: CGFloat) -> CGFloat { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b) > 0.179
    }
}

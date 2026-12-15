import SwiftUI
import UIKit

extension LocalDocumentColorTheme {
    static let homePreferenceKey = "home.colorPair.v1"
    static let defaultHomeID = "default"

    var paletteID: String { String(format: "%06X-%06X", backgroundHex, foregroundHex) }

    static let indexByPaletteID = Dictionary(uniqueKeysWithValues: all.enumerated().map { ($0.element.paletteID, $0.offset) })

    static func sharedIndex(for id: String) -> Int {
        indexByPaletteID[id] ?? 0
    }

    static func homeTheme(id: String) -> Self? {
        indexByPaletteID[id].map { all[$0] }
    }
}

/// Resolved by semantic colors in the home, settings and text viewer controls.
nonisolated enum HomeColorTrait: UITraitDefinition, UITraitBridgedEnvironmentKey {
    static let defaultValue = -1
    static let affectsColorAppearance = true

    static func read(from traitCollection: UITraitCollection) -> Int {
        traitCollection[Self.self]
    }

    static func write(to mutableTraits: inout UIMutableTraits, value: Int) {
        mutableTraits[Self.self] = value
    }
}

extension EnvironmentValues {
    var homeColorIndex: Int {
        get { self[HomeColorTrait.self] }
        set { self[HomeColorTrait.self] = newValue }
    }
}

private struct HomeColorPreference: ViewModifier {
    let enabled: Bool
    @AppStorage(LocalDocumentColorTheme.homePreferenceKey) private var id = LocalDocumentColorTheme.defaultHomeID

    func body(content: Content) -> some View {
        content.environment(\.homeColorIndex, enabled ? (LocalDocumentColorTheme.indexByPaletteID[id] ?? -1) : -1)
    }
}

extension View {
    func homeColorPreference(enabled: Bool = true) -> some View { modifier(HomeColorPreference(enabled: enabled)) }
}

private nonisolated struct HomeColorTones {
    let decoration: UInt32
    let gradientStart: UInt32
    let hint: UInt32
    let track: UInt32

    init(_ theme: LocalDocumentColorTheme) {
        let bg = UInt32(theme.backgroundHex)
        let fg = UInt32(theme.foregroundHex)
        func tone(_ amount: Double) -> UInt32 {
            func channel(_ shift: Int) -> UInt32 {
                let base = Double((bg >> shift) & 255)
                let ink = Double((fg >> shift) & 255)
                return UInt32((base + (ink - base) * amount).rounded()) << shift
            }
            return channel(16) | channel(8) | channel(0)
        }
        func luminance(_ rgb: UInt32) -> Double {
            func linear(_ shift: Int) -> Double {
                let value = Double((rgb >> shift) & 255) / 255
                return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * linear(16) + 0.7152 * linear(8) + 0.0722 * linear(0)
        }
        func contrast(_ a: UInt32, _ b: UInt32) -> Double {
            let x = luminance(a), y = luminance(b)
            return (max(x, y) + 0.05) / (min(x, y) + 0.05)
        }
        decoration = tone(0.18)
        let start = [0.07, 0.035, 0].map(tone).first { contrast($0, fg) >= 4.5 } ?? bg
        gradientStart = start
        track = [0.45, 0.55, 0.65, 0.75, 0.85, 1].map(tone).first { contrast($0, bg) >= 3 } ?? fg
        hint = [0.72, 0.82, 0.92, 1].map(tone).first { contrast($0, start) >= 4.5 } ?? fg
    }
}

nonisolated enum HomeColorRole {
    case background, foreground, decoration, gradientStart, hint, track

    private static let tones = LocalDocumentColorTheme.all.map(HomeColorTones.init)

    /// Keep the original media colors in both system appearances when no pair is active.
    func media(_ original: UInt32, opacity: CGFloat = 1) -> Color {
        color(light: original, dark: original, defaultOpacity: opacity)
    }

    func color(light: UInt32, dark: UInt32, defaultOpacity: CGFloat = 1) -> Color {
        Color(uiColor: UIColor { traits in
            let index = traits[HomeColorTrait.self]
            if LocalDocumentColorTheme.all.indices.contains(index) {
                let pair = LocalDocumentColorTheme.all[index]
                let value: UInt32 = switch self {
                case .background: UInt32(pair.backgroundHex)
                case .foreground: UInt32(pair.foregroundHex)
                case .decoration: Self.tones[index].decoration
                case .gradientStart: Self.tones[index].gradientStart
                case .hint: Self.tones[index].hint
                case .track: Self.tones[index].track
                }
                return UIColor(hex: value)
            }
            return UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light).withAlphaComponent(defaultOpacity)
        })
    }
}

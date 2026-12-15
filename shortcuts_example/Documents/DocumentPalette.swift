import SwiftUI
import UIKit

// Only presentation uses these colours. Document styles and exported pages keep their own RGB values.
nonisolated enum DocumentPalette {
    static func theme(_ index: Int) -> LocalDocumentColorTheme? {
        LocalDocumentColorTheme.all.indices.contains(index) ? LocalDocumentColorTheme.all[index] : nil
    }

    static func contrasting(_ preferred: Int, against surface: Int, minimum: Double = 4.5) -> Int {
        let a = luminance(preferred), b = luminance(surface)
        if (max(a, b) + 0.05) / (min(a, b) + 0.05) >= minimum { return preferred }
        return b > 0.179 ? 0 : 0xFFFFFF
    }

    private static func luminance(_ rgb: Int) -> Double {
        func linear(_ shift: Int) -> Double {
            let value = Double(rgb >> shift & 255) / 255
            return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(16) + 0.7152 * linear(8) + 0.0722 * linear(0)
    }

    static func scheme(_ index: Int) -> ColorScheme? {
        theme(index).map { luminance($0.backgroundHex) > 0.179 ? .light : .dark }
    }

    static func color(_ fallback: UIColor, background: Bool = false) -> UIColor {
        UIColor { traits in
            guard let pair = theme(traits[HomeColorTrait.self]) else { return fallback.resolvedColor(with: traits) }
            return UIColor(hex: UInt32(background ? pair.backgroundHex : pair.foregroundHex))
        }
    }

    // White paper is independent of the app surface. A light foreground can disappear on it.
    static func paperInk(_ fallback: UIColor) -> UIColor {
        UIColor { traits in
            guard let pair = theme(traits[HomeColorTrait.self]) else { return fallback.resolvedColor(with: traits) }
            let ink = luminance(pair.foregroundHex) <= 0.3 ? pair.foregroundHex : pair.backgroundHex
            return UIColor(hex: UInt32(contrasting(ink, against: 0xFFFFFF, minimum: 3)))
        }
    }
}

extension Color {
    static let documentSelection = HomeColorRole.gradientStart.color(light: 0x283546, dark: 0xF0F4FA, defaultOpacity: 0.13)
    static let documentVoiceIcon = Color(uiColor: DocumentPalette.color(.white, background: true))
    static let documentAccent = Color(uiColor: DocumentPalette.color(UIColor(.accentColor)))
    static let documentLabel = Color(uiColor: DocumentPalette.color(.label))
    static let documentWarning = Color(uiColor: DocumentPalette.color(.systemRed))
    static let documentReference = Color(uiColor: DocumentPalette.color(.systemPurple))
    static let documentPaperInk = Color(uiColor: DocumentPalette.paperInk(UIColor(.accentColor)))
}

struct DocumentSecondary: ShapeStyle {
    func resolve(in environment: EnvironmentValues) -> AnyShapeStyle {
        environment.homeColorIndex >= 0 ? AnyShapeStyle(VisionCraftUI.secondaryText) : AnyShapeStyle(.secondary)
    }
}

struct DocumentMaterial: ShapeStyle {
    func resolve(in environment: EnvironmentValues) -> AnyShapeStyle {
        environment.homeColorIndex >= 0 ? AnyShapeStyle(VisionCraftUI.surface) : AnyShapeStyle(.regularMaterial)
    }
}

private struct DocumentAppearance: ViewModifier {
    @Environment(\.homeColorIndex) private var index
    @Environment(\.colorScheme) private var systemScheme

    func body(content: Content) -> some View {
        let scheme = DocumentPalette.scheme(index)
        content
            .foregroundStyle(index >= 0 ? AnyShapeStyle(VisionCraftUI.primaryText) : AnyShapeStyle(.primary))
            .tint(index >= 0 ? VisionCraftUI.primary : nil)
            .background(index >= 0 ? VisionCraftUI.background.ignoresSafeArea() : nil)
            .toolbarColorScheme(scheme, for: .navigationBar)
            .environment(\.colorScheme, scheme ?? systemScheme)
    }
}

extension View {
    func documentColorPreference() -> some View {
        modifier(DocumentAppearance()).homeColorPreference()
    }
}

// Apply the same treatment to each sheet's actual rows, including nested form sections.
private struct DocumentRows: ViewModifier {
    @Environment(\.homeColorIndex) private var index
    func body(content: Content) -> some View {
        content
            .listRowBackground(index >= 0 ? VisionCraftUI.surface : nil)
            .listRowSeparatorTint(index >= 0 ? VisionCraftUI.outline : nil)
    }
}

struct DocumentForm<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        Form { content.modifier(DocumentRows()) }
            .documentListAppearance()
    }
}

struct DocumentList<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        List { content.modifier(DocumentRows()) }
            .documentListAppearance()
    }
}

private struct DocumentListAppearance: ViewModifier {
    @Environment(\.homeColorIndex) private var index
    func body(content: Content) -> some View {
        content
            .scrollContentBackground(index >= 0 ? .hidden : .automatic)
            .toolbarBackground(index >= 0 ? VisionCraftUI.background : Color.clear, for: .navigationBar)
            .toolbarBackground(index >= 0 ? .visible : .automatic, for: .navigationBar)
            .modifier(DocumentAppearance())
    }
}

extension View {
    func documentRowAppearance() -> some View { modifier(DocumentRows()) }
    func documentListAppearance() -> some View { modifier(DocumentListAppearance()) }
}

private struct DocumentEditorSurface: ViewModifier {
    @Environment(\.homeColorIndex) private var index
    func body(content: Content) -> some View {
        content
            .scrollContentBackground(index >= 0 ? .hidden : .automatic)
            .background(index >= 0 ? VisionCraftUI.background : nil)
    }
}

private struct DocumentTextField: ViewModifier {
    @Environment(\.homeColorIndex) private var index
    func body(content: Content) -> some View {
        if index >= 0 {
            content
                .textFieldStyle(.plain)
                .foregroundStyle(VisionCraftUI.primaryText)
                .padding(8)
                .background(VisionCraftUI.surface)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(VisionCraftUI.outline))
        } else {
            content.textFieldStyle(.roundedBorder)
        }
    }
}

extension View {
    func documentEditorSurface() -> some View { modifier(DocumentEditorSurface()) }
    func documentTextField() -> some View { modifier(DocumentTextField()) }
}

private struct DocumentPrimaryButton: ViewModifier {
    @Environment(\.homeColorIndex) private var index
    func body(content: Content) -> some View {
        if index >= 0 {
            content.buttonStyle(.borderedProminent)
                .tint(VisionCraftUI.primary)
                .foregroundStyle(VisionCraftUI.background)
        } else {
            content.buttonStyle(.borderedProminent)
        }
    }
}

extension View {
    func documentPrimaryButton() -> some View { modifier(DocumentPrimaryButton()) }
}

struct DocumentModePicker<Mode: Hashable>: View {
    @Environment(\.homeColorIndex) private var index
    let label: LocalizedStringKey
    @Binding var selection: Mode
    let modes: [Mode]
    let title: (Mode) -> String

    var body: some View {
        if index < 0 {
            Picker(label, selection: $selection) {
                ForEach(modes, id: \.self) { mode in Text(title(mode)).tag(mode) }
            }
            .pickerStyle(.segmented)
        } else {
            HStack(spacing: 0) {
                ForEach(modes, id: \.self) { mode in
                    let active = selection == mode
                    Button { selection = mode } label: {
                        Text(title(mode))
                            .font(.subheadline.weight(active ? .semibold : .regular))
                            .foregroundStyle(active ? VisionCraftUI.background : VisionCraftUI.primary)
                            .frame(maxWidth: .infinity, minHeight: 48)
                            .background(active ? VisionCraftUI.primary : VisionCraftUI.background, in: Capsule())
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(active ? .isSelected : [])
                }
            }
            .overlay(Capsule().strokeBorder(VisionCraftUI.outline))
            .accessibilityElement(children: .contain)
            .accessibilityLabel(label)
        }
    }
}

import SwiftUI
import UIKit

private struct CategoryLauncherShortcutPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .overlay {
                RoundedRectangle(cornerRadius: 7)
                    .fill(VisionCraftHomeUI.launcherPosterText.opacity(configuration.isPressed ? 0.08 : 0))
                    .allowsHitTesting(false)
            }
    }
}

struct CategoryLauncherShortcuts: View {
    @Environment(\.homeColorIndex) private var homeColorIndex
    let shortcuts: [VisionCraftActionItem]
    let artworkName: (String) -> String?
    let cellWidth: CGFloat
    let rowHeight: CGFloat
    let onSelected: (String) -> Void
    let onSettings: () -> Void
    let readingFocus: AccessibilityFocusState<String?>.Binding
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let rule = homeColorIndex >= 0 ? VisionCraftHomeUI.text : Color(visionCraftHex: colorScheme == .dark ? 0x54685D : 0xAEB8A9)
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 0), GridItem(.flexible(), spacing: 0)], spacing: 0) {
            ForEach(Array(shortcuts.enumerated()), id: \.element.id) { index, item in
                CategoryLauncherShortcutButton(item: item, artName: artworkName(item.id),
                    cellSize: CGSize(width: cellWidth, height: rowHeight), onSelected: onSelected,
                    onSettings: onSettings, readingFocus: readingFocus)
                    .overlay(alignment: .trailing) {
                        if index.isMultiple(of: 2), index + 1 < shortcuts.count {
                            rule.frame(width: 1).allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                    .overlay(alignment: .bottom) {
                        if index / 2 < (shortcuts.count - 1) / 2 {
                            rule.frame(height: 1).allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
            }
        }
    }
}

private func categoryLauncherTileShape(cellSide: CGFloat) -> RoundedRectangle {
    RoundedRectangle(cornerRadius: cellSide * 0.11)
}

struct CategoryLauncherTools: View {
    @Environment(\.homeColorIndex) private var homeColorIndex
    @Environment(\.colorScheme) private var colorScheme
    let cellSide: CGFloat
    let onAllApps: () -> Void
    let onSettings: () -> Void
    let readingFocus: AccessibilityFocusState<String?>.Binding

    var body: some View {
        let shape = categoryLauncherTileShape(cellSide: cellSide)
        let dark = colorScheme == .dark
        let fill = homeColorIndex >= 0 || dark ? VisionCraftHomeUI.launcherPosterTile : Color(visionCraftHex: 0xF4F5ED)
        let outline = homeColorIndex >= 0 ? VisionCraftHomeUI.text : dark ? VisionCraftHomeUI.launcherPosterText.opacity(0.58) : Color(visionCraftHex: 0x768577)
        HStack(spacing: 8) {
            CategoryLauncherShortcutButton(
                item: VisionCraftActionItem(id: "all-apps", icon: "square.grid.3x3.fill", title: "전체 앱·기능",
                    description: "", action: onAllApps),
                artName: nil, onSelected: { _ in }, onSettings: onSettings, readingFocus: readingFocus)
            CategoryLauncherShortcutButton(
                item: VisionCraftActionItem(id: "settings", icon: "gearshape", title: "설정",
                    description: "", action: onSettings),
                artName: nil, onSelected: { _ in }, onSettings: onSettings, readingFocus: readingFocus)
        }
        .background(fill, in: shape)
        .clipShape(shape)
        .overlay {
            ZStack {
                shape.strokeBorder(outline, lineWidth: 1.5)
                Rectangle()
                    .fill(homeColorIndex >= 0 || dark ? VisionCraftHomeUI.launcherPosterOutline : Color(visionCraftHex: 0x93A193))
                    .frame(width: 1, height: 28)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
    }
}

private struct CategoryLauncherShortcutButton: View {
    @Environment(\.homeColorIndex) private var homeColorIndex
    let item: VisionCraftActionItem
    let artName: String?
    var cellSize: CGSize? = nil
    let onSelected: (String) -> Void
    let onSettings: () -> Void
    let readingFocus: AccessibilityFocusState<String?>.Binding

    var body: some View {
        let open = {
            onSelected(item.id)
            item.action()
        }
        Button(action: open) {
            Group {
                if let cellSize {
                    let cellSide = min(cellSize.width, cellSize.height)
                    ViewThatFits(in: [.horizontal, .vertical]) {
                        tileTitle(26).fixedSize(horizontal: item.id == "listening", vertical: true)
                        tileTitle(22).fixedSize(horizontal: item.id == "listening", vertical: true)
                        tileTitle(18)
                    }
                    .padding(.leading, cellSide * 0.09)
                    .padding(.trailing, cellSide * 0.03)
                    .padding(.top, cellSize.height * 0.10)
                    .frame(width: cellSize.width, height: cellSize.height, alignment: .topLeading)
                    .background(alignment: .bottomTrailing) {
                        if homeColorIndex >= 0 {
                            Group {
                                if let artName {
                                    VisionCraftActionArtwork(name: artName, applyTone: false)
                                } else {
                                    Image(systemName: item.icon).resizable().scaledToFit()
                                        .symbolRenderingMode(.monochrome)
                                }
                            }
                                .frame(width: cellSide * 0.39, height: cellSize.height * 0.36)
                                .padding(.trailing, cellSide * 0.06)
                                .padding(.bottom, cellSize.height * 0.04)
                                .accessibilityHidden(true)
                        } else if let artName {
                            Image(decorative: artName).resizable().scaledToFit()
                                .frame(width: cellSide * 0.57, height: cellSide * 0.57)
                                .opacity(0.33)
                                .offset(x: cellSide * 0.02, y: cellSide * 0.05)
                        }
                    }
                    .clipped()
                    .accessibilityLabel(Text(AppLocalization.string(item.title)))
                } else {
                    Image(systemName: item.icon).resizable().scaledToFit()
                        .frame(width: 30, height: 30)
                        .frame(width: 56, height: 56)
                        .accessibilityLabel(Text(AppLocalization.string(item.title)))
                }
            }
            .foregroundStyle(VisionCraftHomeUI.launcherPosterText)
            .contentShape(Rectangle())
        }
        .modifier(LauncherPosterLongPress(onTap: open, onLongPress: onSettings))
        .buttonStyle(CategoryLauncherShortcutPressStyle())
        .accessibilityFocused(readingFocus, equals: item.id)
    }

    private func tileTitle(_ size: CGFloat) -> some View {
        Text(AppLocalization.string(item.id == "listening" ? "launcher.radio.tile.title" : item.title))
            .visionCraftAndroidText(size, weight: .bold, relativeTo: .headline)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct LauncherPosterLongPress: ViewModifier {
    let onTap: () -> Void
    let onLongPress: (() -> Void)?

    func body(content: Content) -> some View {
        if let onLongPress {
            content.launcherLongPress(onTap: onTap, onLongPress: onLongPress)
                .accessibilityAction(named: Text("설정"), onLongPress)
        } else {
            content
        }
    }
}

extension View {
    /// Physical taps and holds use an exclusive gesture. Button activation remains available to assistive input.
    func launcherLongPress(onTap: @escaping () -> Void, onLongPress: @escaping () -> Void) -> some View {
        highPriorityGesture(LongPressGesture().exclusively(before: TapGesture()).onEnded { result in
            switch result {
            case .first: onLongPress()
            case .second: onTap()
            }
        })
    }

    func launcherHomeSwipe(
        height: CGFloat,
        enabled: Bool = true,
        onCatalog: @escaping () -> Void,
        onTurn: ((Int) -> Void)? = nil
    ) -> some View {
        simultaneousGesture(
            DragGesture(minimumDistance: 22).onEnded { value in
                let dx = value.translation.width
                let dy = value.translation.height
                let bottom = height <= 60 ? 0 : height - min(120, height * 0.32)
                if value.startLocation.y >= bottom, dy < -44, -dy > abs(dx) * 1.5 {
                    onCatalog()
                } else if abs(dx) > max(44, abs(dy) * 1.5) {
                    onTurn?(dx < 0 ? 1 : -1)
                }
            }, including: enabled ? .all : .none
        )
    }
}

import CoreText
import Foundation
import SwiftUI
import UniformTypeIdentifiers
import UIKit

nonisolated struct LocalDocumentAppearance:
    Codable,
    Equatable,
    Sendable
{
    var fontLevel: Int
    var lineHeightLevel: Int
    var colorIndex: Int
    var showsLineSeparators: Bool
    var usesSingleLineInLandscape: Bool

    static let defaultValue =
        LocalDocumentAppearance(
            fontLevel: 5,
            lineHeightLevel: 5,
            colorIndex: 0,
            showsLineSeparators: false,
            usesSingleLineInLandscape:
                false
        )

    init(
        fontLevel: Int,
        lineHeightLevel: Int,
        colorIndex: Int,
        showsLineSeparators: Bool,
        usesSingleLineInLandscape:
            Bool = false
    ) {
        self.fontLevel = fontLevel
        self.lineHeightLevel =
            lineHeightLevel
        self.colorIndex = colorIndex
        self.showsLineSeparators =
            showsLineSeparators
        self.usesSingleLineInLandscape =
            usesSingleLineInLandscape
    }

    private enum CodingKeys:
        String,
        CodingKey
    {
        case fontLevel
        case lineHeightLevel
        case colorIndex
        case showsLineSeparators
        case usesSingleLineInLandscape
    }

    init(from decoder: Decoder) throws {
        let container =
            try decoder.container(
                keyedBy: CodingKeys.self
            )
        self.init(
            fontLevel:
                try container.decode(
                    Int.self,
                    forKey: .fontLevel
                ),
            lineHeightLevel:
                try container.decode(
                    Int.self,
                    forKey: .lineHeightLevel
                ),
            colorIndex:
                try container.decode(
                    Int.self,
                    forKey: .colorIndex
                ),
            showsLineSeparators:
                try container.decode(
                    Bool.self,
                    forKey:
                        .showsLineSeparators
                ),
            usesSingleLineInLandscape:
                try container
                .decodeIfPresent(
                    Bool.self,
                    forKey:
                        .usesSingleLineInLandscape
                )
                ?? false
        )
    }

    func normalized(
        colorCount: Int =
            LocalDocumentColorTheme.all.count
    ) -> Self {
        LocalDocumentAppearance(
            fontLevel:
                min(max(fontLevel, 1), 20),
            lineHeightLevel:
                min(
                    max(lineHeightLevel, 1),
                    10
                ),
            colorIndex:
                min(
                    max(colorIndex, 0),
                    max(colorCount - 1, 0)
                ),
            showsLineSeparators:
                showsLineSeparators,
            usesSingleLineInLandscape:
                usesSingleLineInLandscape
        )
    }
}

@MainActor
final class LocalDocumentAppearanceStore {
    private let defaults: UserDefaults
    private let key: String
    private let legacyKey: String

    /// 글꼴 표가 10단계에서 20단계로 늘며 작은 글꼴 10단계가 앞에 붙어,
    /// v1에 저장된 1~10단계는 v2에서 11~20단계에 해당한다.
    static let fontLevelMigrationOffset = 10

    init(
        defaults: UserDefaults = .standard,
        key: String =
            "LocalDocumentAppearance.v2",
        legacyKey: String =
            "LocalDocumentAppearance.v1"
    ) {
        self.defaults = defaults
        self.key = key
        self.legacyKey = legacyKey
    }

    var hasSavedAppearance: Bool {
        decode(forKey: key) != nil || decode(forKey: legacyKey) != nil
    }

    func load() -> LocalDocumentAppearance {
        if let current = decode(forKey: key) {
            return current.normalized()
        }
        // v1 값은 처음 읽을 때 한 번만 옮기고 지운다.
        if legacyKey != key,
           let legacy = decode(forKey: legacyKey) {
            var migrated = legacy
            migrated.fontLevel +=
                Self.fontLevelMigrationOffset
            let normalized = migrated.normalized()
            save(normalized)
            defaults.removeObject(forKey: legacyKey)
            return normalized
        }
        return .defaultValue
    }

    func save(
        _ appearance: LocalDocumentAppearance
    ) {
        guard let data =
                try? JSONEncoder().encode(
                    appearance.normalized()
                ) else {
            return
        }
        defaults.set(data, forKey: key)
    }

    /// 화면이 들고 있던 스냅샷(`old`)과 새 값(`new`)에서 바뀐 필드만 현재 저장값 위에 얹어
    /// 저장한다. 다른 화면이 그 사이 저장한 나머지 필드를 옛 스냅샷으로 덮어쓰지 않는다.
    @discardableResult
    func save(
        changesFrom old: LocalDocumentAppearance,
        to new: LocalDocumentAppearance
    ) -> LocalDocumentAppearance {
        var merged = load()
        if new.fontLevel != old.fontLevel {
            merged.fontLevel = new.fontLevel
        }
        if new.lineHeightLevel != old.lineHeightLevel {
            merged.lineHeightLevel = new.lineHeightLevel
        }
        if new.colorIndex != old.colorIndex {
            merged.colorIndex = new.colorIndex
        }
        if new.showsLineSeparators != old.showsLineSeparators {
            merged.showsLineSeparators = new.showsLineSeparators
        }
        if new.usesSingleLineInLandscape != old.usesSingleLineInLandscape {
            merged.usesSingleLineInLandscape = new.usesSingleLineInLandscape
        }
        let normalized = merged.normalized()
        save(normalized)
        return normalized
    }

    private func decode(
        forKey key: String
    ) -> LocalDocumentAppearance? {
        guard let data = defaults.data(forKey: key) else {
            return nil
        }
        return try? JSONDecoder().decode(
            LocalDocumentAppearance.self,
            from: data
        )
    }
}

nonisolated enum LocalDocumentLayoutPolicy {
    static func usesSingleLine(
        preferenceEnabled: Bool,
        width: CGFloat,
        height: CGFloat
    ) -> Bool {
        preferenceEnabled
            && width > height
    }
}

nonisolated struct LocalDocumentColorTheme:
    Equatable,
    Sendable
{
    let name: String
    let backgroundHex: Int
    let foregroundHex: Int

    var displayName: String {
        AppLocalization.string(name)
    }

    static let all: [Self] = [
        Self(
            name: "검은 바탕에 흰 글씨",
            backgroundHex: 0x000000,
            foregroundHex: 0xFFFFFF
        ),
        Self(
            name: "흰 바탕에 검은 글씨",
            backgroundHex: 0xFFFFFF,
            foregroundHex: 0x000000
        ),
        Self(
            name: "파란 바탕에 흰 글씨",
            backgroundHex: 0x4472C4,
            foregroundHex: 0xFFFFFF
        ),
        Self(
            name: "짙은 회색 바탕에 노란 글씨",
            backgroundHex: 0x222222,
            foregroundHex: 0xFFFF00
        ),
        Self(
            name: "검은 바탕에 초록 글씨",
            backgroundHex: 0x000000,
            foregroundHex: 0x00FF00
        ),
        Self(
            name: "흰 바탕에 빨간 글씨",
            backgroundHex: 0xFFFFFF,
            foregroundHex: 0xCC0000
        ),
        Self(
            name: "짙은 남색 바탕에 연분홍 글씨",
            backgroundHex: 0x000080,
            foregroundHex: 0xFFDDEE
        ),
        Self(
            name: "검은 바탕에 청록 글씨",
            backgroundHex: 0x000000,
            foregroundHex: 0x00FFFF
        ),
        Self(
            name: "보라 바탕에 흰 글씨",
            backgroundHex: 0x330066,
            foregroundHex: 0xFFFFFF
        ),
        Self(
            name: "짙은 초록 바탕에 연노랑 글씨",
            backgroundHex: 0x003300,
            foregroundHex: 0xFFFF99
        ),
        Self(
            name: "짙은 빨강 바탕에 노란 글씨",
            backgroundHex: 0x990000,
            foregroundHex: 0xFFFF66
        ),
        Self(
            name: "어두운 회색 바탕에 하늘색 글씨",
            backgroundHex: 0x1A1A1A,
            foregroundHex: 0x99CCFF
        ),
        Self(
            name: "남색 바탕에 미색 글씨",
            backgroundHex: 0x002B5C,
            foregroundHex: 0xFFFACD
        ),
        Self(
            name: "짙은 청록 바탕에 연한 청록 글씨",
            backgroundHex: 0x00334D,
            foregroundHex: 0xAFFFFF
        ),
        Self(
            name: "청록 바탕에 밝은 회색 글씨",
            backgroundHex: 0x005555,
            foregroundHex: 0xEEEEEE
        ),
        Self(
            name: "어두운 회색 바탕에 주황 글씨",
            backgroundHex: 0x1C1C1C,
            foregroundHex: 0xFFA500
        ),
        Self(name: "검은 바탕에 노란 글씨", backgroundHex: 0x000000, foregroundHex: 0xFFFF00),
    ]
}

nonisolated struct LocalDocumentLine:
    Identifiable,
    Equatable,
    Sendable
{
    let index: Int
    let text: String

    var id: Int {
        index
    }
}

nonisolated enum LocalDocumentTextSegmenter {
    static func lines(
        in text: String
    ) -> [LocalDocumentLine] {
        text
            .replacingOccurrences(
                of: "\r\n",
                with: "\n"
            )
            .replacingOccurrences(
                of: "\r",
                with: "\n"
            )
            .split(
                separator: "\n",
                omittingEmptySubsequences: false
            )
            .enumerated()
            .map {
                LocalDocumentLine(
                    index: $0.offset,
                    text: String($0.element)
                )
            }
    }

    static func text(
        fromLine index: Int,
        in text: String
    ) -> String {
        let lines = lines(in: text)
        guard !lines.isEmpty else {
            return ""
        }
        let start = min(
            max(index, 0),
            lines.count - 1
        )
        return lines[start...]
            .map(\.text)
            .joined(separator: "\n")
    }
}

nonisolated enum LocalDocumentNavigationUnit:
    String,
    CaseIterable,
    Equatable,
    Sendable
{
    case line
    case page

    var displayName: String {
        switch self {
        case .line:
            return AppLocalization.string(
                "줄"
            )
        case .page:
            return AppLocalization.string(
                "페이지"
            )
        }
    }

    func next() -> Self {
        switch self {
        case .line:
            return .page
        case .page:
            return .line
        }
    }
}

nonisolated enum LocalDocumentTextNavigator {
    static func targetLine(
        from currentLine: Int,
        direction: Int,
        unit: LocalDocumentNavigationUnit,
        lineCount: Int,
        linesPerPage: Int
    ) -> Int? {
        guard lineCount > 0,
              direction != 0 else {
            return nil
        }
        let current = min(
            max(currentLine, 0),
            lineCount - 1
        )
        let distance: Int
        switch unit {
        case .line:
            distance = 1
        case .page:
            distance =
                max(linesPerPage, 1)
        }
        let target = min(
            max(
                current
                    + (direction < 0
                        ? -distance
                        : distance),
                0
            ),
            lineCount - 1
        )
        return target == current
            ? nil
            : target
    }
}

struct LocalDocumentExportFile: FileDocument {
    static var readableContentTypes:
        [UTType] {
        [.plainText, .pdf]
    }

    let data: Data

    init(data: Data) {
        self.data = data
    }

    init(
        configuration:
            ReadConfiguration
    ) throws {
        data =
            configuration.file
            .regularFileContents ?? Data()
    }

    func fileWrapper(
        configuration:
            WriteConfiguration
    ) throws -> FileWrapper {
        FileWrapper(
            regularFileWithContents: data
        )
    }
}

@MainActor
enum LocalDocumentExportBuilder {
    static func textFile(
        text: String
    ) -> LocalDocumentExportFile {
        LocalDocumentExportFile(
            data: Data(text.utf8)
        )
    }

    static func pdfFile(
        text: String
    ) -> LocalDocumentExportFile {
        let pageBounds = CGRect(
            x: 0,
            y: 0,
            width: 595,
            height: 842
        )
        let contentBounds = pageBounds
            .insetBy(dx: 48, dy: 48)
        let renderer =
            UIGraphicsPDFRenderer(
                bounds: pageBounds
            )
        let attributes:
            [NSAttributedString.Key: Any] = [
                .font:
                    UIFont.systemFont(
                        ofSize: 16
                    ),
                .foregroundColor:
                    UIColor.black,
            ]
        let attributed =
            NSAttributedString(
                string: text,
                attributes: attributes
            )
        let framesetter =
            CTFramesetterCreateWithAttributedString(
                attributed
            )
        let data = renderer.pdfData { context in
            var location = 0
            repeat {
                context.beginPage()
                let path = CGPath(
                    rect: contentBounds,
                    transform: nil
                )
                let frame =
                    CTFramesetterCreateFrame(
                        framesetter,
                        CFRange(
                            location: location,
                            length: 0
                        ),
                        path,
                        nil
                    )
                let graphics =
                    context.cgContext
                graphics.saveGState()
                graphics.translateBy(
                    x: 0,
                    y: pageBounds.height
                )
                graphics.scaleBy(x: 1, y: -1)
                CTFrameDraw(frame, graphics)
                graphics.restoreGState()
                let visible =
                    CTFrameGetVisibleStringRange(
                        frame
                    )
                guard visible.length > 0 else {
                    break
                }
                location += visible.length
            } while location < attributed.length
        }
        return LocalDocumentExportFile(
            data: data
        )
    }
}

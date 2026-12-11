import CoreGraphics
import Foundation
import UIKit

nonisolated enum VisionLinkLiveReadingControl {
    static let maximumResultSize =
        16 * 1_024
    static let maximumErrorLength = 500

    static func status(
        sessionID: String,
        state: String
    ) -> Data {
        controlData(
            [
                "type": "live-reading-status",
                "sessionId": sessionID,
                "state": state,
            ]
        )
    }

    static func result(
        sessionID: String,
        sequence: Int,
        text: String
    ) -> Data {
        guard text.utf8.count
                <= maximumResultSize else {
            return error(
                sessionID: sessionID,
                message:
                    AppLocalization.string(
                        "인식한 글이 전송 가능한 크기를 초과했습니다."
                    )
            )
        }
        return controlData(
            [
                "type": "live-reading-result",
                "sessionId": sessionID,
                "sequence": sequence,
                "text": text,
            ]
        )
    }

    static func error(
        sessionID: String,
        message: String
    ) -> Data {
        controlData(
            [
                "type": "live-reading-error",
                "sessionId": sessionID,
                "message": String(
                    message.prefix(
                        maximumErrorLength
                    )
                ),
            ]
        )
    }

    private static func controlData(
        _ object: [String: Any]
    ) -> Data {
        (
            try? JSONSerialization.data(
                withJSONObject: object,
                options: [.sortedKeys]
            )
        ) ?? Data()
    }
}

nonisolated struct VisionLinkLiveReadingTextFilter {
    private struct Fingerprint {
        let compact: String
        let pairCount: Int
        let pairs: [String: Int]

        init(_ compact: String) {
            self.compact = compact
            self.pairCount = max(0, compact.count - 1)
            var counts: [String: Int] = [:]
            if pairCount >= 5 {
                for (first, second) in zip(compact, compact.dropFirst()) {
                    counts[String([first, second]), default: 0] += 1
                }
            }
            self.pairs = counts
        }

        func matches(_ other: Self, threshold: Double) -> Bool {
            guard !pairs.isEmpty, !other.pairs.isEmpty else { return false }
            let overlap = pairs.reduce(0) { total, pair in
                total + min(pair.value, other.pairs[pair.key, default: 0])
            }
            return 2 * Double(overlap) / Double(pairCount + other.pairCount) >= threshold
        }
    }

    private let similarityThreshold: Double
    private let historyLimit: Int
    private var recent: [Fingerprint] = []

    init(similarityThreshold: Double = 0.88, historyLimit: Int = 5) {
        self.similarityThreshold = similarityThreshold
        self.historyLimit = max(0, historyLimit)
    }

    mutating func accept(_ rawText: String) -> String? {
        let normalized = rawText.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard !normalized.isEmpty else { return nil }
        let compact = normalized.filter { !$0.isWhitespace }
        guard !recent.contains(where: { $0.compact == compact }) else { return nil }
        let candidate = Fingerprint(compact)
        guard !recent.contains(where: { $0.matches(candidate, threshold: similarityThreshold) }) else { return nil }

        recent.append(candidate)
        if recent.count > historyLimit { recent.removeFirst() }
        return normalized
    }

    mutating func reset() {
        recent.removeAll(keepingCapacity: true)
    }
}

@MainActor
protocol VisionLinkLiveReadingServing:
    AnyObject
{
    func recognize(
        _ image: CGImage
    ) async throws -> String
}

@MainActor
final class VisionLinkLocalLiveReadingService:
    VisionLinkLiveReadingServing
{
    static let shared =
        VisionLinkLocalLiveReadingService()

    private let ocrService: OCRService

    private init() {
        ocrService = .shared
    }

    func recognize(
        _ image: CGImage
    ) async throws -> String {
        let text = try await ocrService.recognize(
            from: UIImage(cgImage: image)
        )
        return text == "(텍스트 없음)"
            ? ""
            : text
    }
}

import Foundation

nonisolated struct LiveTextOCRQuality:
    Equatable,
    Sendable
{
    let elementCount: Int
    let medianGlyphHeight: Int
    let below16Percentage: Int

    init(
        elementCount: Int = 0,
        medianGlyphHeight: Int = 0,
        below16Percentage: Int = 0
    ) {
        self.elementCount = max(0, elementCount)
        self.medianGlyphHeight = max(
            0,
            medianGlyphHeight
        )
        self.below16Percentage = min(
            max(0, below16Percentage),
            100
        )
    }

    var isLowForSpeech: Bool {
        elementCount >= 8
            && (
                medianGlyphHeight < 18
                    || below16Percentage >= 25
            )
    }
}

nonisolated enum LiveTextAnnouncementDisposition:
    Equatable,
    Sendable
{
    case noText
    case lowQuality
    case checking
    case suppressed
    case announce
}

nonisolated struct LiveTextAnnouncementDecision:
    Equatable,
    Sendable
{
    let disposition:
        LiveTextAnnouncementDisposition
    let text: String
    let reason: String
    let similarity: Double?
}

nonisolated struct LiveTextDeduplicator: Sendable {
    private var candidateText: String?
    private var pendingNumericText: String?
    private var previousSmallText: String?
    private var candidateStableCount = 0
    private var lastSpokenText = ""
    private var lastSpokenSeenAt: TimeInterval?
    private var lastSpokenAt: TimeInterval = 0
    private var sceneAnchorText = ""
    private var sceneAnchorAt: TimeInterval = 0
    private var consecutiveNoTextFrames = 0

    mutating func evaluate(
        _ rawText: String,
        quality: LiveTextOCRQuality,
        now: TimeInterval,
        isSpeaking: Bool,
        fromCrop: Bool = false,
        numbersUnclear: Bool = false
    ) -> LiveTextAnnouncementDecision {
        if numbersUnclear {
            candidateText = nil
            candidateStableCount = 0
            pendingNumericText = nil
            previousSmallText = nil
            consecutiveNoTextFrames = 0
            return LiveTextAnnouncementDecision(disposition: .lowQuality, text: "", reason: "unclear_number", similarity: nil)
        }
        let normalized = Self.normalize(rawText)
        let singleDigit = normalized.count == 1 && normalized.first?.wholeNumberValue != nil
        guard singleDigit || normalized.count >= Self.minimumTextLength else {
            pendingNumericText = nil
            previousSmallText = nil
            noteNoTextFrame()
            return LiveTextAnnouncementDecision(
                disposition: .noText,
                text: "",
                reason: "text_too_short",
                similarity: nil
            )
        }
        consecutiveNoTextFrames = 0

        let numericChange = Self.hasChangedNumber(lastSpokenText, normalized)
        let confirmedNumber = numericChange && pendingNumericText == normalized
        pendingNumericText = numericChange ? normalized : nil
        let previous = previousSmallText
        if singleDigit || fromCrop || (quality.isLowForSpeech && !Self.isUsableDenseRecognition(normalized, quality: quality)) {
            previousSmallText = normalized
            if previous != normalized {
                return LiveTextAnnouncementDecision(
                    disposition: singleDigit || previous == nil || numericChange ? .checking : .lowQuality,
                    text: normalized,
                    reason: "waiting_for_repeat_small_text",
                    similarity: nil
                )
            }
        } else {
            previousSmallText = nil
        }

        if numericChange && !confirmedNumber {
            return LiveTextAnnouncementDecision(disposition: .checking, text: normalized,
                                                reason: "checking_number_change", similarity: nil)
        }
        if confirmedNumber || previous == normalized {
            candidateText = normalized
            candidateStableCount = 1
        }
        let previousCandidate = candidateText
        let candidateSimilarity = previousCandidate.map {
            Self.sceneSimilarity($0, normalized)
        }
        if let previousCandidate,
           let candidateSimilarity,
           candidateSimilarity.value
                >= Self.candidateMatchThreshold {
            candidateStableCount += 1
            if normalized.count
                > previousCandidate.count {
                candidateText = normalized
            }
        } else {
            candidateText = normalized
            candidateStableCount = 1
        }

        let stableText =
            candidateText ?? normalized
        guard candidateStableCount
            >= Self.requiredStableCount else {
            return LiveTextAnnouncementDecision(
                disposition: .checking,
                text: stableText,
                reason: "candidate_not_stable",
                similarity: candidateSimilarity?.value
            )
        }

        if lastSpokenText.isEmpty,
           candidateStableCount
            < Self.initialStableCount,
           !Self.isRichTextScene(
               stableText,
               quality: quality
           ) {
            return LiveTextAnnouncementDecision(
                disposition: .checking,
                text: stableText,
                reason: "initial_text_not_stable",
                similarity: candidateSimilarity?.value
            )
        }

        let decision = confirmedNumber
            ? LiveTextAnnouncementDecision(disposition: .announce, text: stableText, reason: "changed_number", similarity: nil)
            : speechDecision(
            stableText,
            quality: quality,
            now: now,
            isSpeaking: isSpeaking
        )
        guard decision.disposition == .announce else {
            return decision
        }

        lastSpokenText = stableText
        lastSpokenSeenAt = now
        lastSpokenAt = now
        let spokenText = String(
            stableText.prefix(Self.maximumSpokenCharacters)
        )
        updateSceneAnchor(
            spokenText,
            quality: quality,
            now: now
        )
        return LiveTextAnnouncementDecision(
            disposition: .announce,
            text: spokenText,
            reason: decision.reason,
            similarity: decision.similarity
        )
    }

    mutating func reset() {
        pendingNumericText = nil
        previousSmallText = nil
        candidateText = nil
        candidateStableCount = 0
        lastSpokenText = ""
        lastSpokenSeenAt = nil
        lastSpokenAt = 0
        sceneAnchorText = ""
        sceneAnchorAt = 0
        consecutiveNoTextFrames = 0
    }

    private static func hasChangedNumber(_ previous: String, _ current: String) -> Bool {
        let a = previous.filter { !$0.isWhitespace }
        let b = current.filter { !$0.isWhitespace }
        guard a != b, a.contains(where: \.isNumber), b.contains(where: \.isNumber) else { return false }
        let pattern = #"[0-9]+(?:[.,][0-9]+)*"#
        return a.replacingOccurrences(of: pattern, with: "#", options: .regularExpression)
            == b.replacingOccurrences(of: pattern, with: "#", options: .regularExpression)
    }

    static func shouldAnnounce(
        _ candidate: String,
        after previous: String
    ) -> Bool {
        let candidate = normalize(candidate)
        let previous = normalize(previous)
        guard candidate.count >= minimumTextLength else {
            return false
        }
        guard !previous.isEmpty else {
            return true
        }
        if hasChangedNumber(previous, candidate) { return true }
        return sceneSimilarity(
            previous,
            candidate
        ).value < spokenDuplicateThreshold
    }

    static func quality(
        elementPixelHeights: [Double]
    ) -> LiveTextOCRQuality {
        var glyphHeights = elementPixelHeights
            .map { max(0, Int($0)) }
        guard !glyphHeights.isEmpty else {
            return LiveTextOCRQuality()
        }
        glyphHeights.sort()
        return LiveTextOCRQuality(
            elementCount: glyphHeights.count,
            medianGlyphHeight:
                glyphHeights[glyphHeights.count / 2],
            below16Percentage:
                glyphHeights.filter { $0 < 16 }.count
                * 100
                / glyphHeights.count
        )
    }

    private mutating func speechDecision(
        _ text: String,
        quality: LiveTextOCRQuality,
        now: TimeInterval,
        isSpeaking: Bool
    ) -> LiveTextAnnouncementDecision {
        if !sceneAnchorText.isEmpty {
            let elapsed = max(
                0,
                now - sceneAnchorAt
            )
            if elapsed < Self.sceneLeftInterval,
               isSameSceneAsAnchor(
                   text,
                   quality: quality
               ) {
                sceneAnchorAt = now
                let similarity = Self.sceneSimilarity(
                    sceneAnchorText,
                    text
                ).value
                return suppressed(
                    text,
                    reason: "same_scene_anchor",
                    similarity: similarity
                )
            }
        }

        guard !lastSpokenText.isEmpty else {
            return LiveTextAnnouncementDecision(
                disposition: .announce,
                text: text,
                reason: "first_text",
                similarity: nil
            )
        }

        let elapsed = max(
            0,
            now - lastSpokenAt
        )
        let match = Self.sceneSimilarity(
            lastSpokenText,
            text
        )
        if isSpeaking,
           match.value
            >= Self.speakingSceneMatchThreshold {
            lastSpokenSeenAt = now
            return suppressed(
                text,
                reason: "same_scene_while_speaking",
                similarity: match.value
            )
        }
        if let lastSeen = lastSpokenSeenAt, now - lastSeen < Self.sceneLeftInterval,
           match.value
            >= Self.sceneRepeatMatchThreshold {
            lastSpokenSeenAt = now
            return suppressed(
                text,
                reason: "same_scene_cooldown",
                similarity: match.value
            )
        }
        if elapsed < Self.minimumSpeakInterval,
           match.value
            >= Self.recentTextMatchThreshold {
            return suppressed(
                text,
                reason: "recent_similar_text",
                similarity: match.value
            )
        }
        return LiveTextAnnouncementDecision(
            disposition: .announce,
            text: text,
            reason: "new_text",
            similarity: match.value
        )
    }

    private func suppressed(
        _ text: String,
        reason: String,
        similarity: Double
    ) -> LiveTextAnnouncementDecision {
        LiveTextAnnouncementDecision(
            disposition: .suppressed,
            text: text,
            reason: reason,
            similarity: similarity
        )
    }

    private func isSameSceneAsAnchor(
        _ text: String,
        quality: LiveTextOCRQuality
    ) -> Bool {
        let score = Self.sceneSimilarity(
            sceneAnchorText,
            text
        )
        if score.value
            >= Self.sceneAnchorMatchThreshold {
            return true
        }
        if score.containment
            >= Self.sceneAnchorContainmentThreshold {
            return true
        }

        let isShortPartial =
            text.count < Self.partialSceneMaximumCharacters
            || quality.elementCount
                < Self.partialSceneMaximumElements
        let isShorterThanAnchor =
            Double(text.count)
            < Double(sceneAnchorText.count)
                * Self.partialAnchorLengthRatio
        return isShortPartial
            && isShorterThanAnchor
            && score.containment
                >= Self.partialSceneContainmentThreshold
    }

    private mutating func updateSceneAnchor(
        _ text: String,
        quality: LiveTextOCRQuality,
        now: TimeInterval
    ) {
        guard Self.isRichTextScene(
            text,
            quality: quality
        ) else {
            return
        }
        if sceneAnchorText.isEmpty
            || Double(text.count)
                >= Double(sceneAnchorText.count)
                * Self.anchorReplaceMinimumLengthRatio {
            sceneAnchorText = text
            sceneAnchorAt = now
        }
    }

    private mutating func noteNoTextFrame() {
        consecutiveNoTextFrames += 1
        guard consecutiveNoTextFrames
            >= Self.noTextResetFrames else {
            return
        }
        candidateText = nil
        candidateStableCount = 0
        sceneAnchorText = ""
        sceneAnchorAt = 0
        lastSpokenSeenAt = nil
        consecutiveNoTextFrames = 0
    }

    private static func isRichTextScene(
        _ text: String,
        quality: LiveTextOCRQuality
    ) -> Bool {
        text.count >= richTextMinimumCharacters
            || quality.elementCount
                >= richTextMinimumElements
    }

    private static func isUsableDenseRecognition(
        _ text: String,
        quality: LiveTextOCRQuality
    ) -> Bool {
        text.count >= richTextMinimumCharacters
            && quality.elementCount
                >= richTextMinimumElements
    }

    private static func normalize(_ text: String) -> String {
        text
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
    }

    private static func sceneSimilarity(
        _ first: String,
        _ second: String
    ) -> SimilarityScore {
        let ordered = orderedSimilarity(
            first,
            second
        )
        let tokens = tokenSimilarity(
            first,
            second
        )
        return SimilarityScore(
            value: max(ordered, tokens.dice),
            ordered: ordered,
            tokens: tokens.dice,
            containment: tokens.containment
        )
    }

    private static func orderedSimilarity(
        _ first: String,
        _ second: String
    ) -> Double {
        let left = Array(
            first.prefix(similarityMaximumCharacters)
        )
        let right = Array(
            second.prefix(similarityMaximumCharacters)
        )
        guard !left.isEmpty, !right.isEmpty else {
            return 0
        }
        let distance = levenshteinDistance(
            left,
            right
        )
        return 1
            - Double(distance)
            / Double(max(left.count, right.count))
    }

    private static func tokenSimilarity(
        _ first: String,
        _ second: String
    ) -> TokenScore {
        let firstTokens = comparisonTokens(first)
        let secondTokens = comparisonTokens(second)
        guard !firstTokens.isEmpty,
              !secondTokens.isEmpty else {
            return TokenScore()
        }

        var remaining: [String: Int] = [:]
        for token in firstTokens {
            remaining[token, default: 0] += 1
        }
        var intersection = 0
        for token in secondTokens {
            guard let count = remaining[token],
                  count > 0 else {
                continue
            }
            intersection += 1
            if count == 1 {
                remaining.removeValue(forKey: token)
            } else {
                remaining[token] = count - 1
            }
        }
        return TokenScore(
            dice: Double(intersection * 2)
                / Double(
                    firstTokens.count
                        + secondTokens.count
                ),
            containment: Double(intersection)
                / Double(
                    min(
                        firstTokens.count,
                        secondTokens.count
                    )
                )
        )
    }

    private static func comparisonTokens(
        _ text: String
    ) -> [String] {
        var tokens: [String] = []
        var current = ""
        for character in text {
            if character.isLetter
                || character.isNumber
                || "@._-".contains(character) {
                current.append(character)
            } else if !current.isEmpty {
                tokens.append(
                    normalizeComparisonToken(current)
                )
                current = ""
            }
        }
        if !current.isEmpty {
            tokens.append(
                normalizeComparisonToken(current)
            )
        }
        return tokens.filter { !$0.isEmpty }
    }

    private static func normalizeComparisonToken(
        _ token: String
    ) -> String {
        var characters = Array(token.lowercased())
        let original = characters
        for index in characters.indices
        where characters[index] == "o" {
            let previousIsDigit =
                index > original.startIndex
                && original[
                    original.index(before: index)
                ].isNumber
            let nextIndex =
                original.index(after: index)
            let nextIsDigit =
                nextIndex < original.endIndex
                && original[nextIndex].isNumber
            if previousIsDigit || nextIsDigit {
                characters[index] = "0"
            }
        }
        return String(characters)
    }

    private static func levenshteinDistance(
        _ first: [Character],
        _ second: [Character]
    ) -> Int {
        var start = 0
        var leftEnd = first.count
        var rightEnd = second.count
        while start < leftEnd && start < rightEnd && first[start] == second[start] {
            start += 1
        }
        while leftEnd > start && rightEnd > start && first[leftEnd - 1] == second[rightEnd - 1] {
            leftEnd -= 1
            rightEnd -= 1
        }

        // Matching edges contribute zero edits. Use the original lengths when scoring.
        let width = rightEnd - start
        guard leftEnd > start else { return width }
        guard width > 0 else { return leftEnd - start }
        var row = Array(0...width)
        for left in start..<leftEnd {
            var diagonal = row[0]
            row[0] += 1
            for column in 1...width {
                let above = row[column]
                let cost = first[left] == second[start + column - 1] ? 0 : 1
                row[column] = min(above + 1, row[column - 1] + 1, diagonal + cost)
                diagonal = above
            }
        }
        return row[width]
    }

    private struct SimilarityScore: Sendable {
        let value: Double
        let ordered: Double
        let tokens: Double
        let containment: Double
    }

    private struct TokenScore: Sendable {
        let dice: Double
        let containment: Double

        init(
            dice: Double = 0,
            containment: Double = 0
        ) {
            self.dice = dice
            self.containment = containment
        }
    }

    private static let minimumTextLength = 2
    private static let initialStableCount = 2
    private static let requiredStableCount = 1
    private static let candidateMatchThreshold = 0.78
    private static let spokenDuplicateThreshold = 0.82
    private static let recentTextMatchThreshold = 0.58
    private static let minimumSpeakInterval: TimeInterval = 3
    private static let sceneLeftInterval: TimeInterval = 5
    private static let sceneRepeatMatchThreshold = 0.70
    private static let speakingSceneMatchThreshold = 0.58
    private static let sceneAnchorMatchThreshold = 0.70
    private static let sceneAnchorContainmentThreshold = 0.46
    private static let partialSceneContainmentThreshold = 0.22
    private static let partialSceneMaximumCharacters = 90
    private static let partialSceneMaximumElements = 8
    private static let partialAnchorLengthRatio = 0.88
    private static let anchorReplaceMinimumLengthRatio = 0.92
    private static let richTextMinimumCharacters = 90
    private static let richTextMinimumElements = 16
    private static let noTextResetFrames = 3
    private static let maximumSpokenCharacters = 500
    private static let similarityMaximumCharacters = 240
}

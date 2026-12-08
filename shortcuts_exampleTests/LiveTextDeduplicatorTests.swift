import XCTest

@testable import shortcuts_example

final class LiveTextDeduplicatorTests: XCTestCase {
    func testFirstMeaningfulTextIsAnnounced() {
        XCTAssertTrue(
            LiveTextDeduplicator.shouldAnnounce(
                "안녕하세요",
                after: ""
            )
        )
        XCTAssertFalse(
            LiveTextDeduplicator.shouldAnnounce(
                " ",
                after: ""
            )
        )
    }

    func testWhitespaceAndMinorPartialChangesAreSuppressed() {
        XCTAssertFalse(
            LiveTextDeduplicator.shouldAnnounce(
                "같은   문장입니다",
                after: "같은 문장입니다"
            )
        )
        XCTAssertFalse(
            LiveTextDeduplicator.shouldAnnounce(
                "문서를 읽고 있습니다.",
                after: "문서를 읽고 있습니다"
            )
        )
    }

    func testSubstantiallyDifferentTextIsAnnounced() {
        XCTAssertTrue(
            LiveTextDeduplicator.shouldAnnounce(
                "출입구는 오른쪽에 있습니다.",
                after: "오늘의 메뉴는 김치찌개입니다."
            )
        )
    }

    func testDigitAdjacentOCRLetterOIsComparedAsZero() {
        XCTAssertFalse(
            LiveTextDeduplicator.shouldAnnounce(
                "상품 번호 10o",
                after: "상품 번호 100"
            )
        )
    }

    func testShortInitialTextWaitsForStableSecondFrame() {
        var deduplicator = LiveTextDeduplicator()
        let quality = LiveTextOCRQuality(
            elementCount: 1,
            medianGlyphHeight: 32
        )

        let first = deduplicator.evaluate(
            "출입구",
            quality: quality,
            now: 1,
            isSpeaking: false
        )
        let second = deduplicator.evaluate(
            "출입구",
            quality: quality,
            now: 2,
            isSpeaking: false
        )

        XCTAssertEqual(first.disposition, .checking)
        XCTAssertEqual(
            first.reason,
            "initial_text_not_stable"
        )
        XCTAssertEqual(second.disposition, .announce)
        XCTAssertEqual(second.reason, "first_text")
    }

    func testRichSceneCanBeAnnouncedOnFirstFrame() {
        var deduplicator = LiveTextDeduplicator()
        let result = deduplicator.evaluate(
            "가 나 다 라 마 바 사 아 자 차 카 타 파 하 일 이 삼 사 오 육 칠 팔",
            quality: LiveTextOCRQuality(
                elementCount: 21,
                medianGlyphHeight: 30
            ),
            now: 1,
            isSpeaking: false
        )

        XCTAssertEqual(result.disposition, .announce)
        XCTAssertEqual(result.reason, "first_text")
    }

    func testSingleDigitRequiresConsecutiveMatchesAndCanReturnAfterBlankFrames() {
        var reader = LiveTextDeduplicator()
        let sequence = ["7", "8", "7", "7", "7", "", "", "", "", "", "7", "7", "7"]
        let events = sequence.enumerated().compactMap { i, value -> Int? in
            let r = reader.evaluate(value, quality: LiveTextOCRQuality(), now: Double(i), isSpeaking: false)
            return r.disposition == .announce ? i : nil
        }
        XCTAssertEqual(events, [3, 11])
    }

    func testTinyWholePercentAndMaskedAmounts() {
        XCTAssertTrue(LiveTextRetry.needsCloserView("할인율 125%", height: 10))
        XCTAssertFalse(LiveTextRetry.needsCloserView("할인율 125%", height: 32))
        XCTAssertFalse(LiveTextRetry.needsCloserView("할인율 12.5%", height: 10))
        XCTAssertEqual(LiveTextRetry.maskingAmounts(in: "오늘 메뉴 8,500원", with: "?"), "오늘 메뉴 ?")
    }

    func testConflictingAmountsInterruptConfirmation() {
        XCTAssertEqual(LiveTextRetry.amounts(in: "18,900원 · 할인율 12.5%"), ["18,900원", "12.5%"])
        XCTAssertFalse(LiveTextRetry.addsDetail(original: "배", enlarged: "할인율 125%"))
        XCTAssertNotEqual(LiveTextRetry.amounts(in: "할인율 125%"), LiveTextRetry.amounts(in: "할인율 12.5%"))
        var reader = LiveTextDeduplicator()
        for time in 1...3 {
            let r = reader.evaluate("할인율 125%", quality: LiveTextOCRQuality(), now: Double(time),
                                    isSpeaking: false, numbersUnclear: true)
            XCTAssertEqual(r.disposition, .lowQuality)
            XCTAssertEqual(r.text, "")
        }
    }

    func testNumericChangeNeedsTwoMatchingFramesAndIsReadOnlyOnce() {
        for fromCrop in [false, true] {
            var reader = LiveTextDeduplicator()
            let frames = ["회의실 301호", "회의실 301호", "회의실 302호", "회의실 303호", "회의실 302호", "회의실 302호", "회의실 302호"]
            let spoken = frames.enumerated().compactMap { index, text -> String? in
                let decision = reader.evaluate(text, quality: LiveTextOCRQuality(), now: Double(index),
                                               isSpeaking: index > 1, fromCrop: fromCrop)
                return decision.disposition == .announce ? decision.text : nil
            }
            XCTAssertEqual(spoken, ["회의실 301호", "회의실 302호"])
        }
    }

    func testSmallTextRequiresTwoConsecutiveMatchingFrames() {
        var reader = LiveTextDeduplicator()
        let quality = LiveTextOCRQuality(elementCount: 10, medianGlyphHeight: 12, below16Percentage: 100)
        let frames = ["도서관 운영 시간", "도서관 운영 시각", "", "도서관 운영 시간", "도서관 운영 시간", "도서관 운영 시간"]
        let decisions = frames.enumerated().map { index, text in
            reader.evaluate(text, quality: quality, now: Double(index), isSpeaking: false).disposition
        }
        XCTAssertEqual(decisions, [.checking, .lowQuality, .noText, .checking, .announce, .suppressed])
    }

    func testRecognizedFullPageIsNotRejectedOnlyForSmallGlyphs() {
        var deduplicator = LiveTextDeduplicator()
        let result = deduplicator.evaluate(
            String(repeating: "문서의 내용을 읽습니다. ", count: 12),
            quality: LiveTextOCRQuality(
                elementCount: 180,
                medianGlyphHeight: 10,
                below16Percentage: 92
            ),
            now: 1,
            isSpeaking: false
        )

        XCTAssertEqual(result.disposition, .announce)
        XCTAssertEqual(result.reason, "first_text")
    }

    func testRichSceneAnchorSuppressesPartialRecognition() {
        var deduplicator = LiveTextDeduplicator()
        let richText =
            "가 나 다 라 마 바 사 아 자 차 카 타 파 하 일 이 삼 사 오 육 칠 팔"
        _ = deduplicator.evaluate(
            richText,
            quality: LiveTextOCRQuality(
                elementCount: 21,
                medianGlyphHeight: 30
            ),
            now: 1,
            isSpeaking: false
        )

        let partial = deduplicator.evaluate(
            "가 나",
            quality: LiveTextOCRQuality(
                elementCount: 2,
                medianGlyphHeight: 30
            ),
            now: 4,
            isSpeaking: false
        )

        XCTAssertEqual(partial.disposition, .suppressed)
        XCTAssertEqual(partial.reason, "same_scene_anchor")
    }

    func testSimilarSceneDoesNotInterruptActiveSpeech() {
        var deduplicator = LiveTextDeduplicator()
        let quality = LiveTextOCRQuality(
            elementCount: 4,
            medianGlyphHeight: 30
        )
        _ = deduplicator.evaluate(
            "알파 베타 감마 델타",
            quality: quality,
            now: 1,
            isSpeaking: false
        )
        _ = deduplicator.evaluate(
            "알파 베타 감마 델타",
            quality: quality,
            now: 2,
            isSpeaking: false
        )

        let result = deduplicator.evaluate(
            "알파 베타 감마 엡실론",
            quality: quality,
            now: 4,
            isSpeaking: true
        )

        XCTAssertEqual(result.disposition, .suppressed)
        XCTAssertEqual(
            result.reason,
            "same_scene_while_speaking"
        )
    }

    func testThreeNoTextFramesClearSceneAnchor() {
        var deduplicator = LiveTextDeduplicator()
        let richText =
            "가 나 다 라 마 바 사 아 자 차 카 타 파 하 일 이 삼 사 오 육 칠 팔"
        _ = deduplicator.evaluate(
            richText,
            quality: LiveTextOCRQuality(
                elementCount: 21,
                medianGlyphHeight: 30
            ),
            now: 1,
            isSpeaking: false
        )
        for time in 2 ... 4 {
            _ = deduplicator.evaluate(
                "",
                quality: LiveTextOCRQuality(),
                now: TimeInterval(time),
                isSpeaking: false
            )
        }

        let newScene = deduplicator.evaluate(
            "가 나",
            quality: LiveTextOCRQuality(
                elementCount: 2,
                medianGlyphHeight: 30
            ),
            now: 40,
            isSpeaking: false
        )

        XCTAssertEqual(newScene.disposition, .announce)
        XCTAssertEqual(newScene.reason, "new_text")
    }

    func testMLKitElementHeightsBecomeOCRQuality() {
        let quality = LiveTextDeduplicator.quality(
            elementPixelHeights: [
                12, 12, 12, 12, 30, 30
            ]
        )

        XCTAssertEqual(quality.elementCount, 6)
        XCTAssertEqual(quality.medianGlyphHeight, 12)
        XCTAssertEqual(quality.below16Percentage, 66)
        XCTAssertFalse(quality.isLowForSpeech)
    }

    func testSpokenTextUsesAndroidFiveHundredCharacterLimit() {
        var deduplicator = LiveTextDeduplicator()
        let result = deduplicator.evaluate(
            String(repeating: "가", count: 600),
            quality: LiveTextOCRQuality(
                elementCount: 1,
                medianGlyphHeight: 30
            ),
            now: 1,
            isSpeaking: false
        )

        XCTAssertEqual(result.disposition, .announce)
        XCTAssertEqual(result.text.count, 500)
    }
}

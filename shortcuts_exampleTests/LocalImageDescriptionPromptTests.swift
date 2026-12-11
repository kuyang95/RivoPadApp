import XCTest

@testable import shortcuts_example

final class LocalImageDescriptionPromptTests:
    XCTestCase
{
    func testUsesSelectedResponseLanguage() {
        XCTAssertTrue(
            LocalImageDescriptionPrompt
                .defaultQuestion(
                    language: .english
                )
                .contains("영어로")
        )
        XCTAssertTrue(
            LocalImageDescriptionPrompt
                .defaultQuestion(
                    language: .japanese
                )
                .contains("일본어로")
        )
    }

    func testRequestsVisibleDetailsWithoutGuessing() {
        let question = LocalImageDescriptionPrompt.defaultQuestion(language: .korean)
        let system = LocalImageDescriptionPrompt.system(language: .korean)
        XCTAssertTrue(question.contains("이미지에 보이는 내용"))
        XCTAssertTrue(system.contains("주요 대상, 화면의 중요한 텍스트, 상황"))
        XCTAssertTrue(system.contains("확실하지 않은 내용은 단정하지 마"))
    }
}

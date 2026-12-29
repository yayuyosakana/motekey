import MoteKeyShared
import XCTest
@testable import MoteKeyKeyboardRuntimeCore

final class GeminiPromptFactoryTests: XCTestCase {
    func testReplyPromptMasksGenericRelationNickname() {
        XCTAssertTrue(replyPrompt(relation: .fixture(nickname: "パートナー")).contains("\"nickname\" : null"))
        XCTAssertTrue(replyPrompt(relation: .fixture(nickname: "ゆい")).contains("\"nickname\" : \"ゆい\""))
    }

    func testReplyPromptCarriesWholeTextHabit() {
        let prompt = replyPrompt(textStyle: .fixture(rules: ["一文を短くする"], empathyStyle: "まず短く共感する"))

        XCTAssertTrue(prompt.contains("一文を短くする"))
        XCTAssertTrue(prompt.contains("\"empathy_style\" : \"まず短く共感する\""))
    }

    func testReplyPromptCarriesQuestionWithItsAnswer() {
        let prompt = replyPrompt(answers: [.init(question: "何時ごろ行ける？", answer: "19時ごろ")])

        XCTAssertTrue(prompt.contains("\"question\" : \"何時ごろ行ける？\""))
        XCTAssertTrue(prompt.contains("\"answer\" : \"19時ごろ\""))
    }

    func testReplyPromptCarriesNearBirthdayButNotDistantOne() {
        XCTAssertTrue(replyPrompt(relation: .fixture(birthdayMonth: 3, birthdayDay: 25)).contains("誕生日まであと3日"))
        XCTAssertFalse(replyPrompt(relation: .fixture(birthdayMonth: 9, birthdayDay: 25)).contains("誕生日まであと"))
    }

    func testReplyPromptStatesTheTwoPrinciples() {
        let prompt = replyPrompt()

        XCTAssertTrue(prompt.contains("犬であれ"))
        XCTAssertTrue(prompt.contains("ジェントルであれ"))
    }

    func testReplyPromptIsDeterministic() {
        XCTAssertEqual(replyPrompt(), replyPrompt())
    }

    func testAskUserPromptIncludesStrictSchemaRules() {
        let prompt = GeminiPromptFactory.askUserPrompt(
            context: .init(chatContext: "{\"chat_detected\":true,\"messages\":[{\"speaker\":\"partner\",\"text\":\"今夜どうする？\"}],\"last_speaker\":\"partner\",\"last_message\":\"今夜どうする？\"}")
        )

        XCTAssertTrue(prompt.contains("`questions` は必ず3件"))
        XCTAssertTrue(prompt.contains("各 `options` は必ず3件"))
        XCTAssertTrue(prompt.contains("`options[].value` は英語スネークケース"))
    }

    private func replyPrompt(
        answers: [AnsweredQuestion] = [],
        textStyle: TextStyleProfile = .fixture(),
        relation: RelationProfile = .fixture()
    ) -> String {
        GeminiPromptFactory.replyPrompt(
            chatContext: "今夜どうする？",
            answers: answers,
            textStyleProfile: textStyle,
            relationProfile: relation,
            today: gregorianDate(2026, 3, 22)
        )
    }
}

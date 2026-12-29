import MoteKeyShared
import XCTest
@testable import MoteKeyKeyboardRuntimeCore

final class RelayInputTests: XCTestCase {
    func testGenericNicknameIsNotSent() {
        XCTAssertNil(input(relation: .fixture(nickname: "パートナー")).relation.nickname)
        XCTAssertNil(input(relation: .fixture(nickname: " ")).relation.nickname)
        XCTAssertEqual(input(relation: .fixture(nickname: "ゆい")).relation.nickname, "ゆい")
    }

    func testOnlyNearbyAnniversariesAreSent() {
        XCTAssertEqual(input(relation: .fixture(birthdayMonth: 3, birthdayDay: 25)).relation.near_events, ["誕生日まであと3日"])
        XCTAssertEqual(input(relation: .fixture(birthdayMonth: 9, birthdayDay: 25)).relation.near_events, [])
    }

    func testJSONCarriesEverythingThePromptRefersTo() throws {
        let data = try JSONEncoder().encode(input(textStyle: .fixture(rules: ["一文を短くする"])))
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])

        XCTAssertEqual(json["partner_message"] as? String, "今夜どうする？")
        XCTAssertNil(json["draft"])
        XCTAssertEqual(json["user_responses"] as? [[String: String]], [["question": "何時？", "answer": "19時ごろ"]])
        XCTAssertEqual(json["today_date"] as? String, "2026-03-22 (日)")
        let tone = (json["text_habit"] as? [String: Any])?["tone_profile"] as? [String: Any]
        XCTAssertEqual(tone?["rules"] as? [String], ["一文を短くする"])
    }

    private func input(
        textStyle: TextStyleProfile = .fixture(),
        relation: RelationProfile = .fixture()
    ) -> ReplyInput {
        ReplyInput(
            context: .init(partnerMessage: "今夜どうする？", draft: ""),
            answers: [.init(question: "何時？", answer: "19時ごろ")],
            textStyle: textStyle,
            relation: relation,
            today: gregorianDate(2026, 3, 22)
        )
    }
}

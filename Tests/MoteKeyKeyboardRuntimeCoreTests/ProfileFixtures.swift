import Foundation
import MoteKeyShared

extension TextStyleProfile {
    static func fixture(rules: [String] = [], empathyStyle: String = "") -> TextStyleProfile {
        TextStyleProfile(
            tone_profile: .init(
                summary: "くだけた短文",
                rules: rules,
                details: .init(
                    ending_patterns: "〜だよ",
                    emoji_usage: "控えめ",
                    empathy_style: empathyStyle,
                    suggestion_style: "",
                    message_length: "",
                    colloquial_style: ""
                )
            )
        )
    }
}

extension RelationProfile {
    static func fixture(
        nickname: String = "ゆい",
        datingStartDate: Date? = nil,
        marriageDate: Date? = nil,
        birthdayMonth: Int? = nil,
        birthdayDay: Int? = nil
    ) -> RelationProfile {
        RelationProfile(
            nickname: nickname,
            relationshipType: "girlfriend",
            datingStartDate: datingStartDate,
            marriageDate: marriageDate,
            birthdayMonth: birthdayMonth,
            birthdayDay: birthdayDay,
            cautionNote: ""
        )
    }
}

func gregorianDate(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) -> Date {
    Calendar(identifier: .gregorian).date(
        from: DateComponents(year: year, month: month, day: day, hour: hour)
    )!
}

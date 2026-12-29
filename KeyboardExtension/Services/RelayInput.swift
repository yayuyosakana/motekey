import Foundation
import MoteKeyShared

/// 質問を作るための材料。
struct QuestionsInput: Encodable, Equatable {
    let partner_message: String?
    let draft: String?

    init(_ context: ReplyContext) {
        partner_message = context.partnerMessage.nonEmpty
        draft = context.draft.nonEmpty
    }
}

/// 返信を作るための材料。項目の意味は `relay/src/prompts.ts` の指示文に書いてある。
struct ReplyInput: Encodable, Equatable {
    struct Relation: Encodable, Equatable {
        let nickname: String?
        let relationshipType: String
        let near_events: [String]
        let cautionNote: String
    }

    let partner_message: String?
    let draft: String?
    let user_responses: [AnsweredQuestion]
    let text_habit: TextStyleProfile
    let relation: Relation
    let today_date: String

    init(
        context: ReplyContext,
        answers: [AnsweredQuestion],
        textStyle: TextStyleProfile,
        relation: RelationProfile,
        today: Date
    ) {
        partner_message = context.partnerMessage.nonEmpty
        draft = context.draft.nonEmpty
        user_responses = answers
        text_habit = textStyle
        self.relation = Relation(
            nickname: Self.realNickname(relation.nickname),
            relationshipType: relation.relationshipType,
            near_events: NearbyAnniversaries.notes(for: relation, today: today),
            cautionNote: relation.cautionNote
        )
        today_date = Self.dateString(from: today)
    }

    /// 「パートナー」のような仮の名前は、呼び名として渡さない。
    private static func realNickname(_ raw: String) -> String? {
        let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return ["パートナー", "partner", "相手"].contains(name.lowercased()) ? nil : name.nonEmpty
    }

    private static func dateString(from date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "ja_JP")
        formatter.dateFormat = "yyyy-MM-dd (E)"
        return formatter.string(from: date)
    }
}

private extension String {
    var nonEmpty: String? { isEmpty ? nil : self }
}

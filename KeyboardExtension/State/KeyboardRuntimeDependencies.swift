import Foundation
import MoteKeyShared

protocol AskUserQuestionGenerating {
    func generateQuestions(context: ReplyContext) async throws -> [AskUserQuestion]
}

protocol ReplyGenerating {
    func generateReplyCandidates(
        context: ReplyContext,
        answers: [AnsweredQuestion],
        textStyleProfile: TextStyleProfile,
        relationProfile: RelationProfile
    ) async throws -> [ReplyCandidate]
}

protocol ProfileStore {
    func loadTextStyleProfile() -> TextStyleProfile
    func loadRelationProfile() -> RelationProfile
}

/// 相手のアプリ（LINE など）の入力欄。
@MainActor
protocol ComposeTextProxy: AnyObject {
    func readDraft() -> String
    func insertText(_ text: String)
    /// 入力欄が `draft` のままなら入れ替える。書き換わっていたら、消さずに後ろへ足す。
    func replaceDraft(_ draft: String, with text: String)
}

protocol PermissionChecking {
    func currentPermissionIssue() -> PermissionIssue
}

import Foundation
import MoteKeyShared

struct RelayReplyService: AskUserQuestionGenerating, ReplyGenerating {
    private struct QuestionsOutput: Decodable {
        struct Question: Decodable {
            let question: String
            let options: [String]
        }

        let questions: [Question]
    }

    private struct ReplyOutput: Decodable {
        struct Chip: Decodable { let text: String }

        let chips: [Chip]
    }

    var client = RelayClient()

    func generateQuestions(context: ReplyContext) async throws -> [AskUserQuestion] {
        let output: QuestionsOutput = try await client.send(.questions, input: QuestionsInput(context))
        return output.questions.map { AskUserQuestion(text: $0.question, options: $0.options) }
    }

    func generateReplyCandidates(
        context: ReplyContext,
        answers: [AnsweredQuestion],
        textStyleProfile: TextStyleProfile,
        relationProfile: RelationProfile
    ) async throws -> [ReplyCandidate] {
        let input = ReplyInput(
            context: context,
            answers: answers,
            textStyle: textStyleProfile,
            relation: relationProfile,
            today: Date()
        )
        let output: ReplyOutput = try await client.send(.reply, input: input)
        return output.chips.map { ReplyCandidate(text: $0.text) }
    }
}

import MoteKeyShared
import XCTest
@testable import MoteKeyKeyboardRuntimeCore

@MainActor
final class AppStateFlowTests: XCTestCase {
    // MARK: 入力

    func testStartReadsDraftAndOpensInput() {
        let appState = makeAppState(composeProxy: ComposeSpy(text: " 了解 "))

        appState.startMoteAI()

        XCTAssertEqual(appState.currentScreen, .input)
        XCTAssertEqual(appState.draft, "了解")
        XCTAssertTrue(appState.canSubmitInput)
    }

    func testCannotSubmitWithoutAnyMaterial() {
        let appState = makeAppState()
        appState.startMoteAI()
        XCTAssertFalse(appState.canSubmitInput)

        appState.partnerMessage = "  \n"
        appState.submitInput()

        XCTAssertEqual(appState.currentScreen, .input)
    }

    func testPastingTwiceKeepsBothMessages() {
        let appState = makeAppState()
        appState.startMoteAI()

        appState.addPartnerMessage("仕事終わりそう！\n")
        appState.addPartnerMessage("ご飯行かない？")
        appState.addPartnerMessage(" ")

        XCTAssertEqual(appState.partnerMessage, "仕事終わりそう！\nご飯行かない？")
    }

    func testMissingFullAccessBlocksAndCanBeRetried() {
        let permission = PermissionStub(issue: .fullAccessDenied)
        let appState = makeAppState(permissionChecker: permission)

        appState.startMoteAI()
        XCTAssertEqual(appState.currentScreen, .permissionBlock)

        permission.issue = .none
        appState.startMoteAI()
        XCTAssertEqual(appState.currentScreen, .input)
    }

    // MARK: 質問から候補まで

    func testFlowPassesMaterialAndAnswersToReply() async {
        let questions = QuestionStub()
        let replies = ReplyStub()
        let appState = makeAppState(questions: questions, replies: replies, composeProxy: ComposeSpy(text: "了解"))
        let context = ReplyContext(partnerMessage: "先食べてて", draft: "了解")

        appState.startMoteAI()
        appState.partnerMessage = " 先食べてて "
        appState.submitInput()
        await waitUntil("questions should appear") { appState.currentScreen == .askUser }
        XCTAssertEqual(questions.contexts, [context])

        ["A", "B", "C"].forEach(appState.selectOption)
        await waitUntil("candidates should appear") { appState.currentScreen == .stage }

        XCTAssertEqual(replies.calls.map(\.context), [context])
        XCTAssertEqual(
            replies.calls.first?.answers,
            [.init(question: "Q1", answer: "A"), .init(question: "Q2", answer: "B"), .init(question: "Q3", answer: "C")]
        )
        XCTAssertEqual(appState.generatedCandidates.map(\.text), ["candidate-1", "candidate-2"])
    }

    func testUnknownOptionIsIgnored() async {
        let appState = await appStateAtQuestions()

        appState.selectOption("unknown")

        XCTAssertEqual(appState.currentQuestionIndex, 0)
        XCTAssertEqual(appState.askUserAnswers, [:])
    }

    // MARK: 失敗とやり直し

    func testQuestionFailureCanBeRetriedWithSameInput() async {
        let questions = QuestionStub(errors: [RelayError.status(429)])
        let appState = makeAppState(questions: questions)
        appState.startMoteAI()
        appState.partnerMessage = "ご飯行かない？"
        appState.submitInput()
        await waitUntil("failure should be shown") { appState.currentScreen == .failed }
        XCTAssertEqual(appState.failure?.title, "いま混み合っています")

        appState.retry()
        await waitUntil("retry should reach questions") { appState.currentScreen == .askUser }

        XCTAssertNil(appState.failure)
        XCTAssertEqual(questions.contexts.map(\.partnerMessage), ["ご飯行かない？", "ご飯行かない？"])
    }

    func testReplyFailureShowsNoCannedTextAndRetryKeepsAnswers() async {
        let replies = ReplyStub(errors: [URLError(.timedOut)])
        let appState = await appStateAtQuestions(replies: replies)
        answerAll(appState)
        await waitUntil("failure should be shown") { appState.currentScreen == .failed }
        XCTAssertEqual(appState.generatedCandidates, [])

        appState.retry()
        await waitUntil("retry should reach candidates") { appState.currentScreen == .stage }

        XCTAssertEqual(replies.calls.count, 2)
        XCTAssertEqual(replies.calls.first?.answers, replies.calls.last?.answers)
    }

    func testBackToInputKeepsTypedMessage() async {
        let appState = await appStateAtQuestions(replies: ReplyStub(errors: [URLError(.timedOut)]))
        answerAll(appState)
        await waitUntil("failure should be shown") { appState.currentScreen == .failed }

        appState.backToInput()

        XCTAssertEqual(appState.currentScreen, .input)
        XCTAssertEqual(appState.partnerMessage, "ご飯行かない？")
        XCTAssertEqual(appState.askUserQuestions, [])
    }

    // MARK: 閉じる

    func testCloseWhileLoadingIgnoresLateResult() async {
        let questions = QuestionStub(delay: 50_000_000)
        let appState = makeAppState(questions: questions)
        appState.startMoteAI()
        appState.partnerMessage = "ご飯行かない？"
        appState.submitInput()
        XCTAssertEqual(appState.currentScreen, .loading)

        appState.close()
        try? await Task.sleep(nanoseconds: 120_000_000)

        XCTAssertEqual(appState.currentScreen, .keyboard)
        XCTAssertEqual(appState.partnerMessage, "")
        XCTAssertEqual(appState.askUserQuestions, [])
        XCTAssertFalse(appState.isAIProcessing)
    }

    func testCloseDiscardsCandidates() async {
        let appState = await appStateAtQuestions()
        answerAll(appState)
        await waitUntil("candidates should appear") { appState.currentScreen == .stage }

        appState.close()

        XCTAssertEqual(appState.generatedCandidates, [])
        XCTAssertEqual(appState.currentScreen, .keyboard)
    }

    // MARK: 候補を入れる

    func testFirstChipReplacesDraftAndNextOnesAreAppended() {
        let compose = ComposeSpy(text: "了解")
        let appState = makeAppState(composeProxy: compose)
        appState.startMoteAI()

        appState.insertChip(.init(text: "先に食べとくね"))
        appState.insertChip(.init(text: "分は残しとく"))

        XCTAssertEqual(compose.text, "先に食べとくね分は残しとく")
        XCTAssertEqual(appState.tappedChipHistory.map(\.text), ["先に食べとくね", "分は残しとく"])
    }

    // MARK: -

    private func appStateAtQuestions(
        questions: QuestionStub = QuestionStub(),
        replies: ReplyStub = ReplyStub()
    ) async -> AppState {
        let appState = makeAppState(questions: questions, replies: replies)
        appState.startMoteAI()
        appState.partnerMessage = "ご飯行かない？"
        appState.submitInput()
        await waitUntil("questions should appear") { appState.currentScreen == .askUser }
        return appState
    }

    private func answerAll(_ appState: AppState) {
        for _ in 0..<3 { appState.selectOption("A") }
    }

    private func makeAppState(
        questions: QuestionStub = QuestionStub(),
        replies: ReplyStub = ReplyStub(),
        permissionChecker: PermissionChecking = StaticPermissionChecker(),
        composeProxy: ComposeSpy = ComposeSpy()
    ) -> AppState {
        AppState(
            questionGenerator: questions,
            replyGenerator: replies,
            profileStore: InMemoryProfileStore(textStyleProfile: .fixture(), relationProfile: .fixture()),
            permissionChecker: permissionChecker,
            composeProxy: composeProxy
        )
    }

    private func waitUntil(_ message: String, condition: () -> Bool) async {
        for _ in 0..<200 {
            if condition() { return }
            try? await Task.sleep(nanoseconds: 5_000_000)
        }
        XCTFail(message)
    }
}

private final class PermissionStub: PermissionChecking {
    var issue: PermissionIssue
    init(issue: PermissionIssue) { self.issue = issue }
    func currentPermissionIssue() -> PermissionIssue { issue }
}

private final class ComposeSpy: ComposeTextProxy {
    private(set) var text: String
    nonisolated init(text: String = "") { self.text = text }
    func readDraft() -> String { text }
    func insertText(_ text: String) { self.text += text }
    func replaceDraft(_ draft: String, with text: String) { self.text = text }
}

/// 呼ばれた内容を記録する。`errors` があるあいだは、先頭から順に失敗する。
@MainActor
private final class QuestionStub: AskUserQuestionGenerating {
    private(set) var contexts: [ReplyContext] = []
    private var errors: [Error]
    private let delay: UInt64

    nonisolated init(errors: [Error] = [], delay: UInt64 = 0) {
        self.errors = errors
        self.delay = delay
    }

    func generateQuestions(context: ReplyContext) async throws -> [AskUserQuestion] {
        contexts.append(context)
        try await Task.sleep(nanoseconds: delay)
        if !errors.isEmpty { throw errors.removeFirst() }
        return (1...3).map { AskUserQuestion(text: "Q\($0)", options: ["A", "B", "C"]) }
    }
}

@MainActor
private final class ReplyStub: ReplyGenerating {
    private(set) var calls: [(context: ReplyContext, answers: [AnsweredQuestion])] = []
    private var errors: [Error]

    nonisolated init(errors: [Error] = []) { self.errors = errors }

    func generateReplyCandidates(
        context: ReplyContext,
        answers: [AnsweredQuestion],
        textStyleProfile: TextStyleProfile,
        relationProfile: RelationProfile
    ) async throws -> [ReplyCandidate] {
        calls.append((context, answers))
        if !errors.isEmpty { throw errors.removeFirst() }
        return [ReplyCandidate(text: "candidate-1"), ReplyCandidate(text: "candidate-2")]
    }
}

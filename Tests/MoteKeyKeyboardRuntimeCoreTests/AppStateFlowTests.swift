import XCTest
import MoteKeyShared
@testable import MoteKeyKeyboardRuntimeCore

@MainActor
final class AppStateFlowTests: XCTestCase {
    func testInsertChipReflectsTapOrderInComposeProxy() {
        let composeSpy = ComposeProxySpy()
        let appState = makeAppState(composeProxy: composeSpy)

        let first = ReplyCandidate(text: "first")
        let second = ReplyCandidate(text: "second")

        appState.insertChip(first)
        appState.insertChip(second)

        XCTAssertEqual(
            composeSpy.events,
            [.clearMarkedText, .insertText("first"), .clearMarkedText, .insertText("second")]
        )
        XCTAssertEqual(appState.tappedChipHistory, [first, second])
    }

    func testInsertCandidateAndReturnToKeyboardMovesScreenToKeyboard() {
        let composeSpy = ComposeProxySpy()
        let appState = makeAppState(composeProxy: composeSpy)
        let candidate = ReplyCandidate(text: "candidate")

        appState.currentScreen = .stage
        appState.insertCandidateAndReturnToKeyboard(candidate)

        XCTAssertEqual(appState.currentScreen, .keyboard)
        XCTAssertEqual(appState.displayMode, .chip)
        XCTAssertEqual(appState.tappedChipHistory, [candidate])
        XCTAssertEqual(composeSpy.events, [.clearMarkedText, .insertText("candidate")])
    }

    func testInsertChipWorksWhenComposeProxyIsOnlyRetainedByAppState() {
        let recorder = ComposeEventRecorder()
        let appState = makeAppState(
            composeProxy: ClosureComposeProxy(
                onClearMarkedText: { recorder.clearCount += 1 },
                onInsertText: { recorder.insertedTexts.append($0) }
            )
        )

        appState.insertChip(ReplyCandidate(text: "only-retained-by-app-state"))

        XCTAssertEqual(recorder.clearCount, 1)
        XCTAssertEqual(recorder.insertedTexts, ["only-retained-by-app-state"])
    }

    func testMoteAITapRequestsScreenCaptureStart() {
        let recorder = ScreenCaptureRequestRecorder()
        let appState = makeAppState(
            frameLoader: MissingFrameLoader(),
            visionExtractor: ImmediateVisionExtractor(context: "{\"chat_detected\":true}"),
            questionGenerator: ImmediateQuestionGenerator(),
            requestScreenCaptureStart: {
                recorder.requestCount += 1
            }
        )

        appState.handleBottomTabTap(.moteAI)

        XCTAssertEqual(recorder.requestCount, 1)
    }

    func testMoteAITapDoesNotRequestScreenCaptureStartWhenRecentFrameExists() {
        let recorder = ScreenCaptureRequestRecorder()
        let appState = makeAppState(
            frameLoader: StaticFrameLoader(),
            visionExtractor: ImmediateVisionExtractor(context: "{\"chat_detected\":true}"),
            questionGenerator: ImmediateQuestionGenerator(),
            requestScreenCaptureStart: {
                recorder.requestCount += 1
            }
        )

        appState.handleBottomTabTap(.moteAI)

        XCTAssertEqual(recorder.requestCount, 0)
    }

    func testKeyboardTabCancelsAskUserAndClearsTemporaryState() async {
        let appState = makeAppState(
            visionExtractor: ImmediateVisionExtractor(context: "{\"chat_detected\":true}"),
            questionGenerator: ImmediateQuestionGenerator()
        )

        appState.handleBottomTabTap(.moteAI)
        await waitUntil("ask-user screen should be visible") {
            appState.currentScreen == .askUser
        }
        XCTAssertFalse(appState.askUserQuestions.isEmpty)

        appState.askUserAnswers = [0: "alpha", 1: "beta"]
        appState.currentQuestionIndex = 2
        appState.chatContext = "temporary-context"

        appState.handleBottomTabTap(.keyboard)

        XCTAssertEqual(appState.currentScreen, .keyboard)
        XCTAssertEqual(appState.displayMode, .chip)
        XCTAssertEqual(appState.askUserQuestions, [])
        XCTAssertEqual(appState.askUserAnswers, [:])
        XCTAssertEqual(appState.currentQuestionIndex, 0)
        XCTAssertEqual(appState.chatContext, "")
        XCTAssertNil(appState.generationTask)
        XCTAssertFalse(appState.isAIProcessing)
    }

    func testStartingNewAskUserFlowClearsOldStageCandidates() async {
        let appState = makeAppState(
            visionExtractor: ImmediateVisionExtractor(context: "{\"chat_detected\":true}"),
            questionGenerator: ImmediateQuestionGenerator()
        )
        let previousCandidates = [ReplyCandidate(text: "old-candidate")]
        appState.generatedCandidates = previousCandidates

        appState.handleBottomTabTap(.moteAI)
        await waitUntil("ask-user screen should be visible") {
            appState.currentScreen == .askUser
        }

        appState.handleBottomTabTap(.keyboard)

        XCTAssertEqual(appState.currentScreen, .keyboard)
        XCTAssertEqual(appState.generatedCandidates, [])
        XCTAssertEqual(appState.askUserQuestions, [])
        XCTAssertEqual(appState.askUserAnswers, [:])
        XCTAssertEqual(appState.currentQuestionIndex, 0)
    }

    func testKeyboardTabDuringLoadingCancelsInflightAskUserTask() async {
        let probe = CancellationProbe()
        let appState = makeAppState(
            visionExtractor: HangingVisionExtractor(probe: probe)
        )

        appState.handleBottomTabTap(.moteAI)
        XCTAssertEqual(appState.currentScreen, .loading)

        for _ in 0..<50 {
            if await probe.startedCount() > 0 {
                break
            }
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
        let startedCount = await probe.startedCount()
        XCTAssertGreaterThan(startedCount, 0)

        appState.handleBottomTabTap(.keyboard)

        XCTAssertEqual(appState.currentScreen, .keyboard)
        XCTAssertEqual(appState.displayMode, .chip)
        XCTAssertEqual(appState.askUserQuestions, [])
        XCTAssertEqual(appState.askUserAnswers, [:])
        XCTAssertEqual(appState.currentQuestionIndex, 0)
        XCTAssertNil(appState.generationTask)
        XCTAssertFalse(appState.isAIProcessing)

        for _ in 0..<50 {
            if await probe.cancelledCount() > 0 {
                break
            }
            try? await Task.sleep(nanoseconds: 20_000_000)
        }
        let cancelledCount = await probe.cancelledCount()
        XCTAssertGreaterThan(cancelledCount, 0)
    }

    func testQuestionGenerationFailureFallsBackToGenericAskUserQuestions() async {
        let appState = makeAppState(
            visionExtractor: ImmediateVisionExtractor(context: "{\"chat_detected\":true}"),
            questionGenerator: FailingQuestionGenerator()
        )

        appState.handleBottomTabTap(.moteAI)

        await waitUntil("question generation failure should still open ask-user") {
            appState.currentScreen == .askUser && !appState.isAIProcessing
        }

        XCTAssertEqual(appState.fallbackReason, .none)
        XCTAssertEqual(appState.askUserQuestions.count, 3)
        XCTAssertTrue(appState.askUserQuestions.allSatisfy { $0.options.count == 3 })
        XCTAssertEqual(appState.askUserAnswers, [:])
        XCTAssertEqual(appState.currentQuestionIndex, 0)
    }

    func testMissingAPIKeyFailureShowsDedicatedFallbackReason() async {
        let appState = makeAppState(
            visionExtractor: ImmediateVisionExtractor(context: "{\"chat_detected\":true}"),
            questionGenerator: MissingAPIKeyQuestionGenerator()
        )

        appState.handleBottomTabTap(.moteAI)

        await waitUntil("missing api key should show fallback") {
            appState.currentScreen == .fallback && !appState.isAIProcessing
        }

        XCTAssertEqual(appState.fallbackReason, .apiKeyMissing)
        XCTAssertTrue(appState.fallbackDetailMessage?.contains("Gemini APIキー") ?? false)
    }

    func testRateLimitedQuestionGenerationUsesOfflineQuestions() async {
        let context = """
        {"chat_detected":true,"messages":[{"speaker":"partner","text":"今夜どうする？"}],"last_speaker":"partner","last_message":"今夜どうする？"}
        """
        let appState = makeAppState(
            visionExtractor: ImmediateVisionExtractor(context: context),
            questionGenerator: RateLimitedQuestionGenerator()
        )

        appState.handleBottomTabTap(.moteAI)

        await waitUntil("rate-limited question generation should still open ask-user") {
            appState.currentScreen == .askUser && !appState.isAIProcessing
        }

        XCTAssertEqual(appState.fallbackReason, .none)
        XCTAssertEqual(appState.askUserQuestions.count, 3)
        XCTAssertEqual(appState.askUserQuestions.first?.text, "今回の返信で最初に伝える事実はどれですか？")
        XCTAssertTrue(appState.askUserQuestions.allSatisfy { $0.options.count == 3 })
    }

    func testRateLimitedVisionExtractionShowsFallbackInsteadOfInventingContext() async {
        let appState = makeAppState(visionExtractor: RateLimitedVisionExtractor())

        appState.handleBottomTabTap(.moteAI)
        await waitUntil("rate-limited vision extraction should show fallback") {
            appState.currentScreen == .fallback && !appState.isAIProcessing
        }

        XCTAssertEqual(appState.fallbackReason, .apiError)
        XCTAssertEqual(appState.chatContext, "")
        XCTAssertEqual(appState.generatedCandidates, [])
    }

    func testToiletPaperMessageGoesThroughAskUserAndAIReplyLikeAnyOther() async {
        let context = """
        {"chat_detected":true,"messages":[{"speaker":"partner","text":"トイレットペーパーなくなりそうだから買ってきてくれない？"}],"last_speaker":"partner","last_message":"トイレットペーパーなくなりそうだから買ってきてくれない？"}
        """
        let appState = makeAppState(visionExtractor: ImmediateVisionExtractor(context: context))

        appState.handleBottomTabTap(.moteAI)
        await waitUntil("toilet-paper message should open ask-user") {
            appState.currentScreen == .askUser
        }
        answerAllQuestions(appState)
        await waitUntil("AI reply should reach stage") {
            appState.currentScreen == .stage && !appState.isAIProcessing
        }

        XCTAssertEqual(appState.generatedCandidates.map(\.text), ["candidate-1", "candidate-2"])
    }

    func testReplyGeneratorReceivesQuestionTextAndAnswerLabel() async {
        let generator = ScriptedReplyGenerator(failuresBeforeSuccess: 0)
        let appState = makeAppState(replyGenerator: generator)

        appState.handleBottomTabTap(.moteAI)
        await waitUntil("ask-user should be shown") { appState.currentScreen == .askUser }
        appState.selectOption("a")
        appState.selectOption("b")
        appState.selectOption("c")
        await waitUntil("reply should reach stage") { appState.currentScreen == .stage }

        XCTAssertEqual(
            generator.receivedAnswers,
            [[
                AnsweredQuestion(question: "Q1", answer: "A"),
                AnsweredQuestion(question: "Q2", answer: "B"),
                AnsweredQuestion(question: "Q3", answer: "C")
            ]]
        )
    }

    func testReplyFailureShowsFallbackAndRetryKeepsAnswers() async {
        let generator = ScriptedReplyGenerator(failuresBeforeSuccess: 1)
        let appState = makeAppState(replyGenerator: generator)

        appState.handleBottomTabTap(.moteAI)
        await waitUntil("ask-user should be shown") { appState.currentScreen == .askUser }
        answerAllQuestions(appState)
        await waitUntil("failed reply should show fallback, not canned text") {
            appState.currentScreen == .fallback && !appState.isAIProcessing
        }
        XCTAssertEqual(appState.generatedCandidates, [])
        XCTAssertEqual(appState.fallbackReason, .apiError)

        appState.retryFromFallback()
        await waitUntil("retry should regenerate without asking again") {
            appState.currentScreen == .stage && !appState.isAIProcessing
        }
        XCTAssertEqual(generator.receivedAnswers.count, 2)
        XCTAssertEqual(generator.receivedAnswers.first, generator.receivedAnswers.last)
    }

    func testManualFallbackContinueTransitionsToAskUserFlow() async {
        let appState = makeAppState(
            frameLoader: MissingFrameLoader(),
            questionGenerator: ImmediateQuestionGenerator(),
            replyGenerator: ImmediateReplyGenerator()
        )

        appState.handleBottomTabTap(.moteAI)
        await waitUntil("missing frame should show fallback") {
            appState.currentScreen == .fallback && !appState.isAIProcessing
        }
        XCTAssertEqual(appState.fallbackReason, .imageCaptureFailed)

        appState.manualFallbackInput = "相手のメッセージ"
        appState.continueFromManualFallbackInput()

        await waitUntil("manual fallback should return to ask-user") {
            appState.currentScreen == .askUser && !appState.isAIProcessing
        }
        XCTAssertEqual(appState.fallbackReason, .none)
        XCTAssertEqual(appState.askUserQuestions.count, 3)
        XCTAssertEqual(appState.askUserAnswers, [:])
        XCTAssertEqual(appState.currentQuestionIndex, 0)
    }

    func testManualFallbackQuestionGenerationFailureUsesGenericAskUserQuestions() async {
        let appState = makeAppState(
            frameLoader: MissingFrameLoader(),
            questionGenerator: FailingQuestionGenerator(),
            replyGenerator: ImmediateReplyGenerator()
        )

        appState.handleBottomTabTap(.moteAI)
        await waitUntil("missing frame should show fallback") {
            appState.currentScreen == .fallback && !appState.isAIProcessing
        }

        appState.manualFallbackInput = "相手のメッセージ"
        appState.continueFromManualFallbackInput()

        await waitUntil("manual fallback should still open ask-user") {
            appState.currentScreen == .askUser && !appState.isAIProcessing
        }

        XCTAssertEqual(appState.fallbackReason, .none)
        XCTAssertEqual(appState.askUserQuestions.count, 3)
        XCTAssertTrue(appState.askUserQuestions.allSatisfy { $0.options.count == 3 })
        XCTAssertEqual(appState.askUserAnswers, [:])
    }

    func testManualFallbackReplyFailureShowsFallbackAndKeepsTypedContext() async {
        let appState = makeAppState(
            frameLoader: MissingFrameLoader(),
            replyGenerator: FailingReplyGenerator()
        )

        appState.handleBottomTabTap(.moteAI)
        await waitUntil("missing frame should show fallback") {
            appState.currentScreen == .fallback && !appState.isAIProcessing
        }

        appState.manualFallbackInput = "相手のメッセージ"
        appState.continueFromManualFallbackInput()
        await waitUntil("manual fallback should return to ask-user") {
            appState.currentScreen == .askUser && !appState.isAIProcessing
        }

        answerAllQuestions(appState)
        await waitUntil("failed reply should show fallback") {
            appState.currentScreen == .fallback && !appState.isAIProcessing
        }

        XCTAssertEqual(appState.generatedCandidates, [])
        XCTAssertEqual(appState.chatContext, "相手のメッセージ")
    }

    func testReplyCandidatesKeepGeneratorOrderWithoutReorderUI() async {
        let expected = [
            ReplyCandidate(text: "chip-1"),
            ReplyCandidate(text: "chip-2"),
            ReplyCandidate(text: "chip-3")
        ]
        let appState = makeAppState(
            visionExtractor: ImmediateVisionExtractor(context: "{\"chat_detected\":true}"),
            questionGenerator: ImmediateQuestionGenerator(),
            replyGenerator: OrderedReplyGenerator(candidates: expected)
        )

        appState.handleBottomTabTap(.moteAI)
        await waitUntil("ask-user should be shown before answering") {
            appState.currentScreen == .askUser
        }

        appState.selectOption("a")
        appState.selectOption("b")
        appState.selectOption("c")

        await waitUntil("reply generation should end at stage") {
            appState.currentScreen == .stage && !appState.isAIProcessing
        }

        XCTAssertEqual(appState.generatedCandidates, expected)
    }

    func testMoteAITapIsNoOpWhileAskUserScreenIsAlreadyVisible() async {
        let appState = makeAppState(
            visionExtractor: ImmediateVisionExtractor(context: "{\"chat_detected\":true}"),
            questionGenerator: ImmediateQuestionGenerator()
        )

        appState.handleBottomTabTap(.moteAI)
        await waitUntil("ask-user should be shown") {
            appState.currentScreen == .askUser
        }

        let initialQuestions = appState.askUserQuestions
        let initialIndex = appState.currentQuestionIndex

        appState.handleBottomTabTap(.moteAI)

        XCTAssertEqual(appState.currentScreen, .askUser)
        XCTAssertEqual(appState.askUserQuestions, initialQuestions)
        XCTAssertEqual(appState.currentQuestionIndex, initialIndex)
        XCTAssertFalse(appState.isAIProcessing)
    }

    func testSelectOptionIgnoresValueOutsideCurrentQuestionOptions() async {
        let appState = makeAppState(
            visionExtractor: ImmediateVisionExtractor(context: "{\"chat_detected\":true}"),
            questionGenerator: ImmediateQuestionGenerator()
        )

        appState.handleBottomTabTap(.moteAI)
        await waitUntil("ask-user should be shown") {
            appState.currentScreen == .askUser
        }

        appState.selectOption("unknown_option")

        XCTAssertEqual(appState.askUserAnswers, [:])
        XCTAssertEqual(appState.currentQuestionIndex, 0)
        XCTAssertEqual(appState.currentScreen, .askUser)
        XCTAssertFalse(appState.isAIProcessing)
    }

    func testFullTextTabIsBlockedWhileAskUserOrLoading() {
        let appState = makeAppState()
        appState.generatedCandidates = [ReplyCandidate(text: "candidate")]

        appState.currentScreen = .askUser
        appState.handleBottomTabTap(.fullText)
        XCTAssertFalse(appState.canOpenFullText)
        XCTAssertEqual(appState.currentScreen, .askUser)

        appState.currentScreen = .loading
        appState.handleBottomTabTap(.fullText)
        XCTAssertFalse(appState.canOpenFullText)
        XCTAssertEqual(appState.currentScreen, .loading)
    }

    private func answerAllQuestions(_ appState: AppState) {
        for _ in 0..<3 { appState.selectOption("a") }
    }

    private func makeAppState(
        frameLoader: LatestFrameLoading = StaticFrameLoader(),
        visionExtractor: VisionContextExtracting = ImmediateVisionExtractor(context: "{\"chat_detected\":true}"),
        questionGenerator: AskUserQuestionGenerating = ImmediateQuestionGenerator(),
        replyGenerator: ReplyGenerating = ImmediateReplyGenerator(),
        requestScreenCaptureStart: (() -> Void)? = nil,
        frameAcquireTimeout: TimeInterval = 0.05,
        framePollInterval: TimeInterval = 0.01,
        composeProxy: ComposeTextProxy? = nil
    ) -> AppState {
        AppState(
            frameLoader: frameLoader,
            visionExtractor: visionExtractor,
            questionGenerator: questionGenerator,
            replyGenerator: replyGenerator,
            profileStore: StaticProfileStore(),
            permissionChecker: StaticPermissionChecker(issue: .none),
            requestScreenCaptureStart: requestScreenCaptureStart,
            frameAcquireTimeout: frameAcquireTimeout,
            framePollInterval: framePollInterval,
            composeProxy: composeProxy
        )
    }

    private func waitUntil(
        _ message: String,
        timeoutNanoseconds: UInt64 = 1_000_000_000,
        pollNanoseconds: UInt64 = 20_000_000,
        condition: @escaping () -> Bool
    ) async {
        let deadline = DispatchTime.now().uptimeNanoseconds + timeoutNanoseconds
        while DispatchTime.now().uptimeNanoseconds < deadline {
            if condition() {
                return
            }
            try? await Task.sleep(nanoseconds: pollNanoseconds)
        }
        XCTFail(message)
    }
}

private struct StaticFrameLoader: LatestFrameLoading {
    func loadLatestFrameData() throws -> Data {
        Data([0xFF, 0xD8, 0xFF, 0xD9])
    }

    func hasRecentFrame(maxAge: TimeInterval) -> Bool {
        true
    }
}

private struct MissingFrameLoader: LatestFrameLoading {
    func loadLatestFrameData() throws -> Data {
        throw TestError.forced
    }

    func hasRecentFrame(maxAge: TimeInterval) -> Bool {
        false
    }
}

private struct ImmediateVisionExtractor: VisionContextExtracting {
    let context: String

    func extractChatContext(imageData: Data) async throws -> String {
        context
    }
}

private struct HangingVisionExtractor: VisionContextExtracting {
    let probe: CancellationProbe

    func extractChatContext(imageData: Data) async throws -> String {
        await probe.markStarted()
        do {
            try await Task.sleep(nanoseconds: 5_000_000_000)
            return "{\"chat_detected\":true}"
        } catch {
            if error is CancellationError {
                await probe.markCancelled()
            }
            throw error
        }
    }
}

private struct ImmediateQuestionGenerator: AskUserQuestionGenerating {
    func generateQuestions(context: AskUserContext) async throws -> [AskUserQuestion] {
        [
            AskUserQuestion(
                index: 0,
                text: "Q1",
                options: [
                    AskUserOption(label: "A", value: "a"),
                    AskUserOption(label: "B", value: "b"),
                    AskUserOption(label: "C", value: "c")
                ]
            ),
            AskUserQuestion(
                index: 1,
                text: "Q2",
                options: [
                    AskUserOption(label: "A", value: "a"),
                    AskUserOption(label: "B", value: "b"),
                    AskUserOption(label: "C", value: "c")
                ]
            ),
            AskUserQuestion(
                index: 2,
                text: "Q3",
                options: [
                    AskUserOption(label: "A", value: "a"),
                    AskUserOption(label: "B", value: "b"),
                    AskUserOption(label: "C", value: "c")
                ]
            )
        ]
    }
}

private struct FailingQuestionGenerator: AskUserQuestionGenerating {
    func generateQuestions(context: AskUserContext) async throws -> [AskUserQuestion] {
        throw TestError.forced
    }
}

private struct MissingAPIKeyQuestionGenerator: AskUserQuestionGenerating {
    func generateQuestions(context: AskUserContext) async throws -> [AskUserQuestion] {
        throw GeminiServiceError.missingAPIKey
    }
}

private struct RateLimitedVisionExtractor: VisionContextExtracting {
    func extractChatContext(imageData: Data) async throws -> String {
        throw GeminiServiceError.invalidHTTPStatus(429)
    }
}

private struct RateLimitedQuestionGenerator: AskUserQuestionGenerating {
    func generateQuestions(context: AskUserContext) async throws -> [AskUserQuestion] {
        throw GeminiServiceError.invalidHTTPStatus(429)
    }
}

private struct ImmediateReplyGenerator: ReplyGenerating {
    func generateReplyCandidates(
        chatContext: String,
        answers: [AnsweredQuestion],
        textStyleProfile: TextStyleProfile,
        relationProfile: RelationProfile
    ) async throws -> [ReplyCandidate] {
        [
            ReplyCandidate(text: "candidate-1"),
            ReplyCandidate(text: "candidate-2")
        ]
    }
}

private struct OrderedReplyGenerator: ReplyGenerating {
    let candidates: [ReplyCandidate]

    func generateReplyCandidates(
        chatContext: String,
        answers: [AnsweredQuestion],
        textStyleProfile: TextStyleProfile,
        relationProfile: RelationProfile
    ) async throws -> [ReplyCandidate] {
        candidates
    }
}

private struct FailingReplyGenerator: ReplyGenerating {
    func generateReplyCandidates(
        chatContext: String,
        answers: [AnsweredQuestion],
        textStyleProfile: TextStyleProfile,
        relationProfile: RelationProfile
    ) async throws -> [ReplyCandidate] {
        throw TestError.forced
    }
}

/// 受け取った回答を記録し、決めた回数だけ失敗してから成功する。
private final class ScriptedReplyGenerator: ReplyGenerating {
    private var remainingFailures: Int
    private(set) var receivedAnswers: [[AnsweredQuestion]] = []

    init(failuresBeforeSuccess: Int) {
        remainingFailures = failuresBeforeSuccess
    }

    func generateReplyCandidates(
        chatContext: String,
        answers: [AnsweredQuestion],
        textStyleProfile: TextStyleProfile,
        relationProfile: RelationProfile
    ) async throws -> [ReplyCandidate] {
        receivedAnswers.append(answers)
        if remainingFailures > 0 {
            remainingFailures -= 1
            throw GeminiServiceError.invalidHTTPStatus(429)
        }
        return [ReplyCandidate(text: "candidate-1"), ReplyCandidate(text: "candidate-2")]
    }
}

private struct StaticProfileStore: ProfileStore {
    func loadTextStyleProfile() -> TextStyleProfile {
        .fixture()
    }

    func loadRelationProfile() -> RelationProfile {
        .fixture()
    }
}

private enum TestError: Error {
    case forced
}

private actor CancellationProbe {
    private var started = 0
    private var cancelled = 0

    func markStarted() {
        started += 1
    }

    func markCancelled() {
        cancelled += 1
    }

    func startedCount() -> Int {
        started
    }

    func cancelledCount() -> Int {
        cancelled
    }
}

private final class ComposeProxySpy: ComposeTextProxy {
    enum Event: Equatable {
        case clearMarkedText
        case insertText(String)
    }

    private(set) var events: [Event] = []

    func clearMarkedText() {
        events.append(.clearMarkedText)
    }

    func insertText(_ text: String) {
        events.append(.insertText(text))
    }
}

private final class ComposeEventRecorder {
    var clearCount = 0
    var insertedTexts: [String] = []
}

private final class ScreenCaptureRequestRecorder {
    var requestCount = 0
}

private final class ClosureComposeProxy: ComposeTextProxy {
    private let onClearMarkedText: () -> Void
    private let onInsertText: (String) -> Void

    init(
        onClearMarkedText: @escaping () -> Void,
        onInsertText: @escaping (String) -> Void
    ) {
        self.onClearMarkedText = onClearMarkedText
        self.onInsertText = onInsertText
    }

    func clearMarkedText() {
        onClearMarkedText()
    }

    func insertText(_ text: String) {
        onInsertText(text)
    }
}

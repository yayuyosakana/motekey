import Combine
import Foundation

/// `mote+AI` の流れ：入力 → 質問 → 返信の候補。
@MainActor
final class AppState: ObservableObject {
    @Published private(set) var currentScreen: KbdScreen = .keyboard
    @Published private(set) var isAIProcessing = false
    @Published private(set) var failure: FlowFailure?

    /// 相手のメッセージ（貼り付けるか、キーボードの中の欄に打つ）
    @Published var partnerMessage = ""
    /// `mote+AI` を押したときに、入力欄に打ちかけだった文
    @Published private(set) var draft = ""

    @Published private(set) var askUserQuestions: [AskUserQuestion] = []
    @Published private(set) var askUserAnswers: [Int: String] = [:]
    @Published private(set) var currentQuestionIndex = 0

    @Published private(set) var generatedCandidates: [ReplyCandidate] = []
    @Published private(set) var tappedChipHistory: [ReplyCandidate] = []

    private(set) var generationTask: Task<Void, Never>?

    private let questionGenerator: AskUserQuestionGenerating
    private let replyGenerator: ReplyGenerating
    private let profileStore: ProfileStore
    private let permissionChecker: PermissionChecking
    private let composeProxy: ComposeTextProxy?
    /// 閉じた流れの通信が、あとから返ってきても画面を変えないための印
    private var flowID = UUID()

    init(
        questionGenerator: AskUserQuestionGenerating,
        replyGenerator: ReplyGenerating,
        profileStore: ProfileStore,
        permissionChecker: PermissionChecking,
        composeProxy: ComposeTextProxy?
    ) {
        self.questionGenerator = questionGenerator
        self.replyGenerator = replyGenerator
        self.profileStore = profileStore
        self.permissionChecker = permissionChecker
        self.composeProxy = composeProxy
    }

    deinit {
        generationTask?.cancel()
    }

    // MARK: - 操作

    /// `mote+AI` ボタン。
    func startMoteAI() {
        guard !isAIProcessing else { return }
        reset()
        guard permissionChecker.currentPermissionIssue() == .none else {
            currentScreen = .permissionBlock
            return
        }
        draft = trimmed(composeProxy?.readDraft() ?? "")
        currentScreen = .input
    }

    /// AI の画面を閉じる。途中の入力・質問・候補・通信はすべて破棄する。
    func close() {
        reset()
        currentScreen = .keyboard
    }

    /// 貼り付けた文を足す。相手の発言が何通かあるときは、続けて貼ると行を分けて並ぶ。
    func addPartnerMessage(_ text: String) {
        let text = trimmed(text)
        guard !text.isEmpty else { return }
        partnerMessage = trimmed(partnerMessage).isEmpty ? text : "\(trimmed(partnerMessage))\n\(text)"
    }

    var canSubmitInput: Bool { !context.isEmpty }

    func submitInput() {
        guard currentScreen == .input, canSubmitInput else { return }
        generateQuestions()
    }

    var currentQuestion: AskUserQuestion? {
        askUserQuestions.indices.contains(currentQuestionIndex) ? askUserQuestions[currentQuestionIndex] : nil
    }

    func selectOption(_ option: String) {
        guard let question = currentQuestion, question.options.contains(option) else { return }
        askUserAnswers[currentQuestionIndex] = option

        if currentQuestionIndex == askUserQuestions.count - 1 {
            generateReply()
        } else {
            currentQuestionIndex += 1
        }
    }

    /// 最初の候補は打ちかけの文と入れ替え、次からは後ろに足す。
    func insertChip(_ candidate: ReplyCandidate) {
        if tappedChipHistory.isEmpty, !draft.isEmpty {
            composeProxy?.replaceDraft(draft, with: candidate.text)
        } else {
            composeProxy?.insertText(candidate.text)
        }
        tappedChipHistory.append(candidate)
    }

    /// 失敗したところだけをやり直す。入力も答えも残っている。
    func retry() {
        guard currentScreen == .failed else { return }
        if answeredQuestions.count == askUserQuestions.count, !askUserQuestions.isEmpty {
            generateReply()
        } else {
            generateQuestions()
        }
    }

    func backToInput() {
        guard currentScreen == .failed else { return }
        clearQuestions()
        failure = nil
        currentScreen = .input
    }

    // MARK: - 生成

    private var context: ReplyContext {
        ReplyContext(partnerMessage: trimmed(partnerMessage), draft: draft)
    }

    private func generateQuestions() {
        clearQuestions()
        run { [questionGenerator, context] in
            try await questionGenerator.generateQuestions(context: context)
        } onSuccess: { state, questions in
            state.askUserQuestions = questions
            state.currentScreen = .askUser
        }
    }

    private func generateReply() {
        run { [replyGenerator, profileStore, context, answeredQuestions] in
            try await replyGenerator.generateReplyCandidates(
                context: context,
                answers: answeredQuestions,
                textStyleProfile: profileStore.loadTextStyleProfile(),
                relationProfile: profileStore.loadRelationProfile()
            )
        } onSuccess: { state, candidates in
            state.generatedCandidates = candidates
            state.currentScreen = .stage
        }
    }

    private func run<Output>(
        _ work: @escaping @MainActor () async throws -> Output,
        onSuccess: @escaping @MainActor (AppState, Output) -> Void
    ) {
        guard !isAIProcessing else { return }
        isAIProcessing = true
        failure = nil
        currentScreen = .loading
        let flowID = flowID

        generationTask = Task { [weak self] in
            let result: Result<Output, Error>
            do { result = .success(try await work()) } catch { result = .failure(error) }

            guard let self, !Task.isCancelled, self.flowID == flowID else { return }
            self.isAIProcessing = false
            switch result {
            case .success(let output):
                onSuccess(self, output)
            case .failure(let error):
                self.failure = FlowFailure(error)
                self.currentScreen = .failed
            }
        }
    }

    private var answeredQuestions: [AnsweredQuestion] {
        askUserQuestions.enumerated().compactMap { index, question in
            askUserAnswers[index].map { AnsweredQuestion(question: question.text, answer: $0) }
        }
    }

    private func reset() {
        generationTask?.cancel()
        generationTask = nil
        flowID = UUID()
        isAIProcessing = false
        failure = nil
        partnerMessage = ""
        draft = ""
        clearQuestions()
        generatedCandidates = []
        tappedChipHistory = []
    }

    private func clearQuestions() {
        askUserQuestions = []
        askUserAnswers = [:]
        currentQuestionIndex = 0
    }

    private func trimmed(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

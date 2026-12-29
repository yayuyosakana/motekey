import Foundation

/// キーボード拡張内の主状態。
enum KbdScreen: Equatable {
    case keyboard
    case askUser
    case loading
    case stage
    case fullText
    case fallback
    case permissionBlock
}

/// 下部タブの表示モード。
enum DisplayMode: Equatable {
    case chip
    case fullText
}

/// 下部タブ操作。
enum BottomTab {
    case moteAI
    case keyboard
    case fullText
}

enum FallbackReason: Equatable {
    case none
    case imageCaptureFailed
    case apiKeyMissing
    case apiTimeout
    case apiError
}

enum PermissionIssue: Equatable {
    case none
    case fullAccessDenied
    case screenRecordingDenied
}

struct AskUserOption: Equatable, Sendable {
    let label: String
    let value: String
}

struct AskUserQuestion: Equatable, Sendable {
    let index: Int
    let text: String
    let options: [AskUserOption]
}

/// 返信生成に渡す、質問とその答え。`value`（英語の識別子）ではなく、画面に出した文言を渡す。
struct AnsweredQuestion: Equatable, Sendable {
    let question: String
    let answer: String
}

struct ReplyCandidate: Equatable, Sendable {
    let text: String
}

struct AskUserContext: Equatable, Sendable {
    let chatContext: String
}

extension AskUserQuestion {
    /// AI の質問生成に失敗したときに出す、内容を問わない3問。
    static let genericQuestions: [AskUserQuestion] = [
        AskUserQuestion(
            index: 0,
            text: "今回の返信で最初に伝える事実はどれですか？",
            options: [
                AskUserOption(label: "今すぐ対応できる", value: "can_handle_now"),
                AskUserOption(label: "少し遅れて対応する", value: "handle_with_delay"),
                AskUserOption(label: "今日は対応が難しい", value: "cannot_handle_today")
            ]
        ),
        AskUserQuestion(
            index: 1,
            text: "対応できる時刻はいつですか？",
            options: [
                AskUserOption(label: "今日中", value: "by_end_of_today"),
                AskUserOption(label: "明日", value: "tomorrow"),
                AskUserOption(label: "予定を確認して連絡", value: "confirm_then_reply")
            ]
        ),
        AskUserQuestion(
            index: 2,
            text: "相手に提案する次の具体アクションは？",
            options: [
                AskUserOption(label: "代替案を提案する", value: "propose_alternative"),
                AskUserOption(label: "完了後に再連絡する", value: "follow_up_after_done"),
                AskUserOption(label: "必要な条件を確認する", value: "confirm_requirements")
            ]
        )
    ]
}

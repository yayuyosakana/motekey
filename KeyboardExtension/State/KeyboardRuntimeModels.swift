import Foundation

/// AI の画面の状態。`keyboard` は AI の画面を出していない状態。
enum KbdScreen: Equatable {
    case keyboard
    case input
    case askUser
    case loading
    case stage
    case failed
    case permissionBlock
}

enum PermissionIssue: Equatable {
    case none
    case fullAccessDenied
}

/// 返信を考える材料。どちらか片方だけでもよい。
struct ReplyContext: Equatable, Sendable {
    /// 相手のメッセージ
    let partnerMessage: String
    /// ユーザーが入力欄に打ちかけた文
    let draft: String

    var isEmpty: Bool { partnerMessage.isEmpty && draft.isEmpty }
}

struct AskUserQuestion: Equatable, Sendable {
    let text: String
    let options: [String]
}

/// 質問とその答え。画面に出した文言をそのまま渡す。
struct AnsweredQuestion: Equatable, Sendable, Encodable {
    let question: String
    let answer: String
}

struct ReplyCandidate: Equatable, Sendable {
    let text: String
}

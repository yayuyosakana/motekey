import Foundation
import MoteKeyShared

/// 失敗画面に出す内容。
struct FlowFailure: Equatable {
    let title: String
    let detail: String

    init(_ error: Error) {
        switch error {
        case let error as URLError where error.code == .timedOut:
            title = "時間がかかりすぎました"
            detail = "通信の状態を確かめて、もう一度試してください。"
        case let error as URLError where error.code == .notConnectedToInternet:
            title = "インターネットにつながっていません"
            detail = "つながったら、もう一度試してください。"
        case is URLError:
            title = "通信できませんでした"
            detail = "通信の状態を確かめて、もう一度試してください。"
        case RelayError.notConfigured:
            title = "接続先が設定されていません"
            detail = "Config/Secrets.xcconfig に設定してビルドし直してください。"
        case let error as RelayError where error.isBusy:
            title = "いま混み合っています"
            detail = "少し待ってから、もう一度試してください。"
        case RelayError.status(let code) where code != 422:
            title = "返信を作れませんでした"
            detail = "サーバーがエラーを返しました。（HTTP \(code)）"
        default:
            title = "返信を作れませんでした"
            detail = "もう一度試すと、うまくいくことがあります。"
        }
    }
}

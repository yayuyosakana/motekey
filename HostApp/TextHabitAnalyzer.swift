import Foundation
import MoteKeyShared

/// 返信のサンプルから口調を分析する。
struct TextHabitAnalyzer {
    var client = RelayClient()

    func analyze(samples: [String]) async throws -> TextStyleProfile {
        try await client.send(.habit, input: samples)
    }

    static func message(for error: Error) -> String {
        switch error {
        case RelayError.notConfigured: "接続先が設定されていません。Config/Secrets.xcconfig を確かめてください。"
        case let error as RelayError where error.isBusy: "いま混み合っています。少し待ってから、もう一度試してください。"
        case is URLError: "通信できませんでした。通信の状態を確かめて、もう一度試してください。"
        default: HostCopy.S002.errorFallback
        }
    }
}

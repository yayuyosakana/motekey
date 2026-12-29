import Foundation
import MoteKeyShared

enum KeyboardRuntimeFactory {
    @MainActor
    static func makeAppState(
        composeProxy: ComposeTextProxy,
        hasFullAccess: @escaping () -> Bool
    ) -> AppState {
        let service = RelayReplyService()
        return AppState(
            questionGenerator: service,
            replyGenerator: service,
            profileStore: AppGroupProfileStore(suiteName: AppGroupKeys.suiteName),
            permissionChecker: AppGroupPermissionChecker(
                suiteName: AppGroupKeys.suiteName,
                fullAccessProvider: hasFullAccess
            ),
            composeProxy: composeProxy
        )
    }
}

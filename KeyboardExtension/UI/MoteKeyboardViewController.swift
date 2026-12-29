import Combine
import KeyboardViews
import SwiftUI
import UIKit

/// azooKey のキーボードに、モテキーの AI の画面を載せる。
///
/// azooKey は表示部品と状態をプロセスで 1 つだけ持ち、コントローラが作り直されても使い回す。
/// AI の状態も同じ持ち方にして、表示と食い違わないようにする。
final class MoteKeyboardViewController: KeyboardViewController {
    private static weak var current: MoteKeyboardViewController?
    private static var screenObserver: AnyCancellable?

    private static let appState = KeyboardRuntimeFactory.makeAppState(
        insertText: { insertIntoMainText($0) },
        hasFullAccess: { current?.hasFullAccess ?? false },
        requestScreenCaptureStart: { ScreenCaptureStarter.requestSystemBroadcastStart(from: current?.view) }
    )

    override func viewDidLoad() {
        Self.installPanelIfNeeded()
        super.viewDidLoad()
    }

    override func viewWillAppear(_ animated: Bool) {
        Self.current = self
        super.viewWillAppear(animated)
    }

    override func viewWillDisappear(_ animated: Bool) {
        // 作り直しでは、新しい画面が出たあとに古い画面が消えることがある。
        if Self.current === self {
            Self.appState.close()
        }
        super.viewWillDisappear(animated)
    }

    private static func installPanelIfNeeded() {
        guard screenObserver == nil else { return }
        hostExtension = KeyboardHostExtension(
            barAccessory: { AnyView(MoteAIButton(appState: appState)) },
            panel: { AnyView(MotePanelView(appState: appState)) }
        )
        screenObserver = appState.$currentScreen
            .map(\.panelHeight)
            .removeDuplicates()
            .dropFirst()
            // 値が書き換わる前に高さを変えると、古い中身のまま描かれて残る。書き換えのあとに回す。
            .receive(on: DispatchQueue.main)
            .sink { height in
                action.registerAction(
                    .setUpsideComponent(height.map { .hostPanel(height: $0) }),
                    variableStates: variableStates
                )
            }
    }

    /// 打ちかけの文字があれば確定してから、相手のアプリの入力欄に入れる。
    private static func insertIntoMainText(_ text: String) {
        if !action.inputManager.composingText.isEmpty {
            action.registerAction(.enter, variableStates: variableStates)
        }
        action.registerAction(.insertMainDisplay(text), variableStates: variableStates)
    }
}

private extension KbdScreen {
    /// 画面ごとの高さ。`nil` なら出さない。
    var panelHeight: CGFloat? {
        switch self {
        case .keyboard: nil
        case .loading: 84
        case .permissionBlock: 130
        case .askUser, .stage, .fallback: 196
        }
    }
}

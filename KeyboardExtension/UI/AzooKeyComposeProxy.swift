import KeyboardViews

/// 相手のアプリの入力欄を、azooKey の入力処理を通して読み書きする。
/// 直接書き換えると、azooKey が覚えている変換中の文字とずれるため。
@MainActor
final class AzooKeyComposeProxy: ComposeTextProxy {
    private let action: KeyboardActionManager
    private let variableStates: VariableStates
    /// `readDraft` のときの入力欄。カーソルの前後に分けて持つ。
    private var textAtDraft = (before: "", after: "")

    init(action: KeyboardActionManager, variableStates: VariableStates) {
        self.action = action
        self.variableStates = variableStates
    }

    func readDraft() -> String {
        confirmComposition()
        let (left, center, right) = surroundingText
        textAtDraft = (left + center, right)
        return left + center + right
    }

    func insertText(_ text: String) {
        confirmComposition()
        action.registerAction(.insertMainDisplay(text), variableStates: variableStates)
    }

    func replaceDraft(_ draft: String, with text: String) {
        confirmComposition()
        let (left, center, right) = surroundingText
        // キーボードの中の欄に入力したあとは、iOS が相手のアプリの文を教えてくれず、空に見える。
        // そのあいだ文は変わっていないので、`readDraft` のときのままとみなす。本当に空なら、消しても何も起きない。
        let isUnchanged = (left + center + right).isEmpty || (left == textAtDraft.before && center.isEmpty)
        // カーソルが文の途中にあるときは、一部だけ消えてしまうので消さない。
        if isUnchanged, right.isEmpty, textAtDraft.after.isEmpty {
            action.registerAction(.delete(textAtDraft.before.count), variableStates: variableStates)
        }
        insertText(text)
    }

    private var surroundingText: (left: String, center: String, right: String) {
        action.setTextDocumentProxy(.preference(.main))
        let text = action.inputManager.getSurroundingText()
        return (text.leftText, text.center, text.rightText)
    }

    /// 変換中の文字があれば確定する。
    private func confirmComposition() {
        if !action.inputManager.composingText.isEmpty {
            action.registerAction(.enter, variableStates: variableStates)
        }
    }
}

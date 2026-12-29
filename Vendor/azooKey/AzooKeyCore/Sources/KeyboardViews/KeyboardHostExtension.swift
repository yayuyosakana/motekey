import SwiftUI

/// azooKey を組み込むアプリが、変換候補の列とキーボードの上に自分の部品を載せるための口。
public struct KeyboardHostExtension: Sendable {
    /// 変換候補が無いときに、候補の列に出す部品
    public var barAccessory: @MainActor @Sendable () -> AnyView
    /// `UpsideComponent.hostPanel` のときに、キーボードの上に出す部品
    public var panel: @MainActor @Sendable () -> AnyView

    public init(
        barAccessory: @escaping @MainActor @Sendable () -> AnyView,
        panel: @escaping @MainActor @Sendable () -> AnyView
    ) {
        self.barAccessory = barAccessory
        self.panel = panel
    }
}

private struct KeyboardHostExtensionKey: EnvironmentKey {
    static let defaultValue: KeyboardHostExtension? = nil
}

public extension EnvironmentValues {
    var keyboardHostExtension: KeyboardHostExtension? {
        get { self[KeyboardHostExtensionKey.self] }
        set { self[KeyboardHostExtensionKey.self] = newValue }
    }
}

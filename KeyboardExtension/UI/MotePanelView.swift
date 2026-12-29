import KeyboardViews
import SwiftUI

/// キーボードの上に出す、AI の画面。入力・質問・返信の候補・失敗を 1 か所で切り替える。
struct MotePanelView: View {
    @ObservedObject var appState: AppState

    var body: some View {
        VStack(spacing: 8) {
            header
            content
        }
        .padding(.horizontal, 12)
        .padding(.top, 10)
        .padding(.bottom, 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .foregroundStyle(Color(.label))
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, alignment: .leading)
            if appState.currentScreen == .askUser {
                Text("\(appState.currentQuestionIndex + 1)/\(appState.askUserQuestions.count)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Button(action: appState.close) {
                Image(systemName: "xmark")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 32, height: 28)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("閉じる")
            .accessibilityIdentifier("mote.close")
        }
    }

    private var title: String {
        switch appState.currentScreen {
        case .keyboard: ""
        case .askUser: appState.currentQuestion?.text ?? ""
        case .input: "相手のメッセージ"
        case .loading: "考えています"
        case .stage: "押すと入力欄に入ります"
        case .failed: appState.failure?.title ?? ""
        case .permissionBlock: "フルアクセスを許可してください"
        }
    }

    @ViewBuilder
    private var content: some View {
        switch appState.currentScreen {
        case .keyboard:
            EmptyView()
        case .loading:
            ProgressView().frame(maxWidth: .infinity)
        case .askUser:
            options
        case .stage:
            candidates
        case .input:
            InputContent(appState: appState)
        case .failed:
            failed
        case .permissionBlock:
            permission
        }
    }

    private var options: some View {
        ScrollView {
            VStack(spacing: 6) {
                ForEach(appState.currentQuestion?.options ?? [], id: \.self) { option in
                    Button { appState.selectOption(option) } label: {
                        PanelRow { Text(option) }
                    }
                    .accessibilityIdentifier("mote.option")
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var candidates: some View {
        ScrollView {
            VStack(spacing: 6) {
                ForEach(Array(appState.generatedCandidates.enumerated()), id: \.offset) { _, candidate in
                    let isInserted = appState.tappedChipHistory.contains(candidate)
                    Button { appState.insertChip(candidate) } label: {
                        PanelRow {
                            HStack(spacing: 8) {
                                Text(candidate.text)
                                    .multilineTextAlignment(.leading)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                if isInserted {
                                    Image(systemName: "checkmark").font(.footnote).foregroundStyle(.pink)
                                }
                            }
                        }
                    }
                    .accessibilityIdentifier("mote.candidate")
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var failed: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(appState.failure?.detail ?? "").font(.footnote).foregroundStyle(.secondary)
            HStack(spacing: 8) {
                Button("内容を直す", action: appState.backToInput).buttonStyle(.bordered)
                Button(action: appState.retry) { Text("もう一度試す").foregroundStyle(.white) }
                    .buttonStyle(.borderedProminent)
            }
            .font(.footnote.weight(.semibold))
            .tint(.pink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var permission: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("設定 > 一般 > キーボード > キーボード > モテキー で「フルアクセスを許可」をオンにすると使えます。")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Button("もう一度試す", action: appState.startMoteAI)
                .buttonStyle(.borderedProminent)
                .tint(.pink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct PanelRow<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            .font(.callout)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 40, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10))
            .contentShape(Rectangle())
    }
}

private struct InputContent: View {
    @ObservedObject var appState: AppState
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    var body: some View {
        // 横向きは高さが足りないので、欄とボタンを左右に並べる。
        let layout = verticalSizeClass == .compact
            ? AnyLayout(HStackLayout(spacing: 8))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
        layout {
            editor
            if !appState.draft.isEmpty {
                Text("言いたいこと：\(appState.draft)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .accessibilityIdentifier("mote.draft")
            }
            buttons
        }
    }

    /// キーボードの中に文字を打つ欄。押すと、下のキーボードがこの欄に入力する。
    private var editor: some View {
        InKeyboardTextEditor(
            text: $appState.partnerMessage,
            configuration: .init(
                backgroundColor: Color(.secondarySystemGroupedBackground),
                font: .preferredFont(forTextStyle: .callout)
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .overlay(alignment: .topLeading) {
            if appState.partnerMessage.isEmpty {
                Text("LINE でコピーして「ペースト」、または押して入力")
                    .font(.footnote)
                    .foregroundStyle(Color(.placeholderText))
                    .padding(10)
                    .allowsHitTesting(false)
            }
        }
        .accessibilityIdentifier("mote.partnerMessage")
    }

    private var buttons: some View {
        HStack(spacing: 8) {
            // 標準のペーストボタンなら、iOS の「ペーストを許可」の確認が出ない。
            PasteButton(payloadType: String.self) { texts in
                texts.forEach(appState.addPartnerMessage)
            }
            .buttonBorderShape(.capsule)
            .accessibilityIdentifier("mote.paste")

            Button(action: appState.submitInput) {
                Text("返信を考える")
                    .foregroundStyle(.white)
                    .frame(maxWidth: verticalSizeClass == .compact ? nil : .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(!appState.canSubmitInput)
            .accessibilityIdentifier("mote.submit")
        }
        .font(.body)
        .tint(.pink)
    }
}

/// 変換候補の列に出すボタン。AI の画面を開いているあいだは、押し間違えて入力が消えないように隠す。
struct MoteAIButton: View {
    @ObservedObject var appState: AppState

    var body: some View {
        if appState.currentScreen == .keyboard {
            Button(action: appState.startMoteAI) {
                Label("mote+AI", systemImage: "sparkles")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .frame(height: 32)
                    .background(Color.pink, in: Capsule())
            }
            .buttonStyle(.plain)
            .padding(.trailing, 10)
            .accessibilityIdentifier("mote.start")
        }
    }
}

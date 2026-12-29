import KeyboardViews
import SwiftUI

/// キーボードの上に出す、AI の画面。質問・返信の候補・失敗したときの入力を 1 か所で切り替える。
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
        case .loading: "考えています"
        case .stage: "押すと入力欄に入ります"
        case .fallback: appState.fallbackReason.title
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
        case .fallback:
            FallbackContent(appState: appState)
        case .permissionBlock:
            permission
        }
    }

    private var options: some View {
        ScrollView {
            VStack(spacing: 6) {
                ForEach(appState.currentQuestion?.options ?? [], id: \.value) { option in
                    Button { appState.selectOption(option.value) } label: {
                        PanelRow { Text(option.label) }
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

    private var permission: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("設定 > 一般 > キーボード > キーボード > モテキー で「フルアクセスを許可」をオンにすると使えます。")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Button("もう一度試す", action: appState.retryAfterPermissionGrant)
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
            .frame(maxWidth: .infinity, minHeight: 40, alignment: .leading)
            .padding(.horizontal, 12)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10))
            .contentShape(Rectangle())
    }
}

private struct FallbackContent: View {
    @ObservedObject var appState: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let detail = appState.fallbackDetailMessage {
                Text(detail).font(.caption).foregroundStyle(.secondary).lineLimit(2)
            }
            // キーボードの中に文字を打つ欄。下のキーボードがそのまま使える。
            InKeyboardTextEditor(
                text: $appState.manualFallbackInput,
                configuration: .init(backgroundColor: Color(.secondarySystemGroupedBackground), font: .preferredFont(forTextStyle: .callout))
            )
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(alignment: .topLeading) {
                if appState.manualFallbackInput.isEmpty {
                    Text("相手のメッセージを入力")
                        .font(.callout)
                        .foregroundStyle(Color(.placeholderText))
                        .padding(8)
                        .allowsHitTesting(false)
                }
            }
            if let message = appState.manualFallbackValidationMessage {
                Text(message).font(.caption2).foregroundStyle(.red)
            }
            HStack {
                Button("再試行", action: appState.retryFromFallback).buttonStyle(.bordered)
                Button("この内容で考える", action: appState.continueFromManualFallbackInput)
                    .buttonStyle(.borderedProminent)
                    .tint(.pink)
            }
            .font(.footnote.weight(.semibold))
        }
    }
}

private extension FallbackReason {
    var title: String {
        switch self {
        case .none, .apiError: "返信を作れませんでした"
        case .imageCaptureFailed: "会話を読み取れませんでした"
        case .apiKeyMissing: "API キーがありません"
        case .apiTimeout: "時間がかかりすぎました"
        }
    }
}

/// 変換候補の列に出すボタン。
struct MoteAIButton: View {
    @ObservedObject var appState: AppState

    var body: some View {
        Button(action: appState.startMoteAI) {
            Label("mote+AI", systemImage: "sparkles")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .frame(height: 32)
                .background(Color.pink, in: Capsule())
        }
        .buttonStyle(.plain)
        .disabled(appState.isAIProcessing)
        .opacity(appState.isAIProcessing ? 0.5 : 1)
        .padding(.trailing, 10)
        .accessibilityIdentifier("mote.start")
    }
}

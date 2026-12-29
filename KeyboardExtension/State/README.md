# Keyboard Runtime State

このディレクトリは、`mote+AI` の runtime フロー（S-005〜S-007）向けの状態管理骨組みです。

## 含まれる実装

- `AppState.swift`
  - 画面状態（keyboard / askUser / loading / stage / fullText / fallback）
  - `mote+AI` 起動前に権限判定し、未許可なら `permissionBlock` に遷移
  - `キーボード` タブ切替時の ask-user 中断 + in-flight task cancel
  - 3問3択の質問検証
  - 質問生成失敗時は汎用3問にフォールバックして継続
  - 返信生成失敗時は fallback 画面へ。再試行では文脈と回答を残し、返信生成だけをやり直す
  - fallback画面で手入力した文脈から質問生成フローを再開可能
  - チップタップ時の compose 挿入（`clearMarkedText()` → `insertText()`、タップ順履歴を保持）
- `KeyboardRuntimeModels.swift`
  - runtime 状態・質問・候補モデル
- `KeyboardRuntimeDependencies.swift`
  - Gemini/Frame/Profile/Compose の依存プロトコル
- `KeyboardRuntimeFactory.swift`
  - App Group と Gemini service を束ねて `AppState` を生成する入口
  - `makeMockAppState` で UI確認用モック状態を生成

## 仕様との対応

- チップタップで compose に挿入
- MVP では reorder UI なし（タップ順）
- `キーボード` タブ切替で ask-user の一時状態破棄 + task cancel
- 送信は既存メッセージアプリ側 UI を利用（本実装は送信ボタンを持たない）

# Keyboard Runtime Services

Gemini API 呼び出し層です。`AppState` が必要とする以下3用途を実装しています。

- Vision文脈抽出
- Ask-user 3問生成
- 返信チップ生成

## ファイル

- `GeminiKeyboardRuntimeService.swift`
  - `VisionContextExtracting` / `AskUserQuestionGenerating` / `ReplyGenerating` を実装
  - `APIConfig` の用途別APIキー + `geminiEndpoint(for:)` を利用
  - HTTP 10秒タイムアウト
  - HTTP 429 / 503（混雑）は2秒待機して1回だけ自動リトライ
  - 返信が JSON の形や使わない言葉の検査に通らないときは、1回だけ書き直させる
  - レスポンスからJSONオブジェクトを抽出して `MoteKeyShared` スキーマへデコード
  - Vision/Q生成レスポンスの基本スキーマを検証（3問3択・snake_case値・非空テキスト制約など）
- `GeminiWireModels.swift`
  - Gemini `generateContent` のRequest/Responseモデル
- `GeminiPromptFactory.swift`
  - 各用途のプロンプト組み立て
- `NearbyAnniversaries.swift`
  - 前後7日に入る誕生日・記念日を「誕生日まであと3日」の形の文にする
- `GeminiJSONExtractor.swift`
  - 返却テキストから最初のJSONオブジェクトを抽出
  - 文字列内の `{` `}` を誤検知しないようにエスケープ/クォート状態を考慮
- `MockKeyboardRuntimeServices.swift`
  - UI確認用のモック Vision/Q生成/返信生成

# モテキー (MoteKey)

> 「了解」を、「ありがとう」に変えるキーボード

LINE の返信を、相手とのやり取り・関係・自分の口調に合わせて考える iOS キーボードです。
**GDGoC Japan Hackathon で AI賞・開催地賞・LGTM賞を受賞しました。**

[発表スライド（Canva）](https://www.canva.com/design/DAHEhnR71ZQ/OlnjqD3CWWz-IzfFMoSTrA/edit?utm_content=DAHEhnR71ZQ&utm_campaign=designshare&utm_medium=link2&utm_source=sharebutton)

| 質問に答える | 返信の候補を選ぶ |
| --- | --- |
| ![3択の質問に答える画面](docs/screen-transitions/mote+AI_choice.png) | ![候補が並ぶキーボード](docs/screen-transitions/keyboard_stage_messeage.png) |

画像はデザイン案で、実際の画面とは異なるところがあります。

## なぜ作ったか

短い返信や配慮の足りない返信は、すれ違いのもとになります。
けれど、その場で相手の気持ちを読み、必要なことを確かめ、文章にするのは大変です。
モテキーは、パートナーへの返信を考えるときのこの負担を減らします。

## 使い方の流れ

1. **登録する**：アプリで、自分の口調と、相手との関係・記念日・気をつけることを登録します。
2. **読み取る**：キーボードの `mote+AI` を押すと、画面収録の最新の1枚から会話を読み取ります。失敗したときは手で入力できます。
3. **答える**：3択の質問3つに答えます。
4. **選ぶ**：返信の候補が1通ずつ並びます。押すと入力欄に入るので、直してからいつもの送信ボタンで送ります。

## 返信の考え方

- **犬であれ**：誘いや嬉しい話には、まず気持ちを返す。
- **ジェントルであれ**：続けて、自分から具体的な案を出す。
- **引き受ける**：頼まれごとや謝る場面では、いつまでに何をするかを言い切る。
- **作り話をしない**：店名や予定は、会話・登録内容・質問の答えにあるものだけを使うよう AI に指示する。

指示文の設計は [prompt_stage_message_generate.md](docs/prompts/prompt_stage_message_generate.md) にあります。

## 構成

| 部分 | 役割 | 主な技術 |
| --- | --- | --- |
| アプリ本体 | 口調と関係の登録、使用準備の案内 | SwiftUI |
| キーボード | フリック入力、質問、返信の候補 | UIKit / SwiftUI |
| 画面収録 | 最新の1枚だけを縮小して保存 | ReplayKit / Core Image |

3つの部分は App Group でデータを共有します。
会話の読み取り・質問・返信の生成には Gemini API を、かな漢字変換には [azooKey の変換エンジン](https://github.com/azooKey/AzooKeyKanaKanjiConverter)を使っています。

## 動かす

必要なもの：iOS 17 以上の SDK が入った Xcode、[XcodeGen](https://github.com/yonaskolb/XcodeGen)、Gemini API のキー

```bash
git clone https://github.com/yayuyosakana/motekey.git
cd motekey
cp Config/Secrets.xcconfig.template Config/Secrets.xcconfig   # キーを書き込む
xcodegen generate
open MoteKey.xcodeproj                                        # MoteKeyHostApp を実行
```

テストは `swift test` で走ります。
キーボードの有効化や画面収録の設定は [セットアップガイド](docs/setup-guide.md) を見てください。

> [!WARNING]
> 今の作りでは、Gemini API のキーがビルドしたアプリに含まれます。手元で試すだけにし、ビルドしたアプリを配らないでください。

会話の画像と文章、登録した口調や関係の情報は、返信を作るために Gemini API へ送られます。

## ドキュメント

- [要件定義](requirements.md)・[要件と実装の対応](docs/requirements-traceability.md)
- [画面と操作の流れ](docs/UI_guid_user_journey.md)
- [アーキテクチャ](docs/architecture.md)・[技術設計](docs/technical-design.md)・[API 設計](docs/api-design.md)
- [azooKey 変換エンジンの組み込み](docs/azookey-integration.md)

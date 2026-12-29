# モテキー (MoteKey)

> 「了解」を、「ありがとう」に変えるキーボード

LINE の返信を、相手とのやり取り・関係・自分の口調に合わせて考える iOS キーボードです。
**GDGoC Japan Hackathon で AI賞・開催地賞・LGTM賞を受賞しました。**

[発表スライド（Canva）](https://www.canva.com/design/DAHEhnR71ZQ/OlnjqD3CWWz-IzfFMoSTrA/edit?utm_content=DAHEhnR71ZQ&utm_campaign=designshare&utm_medium=link2&utm_source=sharebutton)

| 1. 相手の文を貼る | 2. 質問に答える | 3. 候補を選ぶ |
| --- | --- | --- |
| ![相手のメッセージを貼り付けた画面](docs/images/1-input.png) | ![3択の質問に答える画面](docs/images/2-question.png) | ![返信の候補が並ぶ画面](docs/images/3-replies.png) |

シミュレータで撮った、実際の画面です。会話は見本で、質問と返信は Claude が作ったものです。

## なぜ作ったか

短い返信や配慮の足りない返信は、すれ違いのもとになります。
けれど、その場で相手の気持ちを読み、必要なことを確かめ、文章にするのは大変です。
モテキーは、パートナーへの返信を考えるときのこの負担を減らします。

## 使い方

最初に、アプリで自分の口調と、相手との関係・記念日・気をつけることを登録します。

1. LINE で相手のメッセージをコピーします。
2. 言いたいことがあれば、入力欄に「了解」などと打っておきます。なくても使えます。
3. キーボードの `mote+AI` を押し、「ペースト」で相手のメッセージを入れます。
4. 3択の質問3つに答えます。
5. 返信の候補を押すと、入力欄に入ります。直してから、いつもの送信ボタンで送ります。

普段は、変換とフリック入力ができるふつうの日本語キーボードとして使えます。

## 返信の考え方

- **犬であれ**：誘いや嬉しい話には、まず気持ちを返す。
- **ジェントルであれ**：続けて、自分から具体的な案を出す。
- **引き受ける**：頼まれごとや謝る場面では、いつまでに何をするかを言い切る。
- **作り話をしない**：店名や予定は、会話・登録内容・質問の答えにあるものだけを使うよう AI に指示する。

くわしくは [質問と返信の考え方](docs/reply-design.md) にあります。

## 構成

| 部分 | 役割 | 主な技術 |
| --- | --- | --- |
| アプリ本体 | 口調と関係の登録、キーボードの追加の案内 | SwiftUI |
| キーボード | 日本語入力、質問、返信の候補 | [azooKey](https://github.com/azooKey/azooKey) / SwiftUI |
| 中継サーバー | API キーと指示文を持ち、Claude を呼ぶ | Cloudflare Workers / TypeScript |

質問・返信・口調の分析には Claude Sonnet 5.6 を使っています。

## 動かす

必要なもの：Xcode、[XcodeGen](https://github.com/yonaskolb/XcodeGen)、Node.js、Cloudflare のアカウント、Claude の API キー

1. [中継サーバーを立てる](relay/README.md)
2. アプリをビルドする

```bash
git clone https://github.com/yayuyosakana/motekey.git
cd motekey
cp Config/Secrets.xcconfig.template Config/Secrets.xcconfig   # 中継サーバーの場所と合言葉を書く
xcodegen generate
open MoteKey.xcodeproj                                        # MoteKeyHostApp を実行
```

くわしくは [動かし方](docs/setup-guide.md) を見てください。

## 送られるもの

返信を作るとき、相手のメッセージ・打ちかけの文・質問の答え・登録した口調と関係が、中継サーバーを通して Claude に送られます。
口調を登録するときは、入力した返信のサンプルも送られます。

普通に打った文字は送りません。中継サーバーは中身を保存しません。

## ドキュメント

- [要件定義](requirements.md)
- [構成](docs/architecture.md)
- [質問と返信の考え方](docs/reply-design.md)
- [動かし方](docs/setup-guide.md)

キーボードの部分は [azooKey](Vendor/azooKey/README.md)（MIT ライセンス）を改造して使っています。

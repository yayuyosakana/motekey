# 中継サーバー

アプリと Claude のあいだに置く Cloudflare Worker です。
Claude の API キーと指示文はここに置き、アプリには入れません。

| 呼び先 | 受け取るもの | 返すもの |
| --- | --- | --- |
| `POST /v1/questions` | 相手のメッセージ、打ちかけの文 | 3択の質問3つ |
| `POST /v1/reply` | 上の2つ、質問の答え、口調、相手との関係 | 返信2〜5通 |
| `POST /v1/habit` | 返信のサンプル | 口調の分析 |

- `Authorization: Bearer <合言葉>` が合わないと断ります。
- 1人あたり1分に20回、拠点ごとに1分に60回までです。
- 会話の中身は、保存もログへの出力もしません。
- 出力の形は固定です。使わない言葉が入っていたら、1回だけ書き直させます。

## 自分で立てる

必要なもの：Node.js、Cloudflare のアカウント、[Claude の API キー](https://platform.claude.com/)

```bash
cd relay
npm install
npx cf auth login
```

`relay/secrets.json` に2つの値を書きます（git には入りません）。
`RELAY_TOKEN` は自分で決める合言葉で、`openssl rand -hex 32` などで作れます。

```json
{ "ANTHROPIC_API_KEY": "...", "RELAY_TOKEN": "..." }
```

```bash
npx cf deploy --secrets-file secrets.json
rm secrets.json
```

表示された `motekey-relay.<名前>.workers.dev` と合言葉を、`Config/Secrets.xcconfig` に書きます。
2回目からは `npm run deploy` だけで更新できます。

## 直すとき

- 指示文：`src/prompts.ts`
- 出力の形と、書き直させる条件：`src/tasks.ts`
- モデル：`src/claude.ts`

`npm run check` で型を、`npm test` で動きを確かめます。どちらも Claude は呼びません。

## 気をつけること

合言葉はアプリに入るので、アプリを調べれば取り出せます。
取り出されても使えるのは上の3つだけですが、料金はかかります。
人に配る前に、Claude の Console で利用額の上限を決めてください。

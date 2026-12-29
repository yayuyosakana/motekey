import Foundation
import MoteKeyShared

enum GeminiPromptFactory {

    static func visionPrompt() -> String {
        """
        この画像はメッセージアプリのトーク画面のスクリーンショットです。画像からチャット文脈を構造化し、JSONのみを返してください。

        厳守:
        - 前置き/説明/コードブロックは禁止
        - 出力は JSON オブジェクト1つのみ
        - speaker は `me` または `partner` のみ
        - テキストが読めない場合は推測せず null を使う

        抽出ルール:
        - 右寄せ吹き出しは `me`、左寄せ吹き出しは `partner`
        - スタンプ/画像/動画/音声のみの発言は `text: "stamp_or_media"`
        - ヘッダー/入力欄/タブなどアプリUIは無視
        - 会話が検出できない場合は `chat_detected: false`

        必須フォーマット:
        {
          "chat_detected": true,
          "app": "LINE",
          "messages": [
            {
              "speaker": "partner",
              "text": "...",
              "date_label": "今日",
              "time": "18:10"
            }
          ],
          "last_speaker": "partner",
          "last_message": "..."
        }

        会話が検出できない場合:
        {
          "chat_detected": false,
          "app": "unknown",
          "messages": [],
          "last_speaker": null,
          "last_message": null
        }
        """
    }

    static func askUserPrompt(context: AskUserContext) -> String {
        let payload: [String: Any] = [
            "chat_context": chatContextJSONValue(from: context.chatContext)
        ]

        return """
        あなたは返信文生成のための事実確認AIです。
        入力の `chat_context` だけを使い、質問を3問3択で生成してください。

        厳守:
        - 出力は JSON のみ（前置き/説明/コードブロック禁止）
        - `questions` は必ず3件
        - 各 `options` は必ず3件
        - `options[].value` は英語スネークケース
        - 同一質問内で options[].value は重複禁止
        - 返信トーンや感情表現をユーザーに考えさせる質問は禁止
        - 質問は「事実」「予定」「制約」「優先順位」のみ
        - 文脈と無関係な汎用質問は禁止

        入力:
        \(jsonString(from: payload))

        出力形式:
        {
          "questions": [
            {
              "question": "質問文",
              "options": [
                { "label": "選択肢1", "value": "snake_case_1" },
                { "label": "選択肢2", "value": "snake_case_2" },
                { "label": "選択肢3", "value": "snake_case_3" }
              ]
            },
            {
              "question": "質問文",
              "options": [
                { "label": "選択肢1", "value": "snake_case_1" },
                { "label": "選択肢2", "value": "snake_case_2" },
                { "label": "選択肢3", "value": "snake_case_3" }
              ]
            },
            {
              "question": "質問文",
              "options": [
                { "label": "選択肢1", "value": "snake_case_1" },
                { "label": "選択肢2", "value": "snake_case_2" },
                { "label": "選択肢3", "value": "snake_case_3" }
              ]
            }
          ]
        }
        """
    }

    static func replyPrompt(
        chatContext: String,
        answers: [AnsweredQuestion],
        textStyleProfile: TextStyleProfile,
        relationProfile: RelationProfile,
        today: Date
    ) -> String {
        let payload: [String: Any] = [
            "chat_context": chatContextJSONValue(from: chatContext),
            "user_responses": answers.map { ["question": $0.question, "answer": $0.answer] },
            "text_habit": textHabitPayload(from: textStyleProfile),
            "relation": relationPayload(from: relationProfile, today: today),
            "today_date": dateString(from: today)
        ]

        return """
        あなたはユーザー本人になりきって、`relation` の相手への LINE の返信を書きます。
        入力を読み、ユーザーがそのまま送れる返信を、1通ずつのチップに分けて書いてください。

        ## 1. 相手の発言を A か B に分ける（結果は出力しない）
        - A: 誘い・嬉しい話・雑談・愚痴
        - B: 頼まれごと・困りごと・こちらが謝る話

        ## 2. 中身
        A のとき
        1. 犬であれ。1通目は尻尾を振るように、感情だけを先に出す（例: えー嬉しい！行く行く！）。
           「嬉しい」「やった」「行きたい」のような気持ちの言葉を入れ、本人の普段より少し大げさでいい。
           愚痴には喜ばず、同じ強さで共感する。助言や正論は返さない。
        2. ジェントルであれ。続けて「そういえば」のように自然につなぎ、自分から具体的な案を1つ出す。
           相手が選べる形にする。「そういえば」を毎回は使わない。
           「どうする？」と丸投げしない。店などが決まっていなければ、自分が探すと言う。
           誘いや予定の話で `relation.near_events` があれば、ここで1回だけ提案にからめる（例: そういえばもうすぐ誕生日だし、ちょっといいとこ行かない？）。
        行けない・難しいと答えているときは、行きたい気持ちを先に出し、行くとは言わずに別の案を出す。

        B のとき
        1. 最初に自分のこととして引き受ける。非があれば、言い訳も条件もつけずに謝る。
        2. 相手の手間や不安を言葉にする。
        3. 自分がいつまでに何をするかを言い切る（「買って帰る」。「買ってくるかな」とは言わない）。

        ## 3. 事実
        - 店名・場所・時刻・予定・出来事は、`user_responses` `relation` `chat_context` にあるものだけを使い、作らない。
        - `user_responses` と食い違うことを言わない。答えが出ていることを相手に聞き返さない。

        ## 4. 人が打った LINE に見えるように
        - `chat_context` に本人（`me`）の発言があれば、長さ・句読点・記号の使い方をまねる。そっけなさはまねない。
        - `text_habit` は普段の癖の説明で、全部の文に付ける指示ではない。登録された語尾は、返信全体で1回出れば十分。空欄は登録なし。
        - 語尾で意味を変えない。「〜かな」は本当に迷っているときだけにし、自分がやること・答えが出ていること・相手への質問には付けない（自分がやることは「電話できるよ」、相手への質問は「どう？」のように普通に書く）。
        - 1通で言うことは1つ。長さをそろえない。数文字だけの通があっていい。
        - 話し言葉で書く。主語や助詞は落ちていていい。`me` が使っていなければ、文末に「。」をつけない。
        - 相手の文を言い直してから答えない。
        - 「お疲れ様」「無理しないでね」「楽しみにしてるね」「何かあったら言ってね」のような、誰にでも送れる文で埋めない。
        - 言うことが済んだら終える。2通で足りるなら2通にする。

        ## 5. 使わない言葉
        - 「了解」「OK」「任せる」「どっちでもいい」「の件」「パートナー」
        - 返信の中で「」を使わない。
        - `relation.nickname` が null なら呼び名を書かない。あっても、呼びかけが自然なときに1回まで。

        ## 例（考え方の見本。言い回しは写さない）
        相手: 仕事終わりそう！一緒にご飯行かない？ / 答え: 19時ごろ行ける、居酒屋の気分
        {"chips":[{"text":"えー行く行く！"},{"text":"居酒屋の気分なんだけどどう？"},{"text":"19時には行けるから店探しとく"}]}

        相手: 上司にまた詰められた。もう無理かも / 答え: 今から電話できる
        {"chips":[{"text":"うわ、それはきつすぎる"},{"text":"今電話できるけど、かけていい？"}]}

        相手: 洗剤なくなりそうだから買ってきてくれない？ / 答え: 今日の帰りに買う、いつもの
        {"chips":[{"text":"買って帰る！"},{"text":"気づいてくれて助かった"},{"text":"いつものやつ今日中に補充しとくね"}]}

        相手: なんで約束忘れてたの / 答え: 自分が悪い、今夜電話したい
        {"chips":[{"text":"ごめん、完全に自分が悪い"},{"text":"待たせて嫌な思いさせたよね"},{"text":"今夜電話してちゃんと謝らせて"}]}

        ## 入力
        \(jsonString(from: payload))

        ## 返す前の見直し
        1通ずつ声に出して読むつもりで確かめ、当てはまれば直す。
        - 友だちが打ったら変だと感じる語尾がある → 登録された語尾を外して、普通の話し言葉にする。
        - 「お疲れ」で始まる・誰にでも送れる文がある → その部分を消す。
        - 入力に無い事実がある → 消す。

        ## 出力
        次の形の JSON だけを返す。前置き・説明・コードブロックは書かない。`chips` は2〜5件で、並び順がそのまま送る順になる。
        {"chips":[{"text":"1通目"},{"text":"2通目"}]}
        """
    }

    private static func chatContextJSONValue(from raw: String) -> Any {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return emptyChatContext()
        }

        if let data = trimmed.data(using: .utf8),
           let jsonObject = try? JSONSerialization.jsonObject(with: data),
           JSONSerialization.isValidJSONObject(jsonObject) {
            return jsonObject
        }

        return manualInputChatContext(from: trimmed)
    }

    /// 保存されている型をそのまま JSON にする。項目が増えても、ここで落ちない。
    private static func textHabitPayload(from profile: TextStyleProfile) -> Any {
        guard let data = try? JSONEncoder().encode(profile),
              let object = try? JSONSerialization.jsonObject(with: data)
        else { return NSNull() }
        return object
    }

    private static func relationPayload(from profile: RelationProfile, today: Date) -> [String: Any] {
        [
            "nickname": relationNicknameJSONValue(from: profile.nickname),
            "relationshipType": profile.relationshipType,
            "near_events": NearbyAnniversaries.notes(for: profile, today: today),
            "cautionNote": profile.cautionNote
        ]
    }

    private static func dateString(from date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "ja_JP")
        formatter.dateFormat = "yyyy-MM-dd (E)"
        return formatter.string(from: date)
    }

    private static func relationNicknameJSONValue(from raw: String) -> Any {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return NSNull()
        }

        let normalized = trimmed.lowercased()
        let genericNames: Set<String> = [
            "パートナー",
            "partner",
            "相手"
        ]

        if genericNames.contains(trimmed) || genericNames.contains(normalized) {
            return NSNull()
        }

        return trimmed
    }

    private static func emptyChatContext() -> [String: Any] {
        [
            "chat_detected": false,
            "app": "unknown",
            "messages": [],
            "last_speaker": NSNull(),
            "last_message": NSNull()
        ]
    }

    private static func manualInputChatContext(from text: String) -> [String: Any] {
        [
            "chat_detected": true,
            "app": "manual_input",
            "messages": [
                [
                    "speaker": "partner",
                    "text": text,
                    "date_label": NSNull(),
                    "time": NSNull()
                ]
            ],
            "last_speaker": "partner",
            "last_message": text
        ]
    }

    private static func jsonString(from payload: [String: Any]) -> String {
        guard JSONSerialization.isValidJSONObject(payload),
              let data = try? JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]),
              let text = String(data: data, encoding: .utf8)
        else {
            return "{}"
        }
        return text
    }
}

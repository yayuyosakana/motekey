# azooKey（改造版）

[azooKey](https://github.com/azooKey/azooKey) v3.1.1（`754a9ad17cf300596d761845466b9faa652835f5`）の、キーボードの部分です。
ライセンスは MIT（[LICENSE](LICENSE)）。

無改造で取り込んだコミットのあとに改造したので、違いは次で見られます。

```bash
git log --oneline -- Vendor/azooKey
```

改造した点：

- `KeyboardHostExtension` を足し、変換候補の列にボタンを、キーボードの上に画面を出せるようにした。
- azooKey のサーバーやフォームに送る機能を、すべて消した。
- App Group をモテキーのものに変えた。
- ニューラル変換（Zenzai）を外した。
- 絵文字のデータを、変換エンジンのパッケージから読むようにした。

変換エンジンのバージョンは、`AzooKeyCore/Package.swift` と、いちばん上の `project.yml` の両方に書いてあります。変えるときは両方を合わせます。

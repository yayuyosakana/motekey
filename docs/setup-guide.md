# 動かし方

## 用意するもの

- Xcode（iOS 17.6 以上の SDK）
- [XcodeGen](https://github.com/yonaskolb/XcodeGen)
- 自分の[中継サーバー](../relay/README.md)

## ビルド

```bash
cp Config/Secrets.xcconfig.template Config/Secrets.xcconfig   # 中継サーバーの場所と合言葉を書く
xcodegen generate
open MoteKey.xcodeproj
```

`MoteKeyHostApp` を選んで実行します。最初は変換エンジンと辞書を取ってくるので時間がかかります。

実機では、`project.yml` の `DEVELOPMENT_TEAM` を自分のものに変えます。
バンドル ID や App Group（`group.com.motekey.shared`）が使えないときは、次の場所を合わせて変えます。

- `project.yml`
- `HostApp/`・`KeyboardExtension/` の `.entitlements`
- `Shared/AppGroupKeys.swift`
- `Vendor/azooKey` の `SharedStore`

## キーボードを追加する

1. 設定アプリ → 一般 → キーボード → キーボード → 新しいキーボードを追加 → モテキー
2. 追加したモテキーを開き「フルアクセスを許可」をオンにする（通信に必要）
3. 入力欄で地球儀キーを長押しし、モテキーを選ぶ

## 確かめる

```bash
swift test                              # アプリとキーボードの動き
cd relay && npm run check && npm test   # 中継サーバー
```

どちらも通信はしません。

# SimLoc

macOS のメニューバーから iOS/watchOS/tvOS シミュレーターのディレクトリを Finder で素早く開くためのユーティリティアプリです。

## 機能

- メニューバーに常駐（Dock には表示されません）
- クリックするとインストール済みシミュレーターの一覧をランタイムごとに表示
- シミュレーターを選択すると Finder でそのデバイスディレクトリを開く
- 「更新」ボタンで一覧を再取得

## 動作環境

- macOS 26.2 以降
- Xcode インストール済み（CoreSimulator が必要）

## インストール

1. リポジトリをクローン
2. `SimLoc.xcodeproj` を Xcode で開く
3. ビルド・実行（⌘R）

## 仕組み

`xcrun simctl` などのサブプロセスは使用せず、CoreSimulator が管理するデバイス情報を直接読み込みます。

```
~/Library/Developer/CoreSimulator/Devices/<UDID>/device.plist
```

各デバイスの `device.plist` を `PropertyListDecoder` でパースし、名前・ランタイム・状態を取得します。開くディレクトリは以下です。

```
~/Library/Developer/CoreSimulator/Devices/<UDID>/
```

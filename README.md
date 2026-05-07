# 🐕 Doggo Blocker

作業中に犬がグラフィカルに邪魔をしてくれるmacOSネイティブアプリです。集中したい時こそ、愛らしい犬たちがあなたの画面を占領します。

## 機能

- **4種類の妨害パターン**
  - 画面の横を歩いていく
  - 作業スペースの中央で居眠りする（Zzz...）
  - 「ワン！」と吠える
  - 画面を元気いっぱい走り回る
- **メニューバー常駐** - 簡単に操作可能
- **設定パネル** - 妨害頻度と犬の種類をカスタマイズ可能
- **5種類の犬** - 🐕🐕‍🦺🐩🦮🐶 から選択

## 動作環境

- **macOS 14 Sonoma 以上**
- **Swift 6.0 以上**
- Apple Silicon (arm64) または Intel (x86_64) 両対応

## ビルド手順

### 方法1: スクリプトを使用（推奨）

`.app` バンドルを自動生成します。

```bash
# 1. リポジトリをクローン
git clone <repository-url>
cd testopencode

# 2. ビルドスクリプトを実行
./build-app.sh
```

ビルドが完了すると `build/DoggoBlocker.app` が生成されます。

### 方法2: コマンドラインでビルド

```bash
# 開発ビルド（デバッグ用）
swift build

# リリースビルド
swift build -c release
```

実行ファイルは `.build/release/DoggoBlocker` に生成されます。

### 方法3: Xcode を使用

```bash
# Xcodeプロジェクトを生成
swift package generate-xcodeproj

# Xcodeで開く
open DoggoBlocker.xcodeproj
```

Xcodeで `Cmd + R` でビルド＆実行できます。

## インストールと起動

### アプリとしてインストール

```bash
# 1. アプリをApplicationsフォルダにコピー
cp -r build/DoggoBlocker.app /Applications/

# 2. Launchpad または Finder から起動
```

### 初回起動時の注意点

macOSのセキュリティにより、初回起動時に「開発元を検証できません」という警告が表示される場合があります。その場合は：

1. **システム設定** → **プライバシーとセキュリティ** を開く
2. 「DoggoBlocker.app の使用がブロックされました」の横にある **「それでも開く」** をクリック

または、ターミナルから以下を実行：

```bash
xattr -cr /Applications/DoggoBlocker.app
```

### メニューバーからの操作

起動後、メニューバーに 🐾 アイコンが表示されます。クリックしてメニューを開き、以下の操作が可能です：

- **設定** - 妨害頻度と犬の種類を変更
- **一時停止** - 妨害を一時的に停止
- **終了** - アプリを終了

### 設定項目

- **妨害頻度** (10% - 90%): 高いほど犬が頻繁に現れます
- **犬の種類**: 5種類の中から好みの犬を選択

## プロジェクト構成

```
testopencode/
├── Package.swift                    # Swift Package Manager設定
├── Info.plist                       # アプリバンドル情報
├── build-app.sh                     # アプリビルドスクリプト
├── README.md                        # このファイル
├── Sources/
│   └── DoggoBlocker/
│       ├── DoggoBlockerApp.swift   # アプリ本体
│       └── Resources/               # リソース用ディレクトリ
├── build/                           # ビルド生成物（.appバンドル）
└── .build/                          # Swiftビルドキャッシュ
```

## 開発者向け情報

### デバッグビルド

```bash
swift build
.build/debug/DoggoBlocker
```

### リリースビルド

```bash
swift build -c release
.build/release/DoggoBlocker
```

### テスト実行

```bash
swift test
```

### アプリバンドルを再ビルド

```bash
# 既存のビルドを削除
rm -rf build

# 再ビルド
./build-app.sh
```

## ライセンス

MIT License

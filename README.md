# 🐕 Doggo Blocker

作業中に犬がグラフィカルに邪魔をしてくれるmacOSネイティブアプリです。集中したい時こそ、愛らしい犬たちがあなたの画面を占領します。

## 機能

- **7種類の妨害パターン**
  - 足を動かして画面を横切る
  - 作業スペースの中央で居眠りする（Zzz...）
  - 「ワン！」と吠える
  - 画面を元気いっぱい走り回る
  - ごはんを食べる
  - マーキングする
  - ウンチをする
- **メニューバー常駐** - 簡単に操作可能
- **3種類のタイミング** - いたずら / 一定間隔 / ポモドーロ
- **空気を読む** - 離席中は出現せず、会議中・動画再生中は延期
- **設定パネル** - タイミングと犬の種類をカスタマイズ可能
- **15種類の犬** - 柴犬・コーギー・ダックスフンド・ダルメシアン・シベリアンハスキー・ゴールデンレトリバー・パグ・トイプードル・ヨークシャーテリア・マルチーズのイラスト10種と、絵文字5種（🐕🐕‍🦺🐩🦮🐶）。柴犬・コーギー・ダックスフンド以外は「なかまパック」で解放
- **犬種を追加可能** - フォルダを置くだけで、再ビルドせずに好きな犬を追加（[犬種の追加](#犬種の追加)）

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
cd Doggo-Blocker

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
open -a Xcode Package.swift
```

Xcodeで `Cmd + R` でビルド＆実行できます。

### Mac App Store 版

`DoggoBlocker.xcodeproj` でサンドボックス対応の App Store 版をビルドします。提出手順は [AppStore/README.md](AppStore/README.md) を参照してください。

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

- **現在の状態** - 次の犬までの時間、離席中、延期中の理由などを表示
- **設定** - タイミングと犬の種類を変更
- **一時停止 / 再開** - 妨害を一時的に停止・再開
- **終了** - アプリを終了

### 設定項目

- **タイミング**
  - **いたずら**: 妨害頻度（10% - 90%）に応じて約50秒〜10秒ごとに現れます
  - **一定間隔**: 1〜120分ごとに現れます
  - **ポモドーロ**: 作業（5〜90分）と休憩（1〜30分）を繰り返し、切り替わりを犬が吠えて知らせます。休憩中も作業を続けていると、約30秒ごとに邪魔をしに来ます
- **離席中は犬を出さない**: 1分以上操作がなければ出現を待ちます。5分以上（いたずらでは1分以上）離れると、待ち時間を最初から数え直します
- **会議中・動画再生中は延期する**: マイクやカメラの使用中と、アプリが画面のスリープを止めている間は延期し、終わって30秒ほどしてから現れます。使用中かどうかだけを調べるため、マイクやカメラの許可は不要です
- **犬のサイズ**: 50〜300%（既定 100%）。「試す」を押すと、その大きさの犬がランダムな行動ですぐに現れます
- **いっしょに来る犬の数**: 1〜3匹。2匹以上は買い切りの「なかまパック」が必要です（Mac App Store 版のみ）。犬種は1匹ずつ選べ、同じ犬種も選べます（「おまかせ」は毎回ランダム）。行動も1匹ずつランダムに決まります
- **犬の種類**: 一覧から好みの犬を選択。同梱の犬種のうち、柴犬・コーギー・ダックスフンド以外は「なかまパック」が必要です。自分で追加した犬種はそのまま使えます

設定は自動で保存されます。

## 犬種の追加

1. 設定画面の **「犬種フォルダを開く」** を押す（`~/Library/Application Support/DoggoBlocker/Breeds/`）
2. 犬種ごとのフォルダを作り、`breed.json` と画像を入れる
3. 設定画面の **「再読み込み」** を押す

```
Breeds/
└── my-dog/          # フォルダ名が犬種のID
    ├── breed.json
    ├── stand.png
    ├── sleep.png
    ├── walk-1.png   # コマを並べるとアニメーションになる
    └── walk-2.png
```

```json
{
  "name": "うちの犬",
  "order": 100,
  "bark": "ワン！",
  "facing": "right",
  "scale": 1.0,
  "images": {
    "default": "stand.png",
    "sitOnWork": "sleep.png",
    "walkAcross": ["walk-1.png", "walk-2.png"]
  },
  "fps": { "walkAcross": 8 }
}
```

| キー | 必須 | 説明 |
| --- | --- | --- |
| `name` | ✓ | 表示名 |
| `order` | | 一覧での並び順（小さいほど先、既定 500） |
| `emoji` | | 画像がないときに表示する絵文字（既定 🐕） |
| `bark` | | 吠えたときのセリフ（既定「ワン！」） |
| `facing` | | 元の画像が向いている方向 `left` / `right` / `front`（既定 `right`）。`front` は左右反転しません |
| `scale` | | 表示サイズの倍率（0.2〜4、既定 1） |
| `images` | | `default` と、行動ごとの画像 `walkAcross` / `sitOnWork` / `bark` / `playfulZoom` / `eat` / `marking` / `poop`。未指定の行動は `default` を使用。ファイル名を配列で並べると、順に切り替わるアニメーションになります |
| `fps` | | 行動ごとの1秒あたりのコマ数（0.5〜30、既定 8） |

画像は背景が透明の PNG や SVG を推奨します。コマはすべて同じ大きさにしてください。移動中の画像が1枚だけの犬は、全体が弾むように動きます。ごはん皿・水たまり・ウンチはアプリが描くので、画像に含める必要はありません（右向きの絵で、左が後ろ、右が前になる位置に出ます）。同梱の犬種と同じIDのフォルダを置くと、同梱版を上書きします。

アプリに同梱する場合は `Sources/DoggoBlocker/Resources/Breeds/` に同じ形式で追加し、`swift test` で確認してから再ビルドしてください。同梱のイラストは `python3 Scripts/generate-breeds.py` で描き出しています。

## プロジェクト構成

```
Doggo-Blocker/
├── Package.swift                    # Swift Package Manager設定
├── Info.plist                       # アプリバンドル情報
├── build-app.sh                     # アプリビルドスクリプト
├── Scripts/generate-breeds.py       # 同梱イラストの描き出し
├── Sources/DoggoBlocker/
│   ├── DoggoBlockerApp.swift        # エントリポイントとメニュー
│   ├── DoggoManager.swift           # 全体の制御
│   ├── TimingSettings.swift         # タイミングの設定と保存
│   ├── DoggoScheduler.swift         # いつ犬を出すかの判断
│   ├── ActivityMonitor.swift        # 離席・会議・動画の検出
│   ├── DoggoObstruction.swift       # 妨害パターン
│   ├── OverlayWindow.swift          # 透明ウィンドウ
│   ├── BehaviorProps.swift          # ごはん皿などの小物
│   ├── DoggoOverlayView.swift       # アニメーション
│   ├── PackStore.swift              # なかまパックの購入
│   ├── SettingsView.swift           # 設定画面
│   ├── Breed.swift                  # 犬種の定義
│   ├── BreedStore.swift             # 犬種の読み込み
│   ├── BreedImageView.swift         # 犬種の画像表示
│   └── Resources/Breeds/            # 同梱の犬種（1犬種1フォルダ）
└── Tests/DoggoBlockerTests/         # テスト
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

## プライバシー

データの収集や送信は行いません。詳しくは [PRIVACY.md](PRIVACY.md) を参照してください。

## ライセンス

MIT License

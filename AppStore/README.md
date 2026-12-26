# Mac App Store への提出

## 1. 最初に一度だけ

1. **Bundle ID を決める。** 既定は `com.doggo.DoggoBlocker`。最初のビルドをアップロードすると変更できないので、自分のドメインなどに基づくIDを推奨します。
2. **署名の設定を作る。** `AppStore/Local.xcconfig`（git の管理外）に書きます。

   ```
   DEVELOPMENT_TEAM = XXXXXXXXXX
   PRODUCT_BUNDLE_IDENTIFIER = com.example.DoggoBlocker
   ```

   チームIDは developer.apple.com の「メンバーシップの詳細」にあります。
3. **Xcode の Settings → Accounts** で、そのチームのアカウントにログインする。
4. **Bundle ID を登録する。** developer.apple.com の Identifiers で App ID を作る（追加の Capability は不要）。
5. **App Store Connect** の「マイApp」→「新規App」で macOS を選び、名前・主言語（日本語）・Bundle ID・SKU（例 `doggo-blocker`）を登録する。
6. **`PRIVACY.md` を main に入れる。** アプリ内のリンクとポリシーの URL は main を指しています。

## 2. リリースのたび

1. `AppStore/Config.xcconfig` の `CURRENT_PROJECT_VERSION` を増やす（新バージョンなら `MARKETING_VERSION` も）
2. `swift test`
3. `Scripts/release-app-store.sh --upload`（Xcode の Product → Archive → Distribute App でも可）
4. App Store Connect で処理済みのビルドを選び、審査に提出する

## 3. 掲載情報の案

| 項目 | 内容 |
| --- | --- |
| 名前 | Doggo Blocker |
| サブタイトル | 作業中に犬が邪魔をしに来る |
| カテゴリ | エンターテインメント |
| キーワード | 犬,休憩,ポモドーロ,タイマー,メニューバー,柴犬,癒し,デスクトップ,ペット |
| プライバシーポリシー URL | https://github.com/bluestar714/Doggo-Blocker/blob/main/PRIVACY.md |
| サポート URL | https://github.com/bluestar714/Doggo-Blocker/issues |
| App のプライバシー | データを収集しない |
| 輸出コンプライアンス | Info.plist で申告済み（独自の暗号化なし） |

**説明文**

> 集中しているあなたの画面に、犬がやって来ます。
>
> 歩いて横切ったり、真ん中で居眠りしたり、吠えたり、走り回ったり。Doggo Blocker は、作業の合間にひと息つくきっかけをくれるメニューバーアプリです。
>
> ・いたずら、一定間隔、ポモドーロの3つのタイミング
> ・柴犬、コーギー、ハスキーなど10種類のイラストと、5種類の絵文字の犬
> ・離席中は現れず、会議中や動画の再生中は延期
> ・自分で描いた犬も追加可能
> ・データの収集なし

**スクリーンショット**（1枚以上、必須）: 1280×800、1440×900、2560×1600、2880×1800 のいずれか。透過なしの PNG / JPEG。犬が画面にいる様子と設定画面を推奨します。ほかのアプリや個人情報が写らないようにしてください。

**審査メモ**

> This is a menu bar app (no Dock icon). Click the paw icon in the menu bar to open Settings (設定), pause/resume (一時停止 / 再開), or quit (終了).
> With the default "いたずら" timing, an animated dog appears on screen about 40 seconds after launch and leaves within about 5 seconds. For a faster check, open Settings and drag the frequency slider to 90% (every 10 seconds). Keep using the mouse or keyboard, because dogs do not appear while the user is away.
> The dog is the purpose of the app. It is shown in a transparent window and can be paused or quit at any time.
> The app checks only whether audio input is running and whether an app is keeping the display awake, in order to stay out of the way during calls and videos. It never records audio and collects no data. Users can add their own dog images (JSON and image files only, no executable code).

## App Store 版の違い

- **カメラの使用を検知しない。** サンドボックス内ではカメラの権限がないと状態を読めません。撮影しないアプリが権限を求めるのは不自然なため、付けていません。会議はマイクの使用と画面スリープの抑止で検知します。
- **犬種フォルダと設定の場所が変わる。** `~/Library/Containers/<Bundle ID>/Data/` の下になります。設定画面の「犬種フォルダを開く」から開けます。

アイコンは `swift Scripts/generate-icon.swift` で描き出しています。

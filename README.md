# ShitViewer

Web 教材・PDF とネイティブ PencilKit ノートを 1 画面に並べて使える iPad 向け学習アプリです。iOS / iPadOS 26 の純正 Liquid Glass UI に対応しています。

## 主な機能

- **ライブラリ & ネイティブ本棚 (`NavigationSplitView`)**:
  - 書類・よく使う項目・PDF・ルーズリーフ・課題・ホワイトボードのサイドバー切替と件数バッジ表示
  - フォルダの 3D フタ開きアニメーション、ドラッグ＆ドロップでのフォルダ移動・ピン留め・ルート遡り移動
  - 複数選択（グリッド / リスト対応）による一括移動・ピン留め・削除・バインダー化
  - 認証済み DOM をネイティブ UI 化した Liquid Glass 本棚（ログイン画面・非本棚ページでは自動解除）
- **スプリット / 重ね書き / ノートのみモード**:
  - ノートごとの表示モード記憶と教材 URL 記憶（新規ノートは本棚を初期表示）
  - 比率ドラッグ変更・左右入替・問題スライドの教材ページ直ジャンプ（`P◯◯ へ`）および指針 / 答 / 詳解ネイティブパネル
- **単体ルーズリーフ & バインダー**:
  - A4 / B5 / A5 / B4 / 無制限の用紙サイズ・縦横切替・全画面 `UIScrollView` ピンチズーム（紙面外マスク付き）
  - 複数ルーズリーフをドラッグ＆ドロップまたは一括選択でバインダー化（既存バインダーへの追加にも対応）
  - バインダー / 課題シート共通の下部バー（前後移動・タブ一覧・`＋` シート追加・管理シート）
  - バインダー全体の全ページ統合 PDF 書き出し（バインダー名ファイル出力）
- **PDF ノート & 課題リスト**:
  - 連続 / 手動ページ切替、ページ間・外余白への書き込み防止マスク＋余白ストローク自動除外
  - ベクター保持 PDF 書き出し、PDFKit + Vision OCR による問題番号リスト抽出・進捗管理
  - 分岐ルーズリーフからの課題切替・完了チェック・元のノート / PDF への貼付
- **一時ホワイトボード**:
  - メモリ上限定の落書きキャンバス（アプリ再起動で自動消去、自前 Undo / Redo・用紙切替対応）
- **バックアップ & Google ドライブ同期**:
  - 外部依存ゼロの標準 `.zip` 書き出し / 復元（「ファイル」アプリ経由で iCloud / Google Drive に保存）
  - Google ドライブ OAuth 2.0 PKCE 連携（`ASWebAuthenticationSession` + Keychain、`drive.file` スコープ、`StudyViewer/StudyViewer-Latest.zip` 同期）
- **AI 解説用スクショ**: 問題エリアとノート全体を余計な UI なしで 1 枚に合成してクリップボードコピー / 共有
- **設定分離 (`AppConfig.swift` / `ProblemCodeConfig.swift`)**: 接続先 URL・Cookie 対象ドメイン・検索 JSON パス等は `.gitignore` 済みのローカルファイルに分離（テンプレートは `*.example.swift`）

## セットアップ

1. `AppConfig.example.swift` を `AppConfig.swift` にコピーし（必要に応じて `ProblemCodeConfig.example.swift` もコピー）、自分の環境の URL やドメインを設定します。
2. **Swift Playgrounds / Appwright**: リポジトリルートの `Package.swift` と Swift ファイル一式（`AppConfig.swift` 含む）を取り込みます。
3. **Google ドライブ同期（任意）**: Google Cloud Console で iOS 用 OAuth クライアント ID を作成（Bundle ID: `me.oasoobi.shitviewer`、`drive.file` スコープ）し、アプリ内 `設定` → `Google ドライブ同期` に入力して接続します（公開リポへのクライアント ID 埋め込みは不要）。
4. **GitHub Actions**: リポジトリの Secrets に `APP_CONFIG_SWIFT`（`AppConfig.swift` の全文）を設定すると、署名なし IPA / SwiftPM zip ビルド時に自動で注入されます（未設定時は `AppConfig.example.swift` でフォールバックビルド）。

## 動作環境

- iOS / iPadOS 16.0 以上（Liquid Glass 表示は iOS / iPadOS 26 以降）
- 本リポジトリに外部アカウント情報・特定サービスの URL / 内部パス・OAuth クライアント ID・教材データは含まれていません。

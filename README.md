# ShitViewer

Web 教材・PDF とネイティブ PencilKit ノートを 1 画面に並べて使える iPad 向け学習アプリです。iOS / iPadOS 26 の Liquid Glass UI に対応しています。

## 主な機能

- **スプリット / 重ね書きモード**: Web ページと手書きノートを並べて表示（比率ドラッグ変更・左右入替対応）、または Web の上に直接手書きレイヤーを重ねて表示
- **PDF ノート & 課題リスト**: 読み込んだ PDF（連続 / 手動ページ切替）への手書き、ベクター保持 PDF 書き出し、PDFKit + Vision OCR による問題番号リスト抽出・進捗管理
- **分岐メモ用紙 & 範囲選択コピー・貼付**: 計算用のメモ用紙を開いて解き、完了したら元のノート / PDF ページにドラッグ範囲指定で自動フィット貼付
- **AI 解説用スクショ**: 問題エリアとノート全体を余計な UI なしで 1 枚に合成してクリップボードコピー / 共有
- **Liquid Glass UI**: ダーク / ライト対応（古い SDK でもビルドできるよう `#if compiler(>=6.2)` / `#available(iOS 26.0, *)` ガード付き）
- **設定分離 (`AppConfig.swift`)**: 接続先 URL・Cookie 対象ドメイン・検索 JSON パスは `.gitignore` 済みの `AppConfig.swift` に分離（テンプレートは `AppConfig.example.swift`）

## セットアップ

1. `AppConfig.example.swift` を `AppConfig.swift` にコピーし、自分の環境の URL やドメインを設定します。
2. **Swift Playgrounds / Appwright**: リポジトリルートの `Package.swift` と Swift ファイル一式（`AppConfig.swift` 含む）を取り込みます。
3. **GitHub Actions**: リポジトリの Secrets に `APP_CONFIG_SWIFT`（`AppConfig.swift` の全文）を設定すると、署名なし IPA / SwiftPM zip ビルド時に自動で注入されます（未設定時は `AppConfig.example.swift` でフォールバックビルド）。

## 動作環境

- iOS / iPadOS 16.0 以上（Liquid Glass 表示は iOS / iPadOS 26 以降）
- 本リポジトリに外部アカウント情報・特定サービスの URL / 内部パス・教材データは含まれていません。

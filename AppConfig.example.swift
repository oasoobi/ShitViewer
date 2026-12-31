import Foundation

/// ローカルビルドや GitHub Actions (secrets.APP_CONFIG_SWIFT) から
/// `AppConfig.swift` として配置する環境別設定テンプレート。
/// このファイルには実サービスのドメインや内部パスを含めないこと。
enum AppConfig {
    static let appName = "StudyViewer"
    static let storageFolderName = "StudyViewerNotes"
    static let storageKeyPrefix = "StudyViewer"

    /// 起動時・ホームボタンで開く URL
    static let homeURLString = "https://example.com/"

    /// セッション Cookie を保存・復元するドメイン（小文字・部分一致）
    static let cookieDomains: [String] = []

    /// 最終閲覧ページを自動記憶するホスト（小文字・部分一致）
    static let sessionHostKeywords: [String] = []

    /// 学習ページとして再起動時に復元するパス（小文字・部分一致）
    static let studyPagePathKeywords: [String] = []

    /// ログイン画面のパス（自動ログイン保持チェック用・空なら無効）
    static let loginPagePathKeywords: [String] = []

    /// ログイン画面で自動クリックするチェックボックス要素 ID（空なら無効）
    static let autoLoginCheckboxID = ""

    /// 構造化問題検索 JSON パス候補（{sub}, {id} を置換）
    static let structuredSearchJSONPaths: [String] = []

    /// 全文検索 JSON パス候補（{sub}, {id} を置換）
    static let textSearchJSONPaths: [String] = []

    /// 小問スライドビューアのパス（origin に連結）
    static let slideViewerPath = ""
}

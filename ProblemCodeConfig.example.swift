import Foundation

/// ローカルや GitHub Actions (secrets.PROBLEM_CODE_CONFIG_SWIFT) から
/// `ProblemCodeConfig.swift` として配置する任意の設定テンプレート。
/// 未設定のままでもビルド・実行でき、閲覧した URL からの接頭辞自動学習だけ有効になります。
enum ProblemCodeConfig {
    /// 教材 ID -> 問題コード接頭辞の初期シード（例: ["BOOK_ID": "PREFIX"]）
    static let seedPrefixes: [String: String] = [:]

    /// 教材 ID に含まれるキーワード -> 種別名とコード文字の対応
    /// （例: ["KEY": ["例題": "R", "練習": "P"]]）
    static let typeLetterMaps: [String: [String: String]] = [:]

    /// 紙面ビューアのパス（origin に連結、空なら無効）
    static let paperViewerPath = ""
}
